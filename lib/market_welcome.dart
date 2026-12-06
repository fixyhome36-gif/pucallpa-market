import 'package:flutter/material.dart';
import 'market_design.dart';

class MarketLockup extends StatelessWidget {
  const MarketLockup({super.key, this.light = false});
  final bool light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Image.asset(
          'assets/images/market-mark.png',
          width: 39,
          height: 39,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(width: 9),
      Text(
        'Pucallpa\nMarket',
        style: TextStyle(
          height: .93,
          fontWeight: FontWeight.w900,
          fontSize: 18,
          letterSpacing: -.8,
          color: light ? Colors.white : marketInk,
        ),
      ),
    ],
  );
}

class MarketSplash extends StatelessWidget {
  const MarketSplash({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: marketRed,
    body: Center(
      child: Semantics(
        label: 'Cargando Pucallpa Market',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/market-mark.png',
              width: 138,
              height: 138,
              excludeFromSemantics: true,
            ),
            const Text(
              'Pucallpa Market',
              style: TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.5,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class MarketWelcome extends StatefulWidget {
  const MarketWelcome({super.key, required this.finish});
  final VoidCallback finish;
  @override
  State<MarketWelcome> createState() => _MarketWelcomeState();
}

class _MarketWelcomeState extends State<MarketWelcome> {
  final pages = PageController();
  int index = 0;
  static const slides = [
    (
      'COMERCIOS',
      'Compra en tu barrio.',
      'Encuentra comida, víveres y ferretería de los comercios de Pucallpa.',
      'shop',
      Color(0xFFFFE4EB),
    ),
    (
      'CARRITO',
      'Un solo carrito.',
      'Agrega productos de distintas tiendas y revisa cada entrega antes de confirmar.',
      'hero',
      Color(0xFFFFF1B2),
    ),
    (
      'ENTREGAS',
      'Sigue cada entrega.',
      'Mira qué comercio está preparando tu pedido y cuál ya salió rumbo a tu dirección.',
      'parcel',
      Color(0xFFFFD3DB),
    ),
  ];
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void move(int i) {
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(i);
      return;
    }
    pages.animateToPage(
      i,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFFAF7),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 12, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const MarketLockup(),
                    const Text(
                      'BIENVENIDO',
                      style: TextStyle(
                        color: marketMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: pages,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => index = i),
                  itemBuilder: (context, i) {
                    final s = slides[i];
                    return LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: (box.maxHeight * .55).clamp(150.0, 330.0),
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: s.$5,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: MarketArt(
                                        s.$4,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 14,
                                    left: 14,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: marketInk,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          '0${i + 1} / 03',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              s.$1,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                                color: actionRed,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.$2,
                              style: const TextStyle(
                                fontSize: 38,
                                height: 1.02,
                                letterSpacing: -1.6,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.$3,
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.35,
                                color: marketMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (int i = 0; i < slides.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 5),
                            child: Container(
                              width: i == index ? 30 : 10,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? actionRed
                                    : const Color(0xFFE0CCD1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    MarketButton(
                      index == 2 ? 'Crear mi cuenta' : 'Siguiente',
                      onTap: () =>
                          index == 2 ? widget.finish() : move(index + 1),
                    ),
                    SizedBox(
                      height: 48,
                      child: index > 0
                          ? TextButton(
                              onPressed: () => move(index - 1),
                              child: const Text('Volver'),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
