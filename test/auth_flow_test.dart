import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pucallpa_market/main.dart';
import 'package:pucallpa_market/market_state.dart';
import 'package:pucallpa_market/market_design.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backend_client_test.dart' as backend;

class MemoryPkce extends GotrueAsyncStorage {
  final values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }
}

class AuthApi extends backend.ApiFixture {
  @override
  SupabaseClient client() => SupabaseClient(
    'https://market.example.invalid',
    'public-test-key',
    httpClient: MockClient(respond),
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: MemoryPkce(),
    ),
  );
  bool rejectLogin = false;
  bool rejectResend = true;
  Map<String, dynamic>? signupRequest;
  String? savedPassword;
  @override
  Future<http.Response> respond(http.Request request) async {
    lastRequest = request;
    final path = request.url.path;
    if (path.endsWith('/resend')) {
      expect(jsonDecode(request.body)['type'], 'signup');
      expect(jsonDecode(request.body)['email'], 'buyer@example.invalid');
      return rejectResend
          ? http.Response(
              '{"error_code":"email_address_invalid","msg":"Email address is invalid"}',
              400,
              headers: {'content-type': 'application/json'},
              request: request,
            )
          : result({});
    }
    if (path.endsWith('/signup')) {
      signupRequest = jsonDecode(request.body) as Map<String, dynamic>;
      return result(jsonDecode(backend.session(backend.firstUser))['user']);
    }
    if (path.endsWith('/token')) {
      if (rejectLogin) {
        return http.Response(
          jsonEncode({
            'msg': 'Invalid login credentials',
            'error_code': 'invalid_credentials',
          }),
          400,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }
      return result(jsonDecode(backend.session(backend.firstUser)));
    }
    if (path.endsWith('/recover')) return result({});
    if (path.endsWith('/verify')) {
      return result(jsonDecode(backend.session(backend.firstUser)));
    }
    if (path.endsWith('/user')) {
      savedPassword =
          (jsonDecode(request.body) as Map<String, dynamic>)['password']
              as String?;
      return result(jsonDecode(backend.session(backend.firstUser))['user']);
    }
    return super.respond(request);
  }
}

void main() {
  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  }

  Future<void> prepare(WidgetTester tester, MarketState market) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      final fonts = FontLoader('Lufga');
      for (final weight in ['Regular', 'SemiBold', 'Bold', 'Black']) {
        fonts.addFont(rootBundle.load('assets/fonts/Lufga$weight.ttf'));
      }
      await fonts.load();
      await Atlas.catalog;
      await Atlas.scenes;
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
      await market.load(refreshCatalog: false);
    });
    await tester.pumpWidget(PucallpaMarketApp(market: market));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(
      find.text('Siguiente'),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .join(' | '),
    );
    await tap(tester, 'Siguiente');
    await tap(tester, 'Siguiente');
    await tap(tester, 'Crear mi cuenta');
  }

  testWidgets(
    'Email signup requires confirmation; bad login stays outside; a valid session opens the market',
    (tester) async {
      final api = AuthApi();
      final client = (await tester.runAsync(() async => api.client()))!;
      final market = MarketState(persist: false, client: client);
      addTearDown(
        () => tester.runAsync(() async {
          market.dispose();
          await client.dispose();
        }),
      );
      await prepare(tester, market);
      await tester.enterText(
        find.byKey(const ValueKey('auth-name')),
        'Cliente del barrio',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'buyer@example.invalid',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'Password123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-confirmation')),
        'Different123',
      );
      await tap(tester, 'Crear cuenta');
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(api.signupRequest, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('auth-confirmation')),
        'Password123',
      );
      await tap(tester, 'Crear cuenta');
      expect(
        api.signupRequest,
        isNotNull,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' | '),
      );
      expect(
        find.text('Confirma tu correo'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' | '),
      );
      expect(api.signupRequest?['email'], 'buyer@example.invalid');
      expect(
        (api.signupRequest?['data'] as Map)['full_name'],
        'Cliente del barrio',
      );
      expect(market.signedIn, false);
      expect(find.text('Inicio'), findsNothing);
      await tap(tester, 'Reenviar confirmación');
      expect(
        find.text('Revisa tu correo o usa otra dirección.'),
        findsOneWidget,
      );
      api.rejectResend = false;
      await tap(tester, 'Reenviar confirmación');
      expect(find.textContaining('Solicitud aceptada'), findsOneWidget);
      expect(market.signedIn, false);
      await tap(tester, 'Ya confirmé: iniciar sesión');
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'Password123',
      );
      api.rejectLogin = true;
      await tap(tester, 'Iniciar sesión');
      expect(market.signedIn, false);
      expect(find.text('Inicio'), findsNothing);
      api.rejectLogin = false;
      await tap(tester, 'Iniciar sesión');
      expect(market.signedIn, true);
      expect(find.text('Inicio'), findsOneWidget);
      expect(find.text('Inicia sesión'), findsNothing);
      await tap(tester, 'Cuenta');
      await tap(tester, 'Cerrar sesión');
      expect(find.text('Inicia sesión'), findsOneWidget);
      expect(find.text('Inicio'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Inicio'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Recovery token stays outside the market until the new password is saved',
    (tester) async {
      final api = AuthApi();
      final client = (await tester.runAsync(() async => api.client()))!;
      final market = MarketState(persist: false, client: client);
      addTearDown(
        () => tester.runAsync(() async {
          market.dispose();
          await client.dispose();
        }),
      );
      await prepare(tester, market);
      await tap(tester, 'Iniciar sesión');
      await tap(tester, 'Olvidé mi contraseña');
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'buyer@example.invalid',
      );
      await tap(tester, 'Enviar enlace');
      expect(find.text('Revisa tu correo'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('auth-code')), '123456');
      await tap(tester, 'Verificar código');
      expect(market.signedIn, true);
      expect(market.recoveryRequested, true);
      expect(find.text('Nueva contraseña'), findsOneWidget);
      expect(find.text('Inicio'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'UpdatedPassword123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-confirmation')),
        'UpdatedPassword123',
      );
      await tap(tester, 'Guardar contraseña');
      expect(api.savedPassword, 'UpdatedPassword123');
      expect(market.recoveryRequested, false);
      expect(find.text('Inicio'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
