import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pucallpa_market/market_state.dart';
import 'package:pucallpa_market/market_errors.dart';

const firstUser = 'a1111111-1111-4111-8111-111111111111';
const secondUser = 'b2222222-2222-4222-8222-222222222222';
String session(String user) {
  final expiry =
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000;
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({'sub': user, 'exp': expiry, 'role': 'authenticated'}),
        ),
      )
      .replaceAll('=', '');
  return jsonEncode({
    'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
    'refresh_token': 'test-refresh',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': {
      'id': user,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': '$user@example.invalid',
      'app_metadata': {},
      'user_metadata': {},
      'created_at': DateTime.now().toIso8601String(),
    },
  });
}

class ApiFixture {
  http.Request? lastRequest;
  final orderRows = <Map<String, dynamic>>[];
  bool loseSubmitResponse = false;
  Completer<void>? catalogDelay;
  final catalogStarted = Completer<void>();
  http.Response result(Object? body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json'},
    request: lastRequest,
  );
  Future<http.Response> respond(http.Request request) async {
    lastRequest = request;
    final path = request.url.path;
    if (path.endsWith('/products')) {
      if (!catalogStarted.isCompleted) catalogStarted.complete();
      final delay = catalogDelay;
      catalogDelay = null;
      if (delay != null) await delay.future;
      return result([
        for (final p in products)
          {
            'id': p.id,
            'name': p.name,
            'description': p.description,
            'member_price': p.price,
            'price': p.regular,
            'store_id': p.storeId,
            'art': p.art,
            'stock': p.stock,
            'active': p.active,
            'stores': {
              'name': p.store,
              'category': p.category,
              'is_open': true,
              'eta_min': 30,
              'eta_max': 60,
            },
          },
      ]);
    }
    if (path.endsWith('/delivery_zones')) {
      return result([
        {
          'id': 'centro',
          'name': 'Centro de Pucallpa',
          'fee': 400,
          'active': true,
        },
      ]);
    }
    if (path.endsWith('/stores')) {
      return result([
        {'id': 2, 'name': 'Mercado del barrio', 'is_open': true},
      ]);
    }
    if (path.endsWith('/profiles')) return result(null);
    if (path.endsWith('/memberships')) return result(null);
    if (path.endsWith('/market_is_admin')) return result(false);
    if (path.endsWith('/addresses') ||
        path.endsWith('/favorites') ||
        path.endsWith('/support_requests') ||
        path.endsWith('/user_notifications')) {
      return result([]);
    }
    if (path.endsWith('/market_submit_order')) {
      final input = jsonDecode(request.body) as Map<String, dynamic>;
      final delivery = input['delivery'];
      final cart = (input['cart'] as List).first;
      final p = productById(cart['id']);
      final row = <String, dynamic>{
        'id': '12345678-1234-4234-8234-123456789abc',
        'user_id': firstUser,
        'request_id': input['request_id'],
        'created_at': DateTime.now().toUtc().toIso8601String(),
        ...Map<String, dynamic>.from(delivery),
        'shipping': 400,
        'subtotal': p.regular * cart['qty'],
        'savings': 0,
        'cancelled': false,
        'cancel_reason': null,
        'order_items': [
          {
            'product_id': p.id,
            'quantity': cart['qty'],
            'note': cart['note'],
            'substitution': cart['substitution'],
            'unit_price': p.regular,
            'regular_price': p.regular,
            'name': p.name,
            'store_name': p.store,
            'store_id': p.storeId,
            'art': p.art,
          },
        ],
        'fulfillments': [
          {'id': 'delivery', 'store_name': p.store, 'step': 0, 'shipping': 400},
        ],
        'order_events': <Object>[],
      };
      orderRows.add(row);
      if (loseSubmitResponse) {
        throw http.ClientException('Connection dropped after commit');
      }
      return result(row['id']);
    }
    if (path.endsWith('/orders')) {
      final id = request.url.queryParameters['id'];
      if (id != null) {
        return result(orderRows.firstWhere((o) => 'eq.${o['id']}' == id));
      }
      final user = request.url.queryParameters['user_id'];
      return result(
        orderRows.where((o) => 'eq.${o['user_id']}' == user).toList(),
      );
    }
    if (path.endsWith('/logout')) return http.Response('', 204);
    throw StateError('Unexpected API call ${request.method} $path');
  }

