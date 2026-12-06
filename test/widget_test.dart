import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pucallpa_market/main.dart';
import 'package:pucallpa_market/market_app.dart';
import 'package:pucallpa_market/market_design.dart';
import 'package:pucallpa_market/market_state.dart';
import 'package:pucallpa_market/market_features.dart';

class SessionMarket extends MarketState {
  bool active = false;
  void setSession(bool value) {
    active = value;
    notifyListeners();
  }

  @override
  bool get signedIn => active;
  @override
  String get email => active ? 'customer@example.invalid' : '';
}

class FunctionalMarket extends MarketState {
  FunctionalMarket() : super(persist: false) {
    online = true;
  }
  @override
  bool get signedIn => true;
  @override
  String get email => 'customer@example.invalid';
  @override
  Future<MarketOrder> submitOrder() async {
    final order = MarketOrder(
      id: '12345678-1234-4234-8234-123456789abc',
      created: DateTime.now(),
      items: [
        for (final p in products.where((p) => quantities[p.id] > 0))
          OrderItem(
            p.id,
            quantities[p.id],
            notes[p.id],
            product: p,
            unitPrice: priceFor(p),
            regularPrice: p.regular,
          ),
      ],
      receiver: receiver,
      phone: phone,
      address: address,
      reference: reference,
      zone: zone,
      shipping: shipping,
      subtotal: subtotal,
      savings: savings,
      deliveries: [Delivery('delivery', 'Mercado del barrio', 0, shipping)],
    );
    orders.insert(0, order);
    quantities.fillRange(0, quantities.length, 0);
    changed();
    return order;
  }
}

