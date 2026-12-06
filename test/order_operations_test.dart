import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:pucallpa_market/market_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pucallpa_market/market_state.dart';
import 'package:pucallpa_market/market_operations.dart';
import 'backend_client_test.dart' as backend;

class NoticeApi extends backend.ApiFixture {
  http.Request? marked;
  @override
  Future<http.Response> respond(http.Request request) async {
    if (request.url.path.endsWith('/user_notifications') &&
        request.method == 'PATCH') {
      marked = request;
      lastRequest = request;
      return result(null);
    }
    return super.respond(request);
  }
}

MarketOrder order(List<Delivery> deliveries, int removed) => MarketOrder(
  id: '12345678-1234-4234-8234-123456789abc',
  created: DateTime(2026, 11, 11),
  items: const [],
  receiver: 'Cliente',
  phone: '999999999',
  address: 'Calle 123',
  reference: '',
  zone: 'centro',
  shipping: 800,
  subtotal: 3000,
  savings: 0,
  rejectedAmount: removed,
  deliveries: deliveries,
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'A rejected store is excluded from delivery progress and current total',
    () {
      final o = order([
        Delivery(
          'one',
          'Comida',
          0,
          400,
          rejected: true,
          reason: 'No disponible',
        ),
        Delivery('two', 'Mercado', 3, 400),
      ], 1400);
      expect(o.total, 2400);
      expect(o.step, 3);
      expect(o.canCancel, false);
      expect(o.label, 'Parcial · Entregado');
      expect(o.deliveries.first.label, 'Rechazado');
    },
  );
  test(
    'All-rejected orders have zero total and cannot be canceled or shown as received',
    () {
      final o = order([
        Delivery('one', 'Comida', 0, 400, rejected: true),
        Delivery('two', 'Mercado', 0, 400, rejected: true),
      ], 3800);
      expect(o.total, 0);
      expect(o.allRejected, true);
      expect(o.label, 'Rechazado');
      expect(o.canCancel, false);
    },
  );
  test(
    'A customer can cancel the remaining pending delivery after a partial rejection',
    () {
      expect(
        order([
          Delivery('a', 'A', 0, 400, rejected: true),
          Delivery('b', 'B', 0, 400),
        ], 1400).canCancel,
        true,
      );
      expect(
        order([
          Delivery('a', 'A', 0, 400, rejected: true),
          Delivery('b', 'B', 1, 400),
        ], 1400).canCancel,
        false,
      );
    },
  );
  test(
    'Marking a notice updates only read_at for the signed-in owner',
    () async {
      final api = NoticeApi();
      final connection = api.client();
      await connection.auth.setInitialSession(
        backend.session(backend.firstUser),
      );
      final m = MarketState(persist: false, client: connection);
      addTearDown(() async {
        m.dispose();
        await connection.dispose();
      });
      m.notifications.add({'id': 'notice-id', 'read_at': null});
      expect(m.unreadNotices, 1);
      await m.markNoticesRead('notice-id');
      expect(m.unreadNotices, 0);
      expect(
        api.marked?.url.queryParameters['user_id'],
        'eq.${backend.firstUser}',
      );
      expect(api.marked?.url.queryParameters['id'], 'eq.notice-id');
      expect((jsonDecode(api.marked!.body) as Map).keys, ['read_at']);
      await m.load(refreshCatalog: false);
      await connection.auth.signOut();
      await Future<void>.delayed(Duration.zero);
      expect(m.notifications, isEmpty);
    },
  );
  testWidgets(
    'The notice center displays order and support events on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        final fonts = FontLoader('Lufga');
        for (final w in ['Regular', 'SemiBold', 'Bold', 'Black']) {
          fonts.addFont(rootBundle.load('assets/fonts/Lufga$w.ttf'));
        }
        await fonts.load();
        await Atlas.catalog;
        await Atlas.scenes;
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await icons.load();
      });
      final m = MarketState(persist: false);
      m.notifications.addAll([
        {
          'id': '1',
          'title': 'Pedido PM-12345678',
          'body': 'Mercado del barrio: aceptado y preparando.',
          'kind': 'order',
          'read_at': null,
          'created_at': '2026-11-11T10:00:00Z',
        },
        {
          'id': '2',
          'title': 'Respuesta de soporte',
          'body': 'Recibimos tu consulta y revisamos el pedido.',
          'kind': 'support',
          'read_at': null,
          'created_at': '2026-11-11T10:01:00Z',
        },
      ]);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamily: 'Lufga'),
            home: Scaffold(
              body: SingleChildScrollView(
                child: NotificationsView(market: m, onOpen: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Pedido PM-12345678'), findsOneWidget);
      expect(find.text('Respuesta de soporte'), findsOneWidget);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/previews').createSync(recursive: true);
        File(
          'build/previews/avisos.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        img.dispose();
      });
      await tester.pumpWidget(const SizedBox());
      m.dispose();
    },
  );

  testWidgets(
    'Rejecting a delivery requires a customer-visible reason on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        final fonts = FontLoader('Lufga')
          ..addFont(rootBundle.load('assets/fonts/LufgaRegular.ttf'));
        await fonts.load();
      });
      String? reason;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  reason = await showDialog<String>(
                    context: context,
                    builder: (_) =>
                        const RejectDeliveryDialog(store: 'Mercado del barrio'),
                  );
                },
                child: const Text('Revisar entrega'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Revisar entrega'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Rechazar entrega').last);
      await tester.tap(find.text('Rechazar entrega').last);
      await tester.pump();
      expect(find.text('Escribe al menos 5 caracteres.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField),
        'Comercio cerrado por emergencia',
      );
      await tester.ensureVisible(find.text('Rechazar entrega').last);
      await tester.tap(find.text('Rechazar entrega').last);
      await tester.pumpAndSettle();
      expect(reason, 'Comercio cerrado por emergencia');
      await tester.pumpWidget(const SizedBox());
    },
  );
}
