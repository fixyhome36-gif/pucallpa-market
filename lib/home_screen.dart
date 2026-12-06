import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'market_design.dart';
import 'market_state.dart';

class MarketHome extends StatefulWidget {
  const MarketHome({
    super.key,
    required this.market,
    required this.openProduct,
    required this.openCategory,
    required this.openCart,
    required this.openMembership,
    required this.openLocation,
    required this.openNotices,
    required this.addProduct,
  });
  final MarketState market;
  final ValueChanged<Product> openProduct, addProduct;
  final ValueChanged<String> openCategory;
  final VoidCallback openCart, openMembership, openLocation, openNotices;
  @override
  State<MarketHome> createState() => _MarketHomeState();
}

class _MarketHomeState extends State<MarketHome>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;
  final _pages = PageController();
  final _search = TextEditingController();
  Timer? _timer;
  int _scene = 0, _banner = 0, _tick = 0;
  bool _reduced = false, _foreground = true;
  static const _offers = [0, 2, 3];
  static const _scenes = [
    ['CADA SEMANA, ALGO NUEVO', 'ESTRENAMOS', 'OFERTAS'],
    ['EL SABOR DE PUCALLPA', 'HOY TOCA', 'DISFRUTAR'],
    ['FRESCURA PARA TU CASA', 'LLENA TU', 'CANASTA'],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_foreground) return;
      _tick++;
      if (_tick % 6 != 0) return;
      if (!_reduced) setState(() => _scene = (_scene + 1) % 3);
      if (!_reduced && _pages.hasClients) {
        _pages.animateToPage(
          (_banner + 1) % 3,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  void _syncMotion() {
    if (_reduced || !_foreground) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _motion.dispose();
    _pages.dispose();
    _search.dispose();
    super.dispose();
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 5, 12, 7),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: widget.openLocation,
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          widget.market.zoneName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: widget.openNotices,
              tooltip: 'Avisos',
              icon: Badge(
                isLabelVisible: widget.market.unreadNotices > 0,
                label: Text('${widget.market.unreadNotices}'),
                backgroundColor: marketYellow,
                textColor: marketInk,
                child: const Icon(
                  Icons.notifications_outlined,
                  color: Colors.white,
                ),
              ),
            ),
            IconButton(
              onPressed: widget.openCart,
              tooltip: 'Ver carrito',
              icon: Badge(
                label: Text('${widget.market.count}'),
                backgroundColor: Colors.white,
                textColor: marketRed,
                child: const Icon(
                  Icons.shopping_cart_outlined,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12, top: 2),
          child: Row(
            children: [
              MarketAvatar(
                name: widget.market.displayName,
                url: widget.market.avatarUrl,
                size: 42,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.market.firstName.isEmpty
                          ? '¡Hola!'
                          : '¡Hola, ${widget.market.firstName}!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'Tus compras del día, en un solo lugar.',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            onSubmitted: widget.market.rememberSearch,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: '¿Qué necesitas hoy?',
              prefixIcon: const Icon(Icons.search, size: 22),
              filled: true,
              fillColor: Colors.white,
              contentPadding: EdgeInsets.zero,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _hero(double width) => SizedBox(
    height: math.max(162, width * .4),
    child: ClipRect(
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          final seconds = _motion.value * 22;
          final floating = _reduced
              ? 0.0
              : math.sin(seconds * math.pi * 2 / 3.7);
          return Stack(
            children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(.4, 0),
                      radius: .9,
                      colors: [Color(0xFFFFF5AD), Color(0xFFFF8F69), marketRed],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: SunRays(_reduced ? 0 : _motion.value * math.pi * 2),
                ),
              ),
              Positioned(
                right: -width * .04,
                top: 6 + floating * 4,
                width: width * .56,
                height: width * .37,
                child: Transform.rotate(
                  angle: floating * .018,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                        Colors.transparent,
                      ],
                      stops: [0, .13, .94, 1],
                    ).createShader(rect),
                    child: const MarketArt('hero', fit: BoxFit.contain),
                  ),
                ),
              ),
              Positioned(
                left: width * .05,
                top: 17,
                width: width * .65,
                child: AnimatedSwitcher(
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  duration: _reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 650),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(-.08, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(_scene),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _scenes[_scene][0],
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _scenes[_scene][1],
                        style: TextStyle(
                          fontSize: width * .063,
                          height: 1.05,
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          shadows: const [
                            Shadow(
                              color: Color(0xFFBB002B),
                              offset: Offset(1, 3),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _scenes[_scene][2],
                        style: TextStyle(
                          fontSize: width * .084,
                          height: 1.05,
                          color: marketYellow,
                          fontWeight: FontWeight.w900,
                          shadows: const [
                            Shadow(
                              color: Color(0xFFBB002B),
                              offset: Offset(1, 3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: width * .31,
                top: 8 + math.sin(seconds * math.pi / 2) * 4,
                child: Transform.rotate(
                  angle: -.3,
                  child: Container(
                    color: marketYellow,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    child: const Text(
                      '%',
                      style: TextStyle(
                        color: marketRed,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: 14 - math.sin(seconds * math.pi * 2 / 4.7) * 6,
                child: const CircleAvatar(
                  radius: 12,
                  backgroundColor: marketYellow,
                  child: Text(
                    'S/',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFFBD6600),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: width * .48,
                top: 72,
                child: Opacity(
                  opacity:
                      .55 + .45 * math.sin(seconds * math.pi * 2 / 2.5).abs(),
                  child: const Text(
                    '✦',
                    style: TextStyle(fontSize: 25, color: Color(0xFFFFF8B4)),
                  ),
                ),
              ),
              Positioned(
                bottom: 1,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    3,
                    (index) => Semantics(
                      label: 'Promoción ${index + 1}',
                      button: true,
                      child: GestureDetector(
                        onTap: () => setState(() => _scene = index),
                        child: SizedBox(
                          width: 27,
                          height: 30,
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: _scene == index ? 17 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: _scene == index
                                    ? Colors.white
                                    : Colors.white54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _categories() => MarketPanel(
    padding: 5,
    color: Colors.white,
    child: Row(
      children: List.generate(5, (index) {
        const labels = ['Comida', 'Mercado', 'Ferretería', 'Tiendas', 'Más'];
        const arts = ['catFood', 'catMarket', 'catTools', 'catShop'];
        return Expanded(
          child: InkWell(
            onTap: () =>
                widget.openCategory(index < 3 ? labels[index] : 'Todos'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                children: [
                  SizedBox(
                    width: 49,
                    height: 45,
                    child: index < 4
                        ? MarketArt(arts[index], fit: BoxFit.contain)
                        : const CircleAvatar(
                            backgroundColor: Color(0xFFE0EDFF),
                            child: Icon(
                              Icons.more_horiz,
                              color: Color(0xFF086BFB),
                            ),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[index],
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    ),
  );

  Widget _membership() => MarketPanel(
    padding: 12,
    color: const Color(0xFFFFE4EB),
    child: InkWell(
      onTap: widget.openMembership,
      child: Row(
        children: [
          const Icon(
            Icons.workspace_premium_outlined,
            color: marketRed,
            size: 32,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.market.isMember
                      ? 'Tu membresía está activa'
                      : 'Membresía · Próximamente',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: actionRed,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Conoce los beneficios para tu barrio',
                  style: TextStyle(fontSize: 12, color: marketMuted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: actionRed),
        ],
      ),
    ),
  );
  Widget _offerBanner(Product product, int index) => InkWell(
    onTap: () => widget.openProduct(product),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFF5F5), Color(0xFFFFCFD9)],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: box.maxWidth * .46,
                child: MarketArt(product.art, fit: BoxFit.contain),
              ),
              Positioned(
                left: 10,
                top: 12,
                width: box.maxWidth * .51,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 19,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(product.store, style: const TextStyle(fontSize: 11)),
                    const SizedBox(height: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: marketRed,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Text(
                                '${widget.market.isMember ? 'Miembro' : 'Precio'} ${money(widget.market.priceFor(product))}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Miembro ${money(product.price)}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: marketMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 10,
                right: 7,
                child: Transform.rotate(
                  angle: -.18,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 6,
                    ),
                    color: const Color(0xFF00A6E5),
                    child: Text(
                      index == 0 ? 'NUEVO' : 'OFERTA',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _banners() => MarketPanel(
    padding: 6,
    color: const Color(0xFFFFCBD7),
    child: Column(
      children: [
        Row(
          children: List.generate(5, (i) {
            const labels = [
              'Comida',
              'Bodega',
              'Frescos',
              'Hogar',
              'Ferretería',
            ];
            return Expanded(
              child: InkWell(
                onTap: () {
                  if (i == 0 || i == 1 || i == 4) {
                    _pages.animateToPage(
                      i == 4 ? 2 : i,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  } else {
                    widget.openCategory('Mercado');
                  }
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .85),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: actionRed,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 132,
          child: PageView.builder(
            controller: _pages,
            itemCount: 3,
            onPageChanged: (value) => setState(() => _banner = value),
            itemBuilder: (_, index) =>
                _offerBanner(products[_offers[index]], index),
          ),
        ),
        SizedBox(
          height: 35,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Banner anterior',
                onPressed: () => _pages.animateToPage(
                  (_banner + 2) % 3,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                ),
                icon: const Icon(
                  Icons.chevron_left,
                  size: 18,
                  color: actionRed,
                ),
              ),
              for (var i = 0; i < 3; i++)
                InkWell(
                  onTap: () => _pages.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  ),
                  child: SizedBox(
                    width: 27,
                    height: 32,
                    child: Center(
                      child: Container(
                        width: _banner == i ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _banner == i
                              ? marketRed
                              : const Color(0xFFED9CAB),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Banner siguiente',
                onPressed: () => _pages.animateToPage(
                  (_banner + 1) % 3,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                ),
                icon: const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: actionRed,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _card(Product product) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          color: marketRed,
          padding: const EdgeInsets.all(3),
          child: Text(
            product.available ? 'DISPONIBLE' : 'NO DISPONIBLE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        InkWell(
          onTap: () => widget.openProduct(product),
          child: SizedBox(
            height: 62,
            width: double.infinity,
            child: MarketArt(product.art, fit: BoxFit.contain),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(5, 7, 5, 0),
          child: InkWell(
            onTap: () => widget.openProduct(product),
            child: SizedBox(
              height: 30,
              child: Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: SizedBox(
            height: 30,
            child: Text(
              product.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.3,
                color: marketMuted,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(3, 4, 2, 5),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: marketRed,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      money(widget.market.priceFor(product)),
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.1,
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Semantics(
                label: 'Agregar ${product.name}',
                button: true,
                child: InkWell(
                  onTap: product.available
                      ? () => widget.addProduct(product)
                      : null,
                  child: const SizedBox(
                    width: 34,
                    height: 38,
                    child: CircleAvatar(
                      backgroundColor: marketRed,
                      child: Icon(Icons.add, color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: marketRed,
    child: LayoutBuilder(
      builder: (context, box) {
        final matches = products
            .where(
              (p) =>
                  p.active &&
                  normalized(
                    '${p.name} ${p.description} ${p.store}',
                  ).contains(normalized(_search.text)),
            )
            .toList();
        return Column(
          children: [
            _header(),
            _hero(box.maxWidth),
            Padding(
              padding: const EdgeInsets.all(7),
              child: Column(
                children: [
                  _categories(),
                  verticalSpace(8),
                  _membership(),
                  verticalSpace(8),
                  _banners(),
                  verticalSpace(12),
                  const Text(
                    'TU BARRIO · TODO MÁS CERCA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  verticalSpace(10),
                  if (matches.isEmpty)
                    MarketPanel(
                      child: Column(
                        children: [
                          heading('No encontramos resultados'),
                          verticalSpace(),
                          supporting(
                            'Prueba con “fruta”, “menú” o el nombre del comercio.',
                          ),
                        ],
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: matches.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: box.maxWidth < 350 ? 2 : 3,
                        mainAxisExtent: 202,
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 6,
                      ),
                      itemBuilder: (_, index) => _card(matches[index]),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