void main() {
  Future<void> loadArt(WidgetTester tester) async {
    await tester.runAsync(() async {
      final fonts = FontLoader('Lufga');
      for (final weight in ['Regular', 'SemiBold', 'Bold', 'Black']) {
        fonts.addFont(rootBundle.load('assets/fonts/Lufga$weight.ttf'));
      }
      await fonts.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
      await Atlas.catalog;
      await Atlas.scenes;
      for (final asset in [
        'tab_home.svg',
        'tab_account.svg',
        'tab_categories.svg',
        'tab_orders.svg',
      ]) {
        await SvgAssetLoader('assets/images/$asset').loadBytes(null);
      }
    });
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final directory = Directory('build/previews')
        ..createSync(recursive: true);
      File(
        '${directory.path}/$name.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'Splash and first welcome lead only to auth; session changes guard all market routes',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      await loadArt(tester);
      final key = GlobalKey();
      final market = SessionMarket();
      Future<void> mount() async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: PucallpaMarketApp(market: market),
          ),
        );
        expect(find.text('Pucallpa Market'), findsOneWidget);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump();
      }

      await mount();
      expect(find.text('Compra en tu barrio.'), findsOneWidget);
      expect(find.text('Omitir'), findsNothing);
      expect(find.text('Explorar como invitado'), findsNothing);
      await capture(tester, key, 'bienvenida');
      await tapText(tester, 'Siguiente');
      expect(find.text('Un solo carrito.'), findsOneWidget);
      await tapText(tester, 'Siguiente');
      expect(find.text('Sigue cada entrega.'), findsOneWidget);
      await tapText(tester, 'Crear mi cuenta');
      expect(find.text('Crea tu cuenta'), findsOneWidget);
      expect(find.text('Inicio'), findsNothing);
      await capture(tester, key, 'registro');
      await tapText(tester, 'Iniciar sesión');
      expect(find.text('Inicia sesión'), findsOneWidget);
      expect(find.text('Continuar con Google'), findsOneWidget);
      expect(find.byTooltip('Ver carrito'), findsNothing);
      await capture(tester, key, 'inicio-sesion');
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('ESTRENAMOS'), findsNothing);
      expect(find.text('Inicia sesión'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await mount();
      expect(find.text('Compra en tu barrio.'), findsNothing);
      expect(find.text('Inicia sesión'), findsOneWidget);
      market.setSession(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Inicio'), findsOneWidget);
      await tapText(tester, 'Cuenta');
      await tapText(tester, 'Cambiar contraseña');
      expect(find.text('Nueva contraseña'), findsOneWidget);
      market.setSession(false);
      await tester.pump();
      expect(find.text('Inicia sesión'), findsOneWidget);
      expect(find.text('Nueva contraseña'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Inicio'), findsNothing);
      market.setSession(true);
      await tester.pump();
      expect(find.text('Inicio'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await mount();
      expect(find.text('Compra en tu barrio.'), findsNothing);
      expect(find.text('Inicio'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      market.dispose();
    },
  );

  testWidgets('Account registration and admin catalog fit a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadArt(tester);
    await tester.pumpWidget(
      PucallpaMarketApp(market: MarketState(persist: false)),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tapText(tester, 'Siguiente');
    await tapText(tester, 'Siguiente');
    await tapText(tester, 'Crear mi cuenta');
    expect(find.text('Crea tu cuenta'), findsOneWidget);
    await tapText(tester, 'Crear cuenta');
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(find.text('Usa al menos 8 caracteres.'), findsOneWidget);
    final market = MarketState(persist: false)..isAdmin = true;
    market.stores.add({
      'id': 1,
      'name': 'Sabor de Pucallpa',
      'category': 'Comida',
      'is_open': true,
      'eta_min': 30,
      'eta_max': 60,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminView(market: market, openOrder: (_) {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await tapText(tester, 'Catálogo');
    await tapText(tester, 'Agregar producto');
    expect(find.text('Nuevo producto'), findsOneWidget);
    await tapText(tester, 'Cancelar');
    await tapText(tester, 'Comercios');
    await tapText(tester, 'Agregar comercio');
    expect(find.text('Nombre del comercio'), findsOneWidget);
    await tapText(tester, 'Cancelar');
    await tester.pumpWidget(const SizedBox());
  });

  test('Cart uses regular pricing, per-store delivery and stock limits', () {
    final market = MarketState(persist: false);
    market.receiver = 'Cliente de prueba';
    market.phone = '999999999';
    market.address = 'Calle de prueba 123';
    market.add(products[0], 2, 'Sin cubiertos');
    market.add(products[1], 1);
    expect(market.total, 5500);
    expect(market.shipping, 800);
    expect(market.savings, 0);
    market.isMember = true;
    expect(market.total, 4900);
    expect(market.savings, 600);
    expect(market.add(products[0], -1), false);
    expect(market.add(products[3], 11), false);
    expect(market.count, 3);
    expect(market.add(products[3], 10), true);
    expect(market.add(products[3], 1), false);
    expect(market.shipping, 1200);
  });

  testWidgets('Home animation and responsive layout', (tester) async {
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadArt(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: PucallpaMarketApp(market: FunctionalMarket()),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('ESTRENAMOS'), findsOneWidget);
    await capture(tester, key, 'home-flutter');
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('HOY TOCA'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('LLENA TU'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 1100);
    await tester.pump();
    // Layout errors are reported by the test binding.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Catalog failures stay quiet while products are visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadArt(tester);
    final originalProducts = products.toList();
    addTearDown(() {
      products
        ..clear()
        ..addAll(originalProducts);
    });
    const catalogMessage =
        'No pudimos cargar los productos. Inténtalo de nuevo.';
    final market = FunctionalMarket()
      ..connectionError = 'Estamos teniendo problemas en este momento.'
      ..catalogError = catalogMessage;
    await tester.pumpWidget(MaterialApp(home: MarketShell(market: market)));
    await tester.pump();
    expect(find.text('¿Qué necesitas hoy?'), findsOneWidget);
    expect(find.byType(MaterialBanner), findsNothing);
    expect(find.text(catalogMessage), findsNothing);

    products.clear();
    market.changed();
    await tester.pump();
    expect(find.text(catalogMessage), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Product to persisted order without fictitious payment or tracking controls',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadArt(tester);
      final market = FunctionalMarket();
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: PucallpaMarketApp(market: market),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      await tapText(tester, 'Fruta de temporada');
      await tapText(tester, 'Agregar 1 · S/ 11.00');
      expect(market.count, 1);
      await tapText(tester, 'Elegir dirección');
      await tapText(tester, 'Revisar pedido');
      expect(find.text('Escribe el nombre de quien recibe.'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Cliente Funcional');
      await tester.enterText(fields.at(1), '999999999');
      await tester.enterText(fields.at(2), 'Jr. Ucayali 123');
      await tapText(tester, 'Revisar pedido');
      market.zone = 'yarina';
      market.changed();
      await tester.pump();
      expect(find.text('Aceptar total actualizado'), findsOneWidget);
      expect(market.orders, isEmpty);
      await tapText(tester, 'Aceptar total actualizado');
      await tapText(tester, 'Confirmar pedido · S/ 17.00');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 700));
      expect(market.orders.length, 1);
      expect(market.count, 0);
      await capture(tester, key, 'confirmation-flutter');
      await tapText(tester, 'Seguir mi pedido');
      expect(market.orders.first.step, 0);
      expect(find.textContaining('Simular:'), findsNothing);
      expect(find.text('Cancelar pedido'), findsOneWidget);
      expect(find.text('Volver a pedir'), findsOneWidget);
      // Layout errors are reported by the test binding.
      await tester.pumpWidget(const SizedBox());
    },
  );
}