  SupabaseClient client() => SupabaseClient(
    'https://market.example.invalid',
    'public-test-key',
    httpClient: MockClient(respond),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Only customer-facing messages are returned for technical errors', () {
    const internalMessage = 'Unexpected internal service exception';
    expect(
      friendlyError(const AuthException(internalMessage)),
      isNot(contains(internalMessage)),
    );
    expect(
      friendlyError(
        const PostgrestException(message: internalMessage, code: 'P0001'),
      ),
      isNot(contains(internalMessage)),
    );
    expect(
      friendlyError(http.ClientException('Network is unreachable')),
      contains('No tienes conexión a internet'),
    );
    expect(
      friendlyError(TimeoutException('Internal request expired')),
      contains('Estamos teniendo problemas'),
    );
    expect(
      friendlyError(
        const AuthException(internalMessage, code: 'session_not_found'),
      ),
      contains('Tu sesión venció'),
    );
  });
  test(
    'Supabase client sends validated cart and snapshot, without a payment payload',
    () async {
      final api = ApiFixture(), client = ApiFixture();
      // Keep each client connected to one isolated mock server.
      final connection = api.client();
      await connection.auth.setInitialSession(session(firstUser));
      final market = MarketState(persist: false, client: connection);
      addTearDown(() async {
        market.dispose();
        await connection.dispose();
      });
      await market.load();
      expect(market.online, true);
      expect(market.signedIn, true);
      market.receiver = 'Cliente Funcional';
      market.phone = '999999999';
      market.address = 'Jr. Ucayali 123';
      market.add(productById(1), 2, 'Fruta madura');
      final order = await market.submitOrder();
      expect(order.total, 2600);
      expect(order.items.first.note, 'Fruta madura');
      expect(market.count, 0);
      expect(api.orderRows.single['request_id'], isNotEmpty);
      expect(api.orderRows.single.containsKey('payment'), false);
      expect(client.orderRows, isEmpty);
    },
  );
  test(
    'Lost response recovers the committed order and clears only the submitted cart',
    () async {
      final api = ApiFixture()..loseSubmitResponse = true;
      final connection = api.client();
      await connection.auth.setInitialSession(session(firstUser));
      final market = MarketState(persist: false, client: connection);
      addTearDown(() async {
        market.dispose();
        await connection.dispose();
      });
      await market.load();
      market.receiver = 'Cliente Funcional';
      market.phone = '999999999';
      market.address = 'Jr. Ucayali 123';
      market.add(productById(1), 1);
      await expectLater(
        market.submitOrder(),
        throwsA(
          isA<OrderConfirmationUnknown>().having(
            friendlyError,
            'mensaje para el usuario',
            contains('Revisa Mis pedidos'),
          ),
        ),
      );
      expect(market.count, 1);
      expect(api.orderRows.length, 1);
      await market.refresh();
      expect(market.count, 0);
      expect(market.orders.length, 1);
      expect(market.recoveredOrderId, market.orders.single.id);
    },
  );
  test(
    'Account change during a refresh discards the old response and reloads the new account',
    () async {
      final api = ApiFixture();
      final connection = api.client();
      await connection.auth.setInitialSession(session(firstUser));
      final market = MarketState(persist: false, client: connection);
      addTearDown(() async {
        market.dispose();
        await connection.dispose();
      });
      await market.load();
      market.profileName = 'Private first-user name';
      market.favorites.add(1);
      final hold = Completer<void>();
      api.catalogDelay = hold;
      final refresh = market.refresh();
      await Future<void>.delayed(Duration.zero);
      await connection.auth.setInitialSession(session(secondUser));
      await Future<void>.delayed(Duration.zero);
      expect(market.profileName, '');
      expect(market.favorites, isEmpty);
      expect(market.online, false);
      hold.complete();
      await refresh;
      for (var i = 0; i < 50 && market.loading; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(market.email, '$secondUser@example.invalid');
      expect(market.online, true);
      expect(market.orders, isEmpty);
    },
  );
}
