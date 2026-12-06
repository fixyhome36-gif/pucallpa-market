import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'market_app.dart';
import 'market_auth.dart';
import 'market_welcome.dart';
import 'market_design.dart';
import 'market_state.dart';
import 'market_transport.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (_) => const ColoredBox(
    color: marketBackground,
    child: Center(
      child: Text(
        'No pudimos mostrar esta sección. Inténtalo más tarde.',
        textDirection: TextDirection.ltr,
        style: TextStyle(color: marketInk, fontSize: 14),
      ),
    ),
  );
  await Supabase.initialize(
    url: 'https://jdxezwayxhtpxxrelfiu.supabase.co',
    publishableKey: 'sb_publishable_qCE5CazluWZHgFPlqdnOuw_7LDdiPyu',
    debug: false,
    httpClient: MarketHttpClient(),
  );
  runApp(const PucallpaMarketApp());
}

class PucallpaMarketApp extends StatefulWidget {
  const PucallpaMarketApp({super.key, this.market});
  final MarketState? market;

  @override
  State<PucallpaMarketApp> createState() => _PucallpaMarketAppState();
}

class _PucallpaMarketAppState extends State<PucallpaMarketApp> {
  late final MarketState market;
  late final Future<void> ready;
  static const welcomeKey = 'pucallpa_market_onboarding_v2';
  bool showWelcome = true, startWithSignup = false;

  Future<void> readWelcome() async {
    if (!market.persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      showWelcome = !(prefs.getBool(welcomeKey) ?? false);
    } catch (_) {
      // A device storage failure must not grant access to the market.
      showWelcome = true;
    }
  }

  Future<void> rememberWelcome() async {
    if (!market.persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(welcomeKey, true);
    } catch (_) {
      // It is safe to repeat the introduction on the next launch.
    }
  }

  void sessionChanged() {
    if (market.signedIn && !market.recoveryRequested) {
      startWithSignup = false;
      if (showWelcome) {
        showWelcome = false;
        unawaited(rememberWelcome());
      }
    }
  }

  void finishWelcome() {
    setState(() {
      showWelcome = false;
      startWithSignup = true;
    });
    unawaited(rememberWelcome());
  }

  @override
  void initState() {
    super.initState();
    market = widget.market ?? MarketState(client: Supabase.instance.client);
    market.addListener(sessionChanged);
    ready =
        Future.wait([
          if (widget.market == null) market.load(refreshCatalog: false),
          readWelcome(),
          Atlas.catalog,
          Atlas.scenes,
          Future<void>.delayed(const Duration(milliseconds: 750)),
        ]).then((_) {
          sessionChanged();
          if (market.signedIn) unawaited(market.refresh());
        });
  }

  @override
  void dispose() {
    market.removeListener(sessionChanged);
    if (widget.market == null) market.dispose();
    super.dispose();
  }

  Widget entrance() {
    if (market.recoveryRequested) return MarketAuthPage(market: market);
    if (!market.signedIn) {
      if (showWelcome) return MarketWelcome(finish: finishWelcome);
      return MarketAuthPage(
        market: market,
        initialMode: startWithSignup ? 'signup' : 'login',
      );
    }
    // All protected routes and dialogs belong to this session. Destroying the
    // navigator on logout also removes any open profile/password/admin page.
    return Navigator(
      key: ValueKey(
        'account-${market.client?.auth.currentUser?.id ?? market.email}',
      ),
      pages: [
        MaterialPage<void>(
          key: const ValueKey('market'),
          child: MarketShell(market: market),
        ),
      ],
      onDidRemovePage: (_) {},
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Pucallpa Market',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Lufga',
      scaffoldBackgroundColor: marketBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: marketRed,
        primary: actionRed,
        secondary: marketYellow,
        surface: const Color(0xFFFFF7F9),
      ),
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: 'Lufga',
        bodyColor: marketInk,
        displayColor: marketInk,
      ),
    ),
    home: FutureBuilder<void>(
      future: ready,
      builder: (context, snapshot) =>
          snapshot.connectionState == ConnectionState.done
          ? ListenableBuilder(listenable: market, builder: (_, _) => entrance())
          : const MarketSplash(),
    ),
  );
}
