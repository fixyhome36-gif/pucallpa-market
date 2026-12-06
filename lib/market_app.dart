import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'market_features.dart';
import 'market_operations.dart';
import 'home_screen.dart';
import 'market_design.dart';
import 'market_state.dart';
import 'market_errors.dart';

class _GlassTabBar extends StatelessWidget {
  const _GlassTabBar({
    required this.route,
    required this.height,
    required this.onSelect,
  });
  final String route;
  final double height;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x332D1121),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            height: height,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: const Color(0xE6FFFFFF)),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xF5FFFFFF),
                  Color(0xC6FFF4F8),
                  Color(0xACFFF0F5),
                  Color(0xEDFFFFFF),
                ],
                stops: [0, .32, .76, 1],
              ),
            ),
            child: Row(
              children: [
                for (final tab in const [
                  ('inicio', 'Inicio', 'tab_home.svg'),
                  ('categorias', 'Categorías', 'tab_categories.svg'),
                  ('pedidos', 'Pedidos', 'tab_orders.svg'),
                  ('cuenta', 'Cuenta', 'tab_account.svg'),
                ])
                  Expanded(
                    child: Semantics(
                      selected: route == tab.$1,
                      button: true,
                      child: Material(
                        color: route == tab.$1
                            ? const Color(0xBCFFFFFF)
                            : Colors.transparent,
                        borderRadius: radius,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onSelect == null
                              ? null
                              : () => onSelect!(tab.$1),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SvgPicture.asset(
                                'assets/images/${tab.$3}',
                                width: 24,
                                height: 24,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                                colorFilter: ColorFilter.mode(
                                  route == tab.$1 ? actionRed : marketInk,
                                  BlendMode.srcIn,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                tab.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.25,
                                  fontWeight: route == tab.$1
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: route == tab.$1
                                      ? actionRed
                                      : marketInk,
                                ),
                              ),
                            ],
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
  }
}

class MarketShell extends StatefulWidget {
  const MarketShell({super.key, required this.market});
  final MarketState market;
  @override
  State<MarketShell> createState() => _MarketShellState();
}

class _MarketShellState extends State<MarketShell> with WidgetsBindingObserver {
  MarketState get market => widget.market;
  String route = 'inicio', category = 'Todos', query = '', sort = 'relevancia';
  Product? _selectedProduct;
  Product get selectedProduct => _selectedProduct!;
  MarketOrder? selectedOrder;
  final backStack = <String>[];
  final scroll = ScrollController();
  final offsets = <String, double>{};
  final form = GlobalKey<FormState>();
  final receiver = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final reference = TextEditingController();
  final note = TextEditingController();
  final search = TextEditingController();
  int draftQuantity = 1;
  bool busy = false, availableOnly = false;
  int? maxPrice;
  String? editingAddressId;
  int? reviewedTotal;
  String? supportOrderId;
  Timer? refreshTimer;
  bool foreground = true;
  String visibleEmail = '';
  Object? actionError;
  static const titles = {
    'inicio': 'Pucallpa Market',
    'categorias': 'Categorías',
    'comercio': 'Comercio',
    'producto': 'Producto',
    'carrito': 'Mi carrito',
    'direccion': 'Dirección de entrega',
    'pago': 'Finalizar pedido',
    'confirmacion': 'Pedido confirmado',
    'pedidos': 'Mis pedidos',
    'seguimiento': 'Seguimiento',
    'membresia': 'Tu membresía',
    'cuenta': 'Mi cuenta',
    'avisos': 'Avisos',
    'ubicacion': 'Tu ubicación',
    'favoritos': 'Mis favoritos',
    'direcciones': 'Mis direcciones',
    'ayuda': 'Ayuda y soporte',
    'gestion': 'Administración',
  };

  @override
  void initState() {
    super.initState();
    receiver.text = market.receiver;
    phone.text = market.phone;
    address.text = market.address;
    reference.text = market.reference;
    visibleEmail = market.email;
    market.addListener(_refresh);
    WidgetsBinding.instance.addObserver(this);
    refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (foreground && !busy) market.refresh();
    });
  }

  void _refresh() {
    if (!mounted) return;
    if (visibleEmail != market.email) {
      visibleEmail = market.email;
      selectedOrder = null;
      editingAddressId = null;
      receiver.text = market.receiver;
      phone.text = market.phone;
      address.text = market.address;
      reference.text = market.reference;
      if (['seguimiento', 'confirmacion', 'gestion'].contains(route)) {
        route = 'cuenta';
      }
    }
    if (market.recoveryRequested) route = 'cuenta';
    if (market.recoveredOrderId != null) {
      selectedOrder = market.orders
          .where((o) => o.id == market.recoveredOrderId)
          .firstOrNull;
      market.recoveredOrderId = null;
      if (selectedOrder != null) route = 'confirmacion';
    }
    if (selectedOrder != null) {
      selectedOrder =
          [
            ...market.orders,
            ...market.managedOrders,
          ].where((o) => o.id == selectedOrder!.id).firstOrNull ??
          selectedOrder;
    }
    final product = _selectedProduct;
    if (product != null) {
      _selectedProduct =
          products.where((p) => p.id == product.id).firstOrNull ?? product;
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground) market.refresh();
  }

  Future<void> action(
    Future<void> Function() run, {
    String? fallback,
    SnackBarAction? retry,
    bool showNotice = true,
  }) async {
    if (busy) return;
    setState(() {
      busy = true;
      actionError = null;
    });
    try {
      await run();
    } catch (e, stackTrace) {
      logMarketError(e, stackTrace);
      if (mounted) {
        actionError = e;
        if (showNotice) {
          final message = fallback == null
              ? friendlyError(e)
              : friendlyError(e, fallback: fallback);
          showActionNotice(message, action: retry);
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void showActionNotice(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          action: action,
        ),
      );
  }

  bool get catalogUnavailable =>
      market.catalogError != null && !products.any((product) => product.active);

  Future<void> refreshFromScreen() async {
    if (market.loading) return;
    final startingRoute = route;
    await market.refresh();
    final message = market.connectionError;
    if (!mounted || route != startingRoute || message == null) return;
    if ((catalogUnavailable &&
            const {'inicio', 'categorias'}.contains(route)) ||
        route == 'pago') {
      return;
    }
    showActionNotice(
      message,
      action: SnackBarAction(label: 'Reintentar', onPressed: refreshFromScreen),
    );
  }

  Widget retryNotice(String message) => MarketPanel(
    child: stack([
      Text(message),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: market.loading ? null : refreshFromScreen,
          child: Text(market.loading ? 'Cargando…' : 'Reintentar'),
        ),
      ),
    ]),
  );

  Future<String?> askText(
    String title, {
    String initial = '',
    int minimum = 1,
    int maximum = 250,
  }) async {
    final controller = TextEditingController(text: initial);
    final key = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: key,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: maximum,
            validator: (v) => (v ?? '').trim().length < minimum
                ? 'Escribe al menos $minimum caracteres.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    return result;
  }

  void useAddress(Map<String, dynamic> saved, {bool edit = false}) {
    market.selectAddress(saved);
    receiver.text = market.receiver;
    phone.text = market.phone;
    address.text = market.address;
    reference.text = market.reference;
    editingAddressId = edit ? saved['id'] as String : null;
    go('direccion');
  }

  Future<void> saveAddress() async {
    syncAddress();
    if (!form.currentState!.validate()) return;
    if (!market.signedIn) {
      go('cuenta');
      return;
    }
    final old = market.addresses
        .where((a) => a['id'] == editingAddressId)
        .firstOrNull;
    final label = await askText(
      'Nombre de esta dirección',
      initial: old?['label'] ?? 'Casa',
      maximum: 50,
    );
    if (label == null || !mounted) return;
    await saveNamedAddress(label, editingAddressId);
  }

  Future<void> saveNamedAddress(String label, String? id) async {
    if (busy || route != 'direccion' || editingAddressId != id) return;
    syncAddress();
    if (form.currentState?.validate() != true) return;
    await action(
      () => market.saveAddress(label, id: id),
      fallback: 'No pudimos guardar tu dirección. Inténtalo de nuevo.',
      retry: SnackBarAction(
        label: 'Volver a guardar',
        onPressed: () => saveNamedAddress(label, id),
      ),
    );
    if (mounted && actionError == null) go('direcciones');
  }

  void removeProduct(Product p) {
    final quantity = market.quantities[p.id],
        note = market.notes[p.id],
        sub = market.substitutions[p.id];
    market.setQuantity(p.id, 0);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${p.name} eliminado'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () {
            final current = productById(p.id);
            if (market.add(current, quantity, note)) {
              market.substitutions[p.id] = sub;
              market.changed();
            }
          },
        ),
      ),
    );
  }

  Future<void> favorite(Product p) async {
    if (!market.signedIn) {
      go('cuenta');
      return;
    }
    await action(() => market.toggleFavorite(p.id));
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    market.removeListener(_refresh);
    for (final controller in [
      receiver,
      phone,
      address,
      reference,
      note,
      search,
    ]) {
      controller.dispose();
    }
    scroll.dispose();
    super.dispose();
  }

  void go(String target, {bool remember = true}) {
    if (busy) return;
    if (target == 'pago' && market.count == 0) {
      target = 'carrito';
    }
    if (target == 'pago' && !market.validAddress) target = 'direccion';
    if (target == 'pago' && route != 'pago') reviewedTotal = market.total;
    if (['confirmacion', 'seguimiento'].contains(target) &&
        selectedOrder == null) {
      target = 'pedidos';
    }
    if (scroll.hasClients) offsets[route] = scroll.offset;
    if (remember && route != target) backStack.add(route);
    setState(() {
      route = target;
      actionError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.jumpTo(
          (offsets[target] ?? 0).clamp(0, scroll.position.maxScrollExtent),
        );
      }
    });
  }

  void openProduct(Product product) {
    _selectedProduct = product;
    draftQuantity = 1;
    note.text = market.notes[product.id];
    offsets['producto'] = 0;
    go('producto');
  }

  void add(Product product) {
    final added = market.add(product, 1);
    if (!added) {
      showProductUnavailable(product);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text('${product.name} agregado al carrito'),
      ),
    );
  }

  void showProductUnavailable(Product product) => showActionNotice(
    !product.isOpen
        ? 'Este comercio está cerrado. Puedes seguir explorando el catálogo.'
        : !product.available
        ? 'Este producto se agotó. Puedes seguir explorando el catálogo.'
        : 'No hay suficientes unidades. Reduce la cantidad e inténtalo de nuevo.',
    action: !product.available
        ? SnackBarAction(
            label: 'Ver productos',
            onPressed: () => go('categorias'),
          )
        : null,
  );

  void syncAddress() {
    market.receiver = receiver.text;
    market.phone = phone.text;
    market.address = address.text;
    market.reference = reference.text;
    market.changed();
  }

  Widget sections(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children
        .map(
          (child) => child is CampaignHero
              ? child
              : Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                  child: child,
                ),
        )
        .toList(),
  );
  Widget stack(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) verticalSpace(12),
        children[i],
      ],
    ],
  );
  Widget hero(
    String eyebrow,
    String title,
    String highlight,
    String description, {
    String art = 'shop',
    bool center = false,
  }) => CampaignHero(
    eyebrow: eyebrow,
    title: title,
    highlight: highlight,
    description: description,
    art: art,
    center: center,
  );
  Widget price(int cents, {double size = 24}) => Text(
    money(cents),
    style: TextStyle(
      fontSize: size,
      height: 1.25,
      fontWeight: FontWeight.w900,
      color: actionRed,
      letterSpacing: -.6,
    ),
  );
  Widget summary({MarketOrder? order}) {
    final sub = order?.subtotal ?? market.subtotal;
    final savings = order?.savings ?? market.savings;
    final shipping = order?.shipping ?? market.shipping;
    return MarketPanel(
      color: const Color(0xFFFFF8E8),
      child: stack([
        heading('Resumen de tu compra'),
        summaryRow('Productos a precio regular', money(sub + savings)),
        summaryRow('Descuento de miembro', '− ${money(savings)}'),
        summaryRow(
          savings > 0 ? 'Productos con descuento' : 'Productos',
          money(sub),
        ),
        summaryRow('Entregas por comercio', money(shipping)),
        const Divider(color: Color(0xFFF0DFB9)),
        Row(
          children: [
            Expanded(child: heading('Total')),
            price(sub + shipping, size: 21),
          ],
        ),
      ]),
    );
  }

  Widget summaryRow(String label, String value) => Row(
    children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
      const SizedBox(width: 8),
      Text(value, style: const TextStyle(fontSize: 12)),
    ],
  );
  Widget quantity(int amount, VoidCallback? minus, VoidCallback? plus) =>
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFEDD8DF)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Reducir cantidad',
              onPressed: minus,
              icon: const Icon(Icons.remove, color: actionRed, size: 18),
            ),
            Text(
              '$amount',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            IconButton(
              tooltip: 'Aumentar cantidad',
              onPressed: plus,
              icon: const Icon(Icons.add, color: actionRed, size: 18),
            ),
          ],
        ),
      );
  Widget art(String name, {double height = 100, double? width}) => SizedBox(
    width: width,
    height: height,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: MarketArt(name),
    ),
  );
  Widget input(
    TextEditingController controller,
    String label, {
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) => TextFormField(
    controller: controller,
    onChanged: (_) => syncAddress(),
    validator: validator,
    keyboardType: keyboardType,
    style: const TextStyle(fontSize: 16),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    ),
  );

  Widget productCard(Product product) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFFFFFAF6),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFF0CDD5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => openProduct(product),
          child: art(product.art, height: 90, width: double.infinity),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MarketPill(
                market.isMember ? 'Precio miembro' : 'Precio regular',
                icon: Icons.workspace_premium_outlined,
              ),
              verticalSpace(6),
              InkWell(
                onTap: () => openProduct(product),
                child: SizedBox(
                  height: 40,
                  child: Text(
                    product.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 36, child: supporting(product.description)),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: price(market.priceFor(product)),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Agregar ${product.name}',
                    onPressed: product.available ? () => add(product) : null,
                    style: IconButton.styleFrom(backgroundColor: marketRed),
                    icon: const Icon(Icons.add, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget catalog({bool merchant = false, bool favorites = false}) {
    final matches = products.where((p) {
      if (!p.active) return false;
      if (favorites && !market.favorites.contains(p.id)) return false;
      if (availableOnly && !p.available) return false;
      if (maxPrice != null && market.priceFor(p) > maxPrice!) return false;
      if (merchant && p.store != selectedProduct.store) return false;
      if (!merchant && category != 'Todos' && p.category != category) {
        return false;
      }
      final haystack = normalized(
        '${p.name} ${p.description} ${p.store} ${p.category}',
      );
      return normalized(query).split(RegExp(r'\s+')).every(haystack.contains);
    }).toList();
    if (sort == 'menor') {
      matches.sort((a, b) => market.priceFor(a).compareTo(market.priceFor(b)));
    }
    if (sort == 'mayor') {
      matches.sort((a, b) => market.priceFor(b).compareTo(market.priceFor(a)));
    }
    if (sort == 'nombre') matches.sort((a, b) => a.name.compareTo(b.name));
    return sections([
      hero(
        favorites
            ? 'Tus favoritos'
            : merchant
            ? 'Comercios de tu barrio'
            : 'Todo cerca de ti',
        merchant ? selectedProduct.store.split(' ').first : 'Tu barrio.',
        merchant
            ? selectedProduct.store.split(' ').skip(1).join(' ')
            : 'Mil opciones.',
        merchant
            ? 'Productos y disponibilidad del comercio.'
            : 'Lo rico, lo fresco y lo que hace falta.',
      ),
      TextField(
        controller: search,
        onChanged: (value) => setState(() => query = value),
        onSubmitted: market.rememberSearch,
        decoration: InputDecoration(
          hintText: 'Buscar productos o comercios',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      if (query.isEmpty && market.recentSearches.isNotEmpty)
        Wrap(
          spacing: 6,
          children: market.recentSearches
              .map(
                (q) => ActionChip(
                  label: Text(q),
                  onPressed: () => setState(() {
                    query = q;
                    search.text = q;
                  }),
                ),
              )
              .toList(),
        ),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          FilterChip(
            label: const Text('Disponibles'),
            selected: availableOnly,
            onSelected: (v) => setState(() => availableOnly = v),
          ),
          PopupMenuButton<String>(
            initialValue: sort,
            onSelected: (v) => setState(() => sort = v),
            itemBuilder: (_) => [
              for (final item in [
                ('relevancia', 'Relevancia'),
                ('menor', 'Menor precio'),
                ('mayor', 'Mayor precio'),
                ('nombre', 'Nombre'),
              ])
                PopupMenuItem(value: item.$1, child: Text(item.$2)),
            ],
            child: const Chip(label: Text('Ordenar'), avatar: Icon(Icons.sort)),
          ),
          PopupMenuButton<int>(
            onSelected: (v) => setState(() => maxPrice = v == 0 ? null : v),
            itemBuilder: (_) => [
              for (final v in [0, 1000, 2000, 5000])
                PopupMenuItem(
                  value: v,
                  child: Text(v == 0 ? 'Sin límite' : 'Hasta ${money(v)}'),
                ),
            ],
            child: Chip(
              label: Text(
                maxPrice == null ? 'Precio' : 'Hasta ${money(maxPrice!)}',
              ),
            ),
          ),
        ],
      ),
      if (merchant)
        MarketPill(
          selectedProduct.isOpen
              ? 'Abierto · ${selectedProduct.etaMin}–${selectedProduct.etaMax} min estimados'
              : 'Comercio cerrado',
          green: selectedProduct.isOpen,
          icon: Icons.schedule,
        )
      else
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['Todos', 'Comida', 'Mercado', 'Ferretería']
              .map(
                (label) => ChoiceChip(
                  label: Text(label),
                  selected: category == label,
                  onSelected: (_) => setState(() => category = label),
                  selectedColor: const Color(0xFFFFCBD9),
                ),
              )
              .toList(),
        ),
      if (!merchant && !favorites && market.stores.isNotEmpty)
        MarketPanel(
          child: stack([
            heading('Comercios'),
            for (final store in market.stores.where(
              (s) => normalized(s['name']).contains(normalized(query)),
            ))
              if (products.any((p) => p.active && p.storeId == store['id']))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.storefront_outlined,
                    color: actionRed,
                  ),
                  title: Text(store['name']),
                  subtitle: Text(
                    store['is_open']
                        ? '${store['eta_min']}–${store['eta_max']} min estimados'
                        : 'Cerrado',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    _selectedProduct = products.firstWhere(
                      (p) => p.active && p.storeId == store['id'],
                    );
                    query = '';
                    search.clear();
                    go('comercio');
                  },
                ),
          ]),
        ),
      MarketPanel(
        child: stack([
          heading(
            query.isEmpty
                ? (favorites
                      ? 'Mis favoritos'
                      : merchant
                      ? 'Productos del comercio'
                      : 'Productos del barrio')
                : 'Resultados',
          ),
          if (matches.isEmpty)
            supporting(
              'No encontramos resultados. Prueba con “menú” o “fruta”.',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: matches.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 310,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
              ),
              itemBuilder: (_, index) => productCard(matches[index]),
            ),
        ]),
      ),
    ]);
  }

  Widget productDetail() => sections([
    Container(
      height: 220,
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFFE4DF), Color(0xFFFFD0C7)],
        ),
      ),
      child: art(selectedProduct.art, height: 190),
    ),
    MarketPanel(
      child: stack([
        Text(
          selectedProduct.name,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        TextButton(
          onPressed: () {
            query = '';
            search.clear();
            go('comercio');
          },
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.zero,
          ),
          child: Text('${selectedProduct.store} ›'),
        ),
        Row(
          children: [
            Expanded(child: Text(selectedProduct.description)),
            IconButton(
              tooltip: 'Guardar favorito',
              onPressed: busy ? null : () => favorite(selectedProduct),
              icon: Icon(
                market.favorites.contains(selectedProduct.id)
                    ? Icons.favorite
                    : Icons.favorite_border,
                color: actionRed,
              ),
            ),
          ],
        ),
        MarketPill(
          selectedProduct.available
              ? '${selectedProduct.stock} disponibles · ${selectedProduct.etaMin}–${selectedProduct.etaMax} min estimados'
              : selectedProduct.isOpen
              ? 'Producto agotado'
              : 'Comercio cerrado',
          green: selectedProduct.available,
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [marketRed, Color(0xFFFF4774)],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      market.isMember ? 'Tu precio de miembro' : 'Tu precio',
                      style: TextStyle(color: Colors.white, fontSize: 11),
                    ),
                    Text(
                      money(market.priceFor(selectedProduct)),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  Text(
                    market.isMember ? 'Precio regular' : 'Precio miembro',
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                  Text(
                    money(
                      market.isMember
                          ? selectedProduct.regular
                          : selectedProduct.price,
                    ),
                    style: TextStyle(
                      color: Colors.white,
                      decoration: market.isMember
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        MarketPill(
          'Hoy ahorras ${money(selectedProduct.regular - market.priceFor(selectedProduct))}',
          icon: Icons.auto_awesome_outlined,
        ),
        TextField(
          controller: note,
          maxLength: 180,
          decoration: InputDecoration(
            labelText: 'Nota para el comercio (opcional)',
            hintText: 'Ej.: sin cubiertos',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        Row(
          children: [
            const Expanded(child: Text('Cantidad')),
            quantity(
              draftQuantity,
              draftQuantity > 1 ? () => setState(() => draftQuantity--) : null,
              draftQuantity < selectedProduct.stock && draftQuantity < 20
                  ? () => setState(() => draftQuantity++)
                  : null,
            ),
          ],
        ),
      ]),
    ),
    MarketButton(
      'Agregar $draftQuantity · ${money(market.priceFor(selectedProduct) * draftQuantity)}',
      onTap: !selectedProduct.available
          ? null
          : () {
              if (market.add(selectedProduct, draftQuantity, note.text)) {
                go('carrito');
              } else {
                showProductUnavailable(selectedProduct);
              }
            },
    ),
    supporting('Disponibilidad y entrega al confirmar tu dirección.'),
  ]);

  Widget cart() {
    final chosen = products.where((p) => market.quantities[p.id] > 0).toList();
    final stores = chosen.map((p) => p.store).toSet();
    return sections([
      hero(
        'Tu carrito',
        'Todo listo',
        'para ti.',
        'Tus tiendas favoritas, en una sola compra.',
      ),
      if (chosen.isEmpty)
        MarketPanel(
          child: stack([
            heading('Tu carrito está vacío'),
            supporting('Busca algo rico o lo que falta en casa.'),
            MarketButton('Explorar productos', onTap: () => go('inicio')),
          ]),
        ),
      for (final store in stores)
        MarketPanel(
          child: stack([
            Row(
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  color: actionRed,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(child: heading(store)),
              ],
            ),
            for (final product in chosen.where((p) => p.store == store)) ...[
              const Divider(color: Color(0xFFF0CCD6)),
              Row(
                children: [
                  art(product.art, width: 70, height: 65),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => openProduct(product),
                          child: Text(
                            product.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        supporting(product.description),
                        if (!product.available ||
                            market.quantities[product.id] > product.stock)
                          const Text(
                            'Revisa la disponibilidad de este producto.',
                            style: TextStyle(color: actionRed),
                          ),
                        if (market.notes[product.id].isNotEmpty)
                          supporting(market.notes[product.id]),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Eliminar ${product.name}',
                    onPressed: () => removeProduct(product),
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 19,
                      color: actionRed,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: price(
                        market.priceFor(product) *
                            market.quantities[product.id],
                        size: 22,
                      ),
                    ),
                  ),
                  quantity(
                    market.quantities[product.id],
                    () => market.setQuantity(
                      product.id,
                      market.quantities[product.id] - 1,
                    ),
                    product.available &&
                            market.quantities[product.id] < product.stock &&
                            market.quantities[product.id] < 20
                        ? () => market.setQuantity(
                            product.id,
                            market.quantities[product.id] + 1,
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ]),
        ),
      if (chosen.isNotEmpty) ...[
        for (final p in chosen)
          MarketPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading('Indicaciones: ${p.name}'),
                TextButton(
                  onPressed: () async {
                    final value = await askText(
                      'Nota para el comercio',
                      initial: market.notes[p.id],
                      minimum: 0,
                      maximum: 180,
                    );
                    if (value != null) {
                      market.notes[p.id] = value;
                      market.changed();
                    }
                  },
                  child: Text(
                    market.notes[p.id].isEmpty
                        ? 'Agregar indicaciones'
                        : market.notes[p.id],
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: market.substitutions[p.id],
                  decoration: const InputDecoration(
                    labelText: 'Si no está disponible',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'consultar',
                      child: Text('Consultar antes de sustituir'),
                    ),
                    DropdownMenuItem(
                      value: 'quitar',
                      child: Text('Quitar del pedido'),
                    ),
                  ],
                  onChanged: (v) {
                    market.substitutions[p.id] = v!;
                    market.changed();
                  },
                ),
              ],
            ),
          ),
        MarketPill(
          '${money(market.savings)} · Ya estás ahorrando',
          icon: Icons.workspace_premium_outlined,
        ),
        summary(),
        MarketButton('Elegir dirección', onTap: () => go('direccion')),
        MarketButton(
          'Seguir comprando',
          onTap: () => go('categorias'),
          secondary: true,
        ),
        supporting(
          'Cada comercio genera una entrega independiente. La comida no espera a otros comercios. Revisa las tarifas antes de confirmar.',
        ),
      ],
    ]);
  }

  Widget addressForm() => sections([
    hero(
      'Entrega',
      '¿Dónde',
      'lo recibes?',
      'Completa los datos de quien recibirá tu pedido.',
      art: 'parcel',
    ),
    if (market.addresses.isNotEmpty)
      MarketPanel(
        child: Column(
          children: [
            heading('Usar una dirección guardada'),
            for (final a in market.addresses)
              ListTile(
                title: Text(a['label']),
                subtitle: Text(a['address']),
                onTap: () => useAddress(a),
              ),
          ],
        ),
      ),
    MarketPanel(
      child: Form(
        key: form,
        child: stack([
          input(
            receiver,
            'Nombre de quien recibe',
            validator: (v) => (v ?? '').trim().length < 3
                ? 'Escribe el nombre de quien recibe.'
                : null,
          ),
          input(
            phone,
            'Celular',
            keyboardType: TextInputType.phone,
            validator: (v) =>
                RegExp(r'^9\d{8}$').hasMatch((v ?? '').replaceAll(' ', ''))
                ? null
                : 'Usa 9 dígitos y comienza por 9.',
          ),
          DropdownButtonFormField<String>(
            key: ValueKey(market.zone),
            initialValue: market.zone,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Zona de entrega',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final z in market.zones.where((z) => z['active'] == true))
                DropdownMenuItem(
                  value: z['id'] as String,
                  child: Text('${z['name']} · ${money(z['fee'])} por comercio'),
                ),
            ],
            onChanged: (value) {
              market.zone = value!;
              market.changed();
            },
            validator: (v) =>
                v == 'fuera' ? 'Esta zona no tiene cobertura.' : null,
          ),
          input(
            address,
            'Calle y número',
            hint: 'Ej.: Jr. Ucayali 123',
            validator: (v) => (v ?? '').trim().length < 8
                ? 'Indica la calle y el número.'
                : null,
          ),
          input(reference, 'Referencia (opcional)'),
          MarketButton(
            'Guardar dirección',
            secondary: true,
            onTap: busy ? null : saveAddress,
          ),
          if (market.count > 0)
            MarketButton(
              'Revisar pedido',
              onTap: () {
                syncAddress();
                if (form.currentState!.validate()) go('pago');
              },
            ),
        ]),
      ),
    ),
    supporting(
      'Selecciona una zona habilitada. El envío se calcula por comercio.',
    ),
  ]);

  Widget paymentView() => sections([
    hero(
      'Revisa tu pedido',
      'Todo listo.',
      'Todo claro.',
      'Confirma los productos y las entregas.',
      art: 'parcel',
    ),
    MarketPanel(
      child: stack([
        heading('Datos de entrega'),
        Text('${market.receiver} · ${market.phone}'),
        Text(market.address),
        supporting('${market.zoneName} · ${market.reference}'),
        TextButton(
          onPressed: busy ? null : () => go('direccion'),
          child: const Text('Editar dirección'),
        ),
      ]),
    ),
    MarketPanel(
      child: stack([
        heading('${market.cartStores.length} entregas'),
        for (final store in market.cartStores)
          summaryRow(store, money(market.zoneFee)),
        supporting(
          'Cada comercio prepara y envía su parte. La comida se entrega sin esperar las demás compras.',
        ),
      ]),
    ),
    summary(),
    if (reviewedTotal != market.total)
      MarketPanel(
        child: stack([
          const Text(
            'El total cambió desde tu última revisión. Comprueba los precios y las entregas.',
          ),
          MarketButton(
            'Aceptar total actualizado',
            onTap: () => setState(() => reviewedTotal = market.total),
          ),
        ]),
      ),
    const MarketPanel(
      child: Text(
        'Pagos pendientes de habilitar. Confirmar registra tu pedido sin realizar ningún cobro.',
      ),
    ),
    if (!market.cartAvailable)
      const MarketPanel(
        child: Text(
          'Hay productos agotados o cantidades que superan el stock. Actualiza tu carrito.',
        ),
      ),
    if (!market.signedIn)
      MarketButton('Iniciar sesión para confirmar', onTap: () => go('cuenta')),
    if (actionError != null)
      MarketPanel(
        child: stack([
          Text(friendlyError(actionError!)),
          if (actionError is OrderConfirmationUnknown)
            TextButton(
              onPressed: busy
                  ? null
                  : () {
                      go('pedidos');
                      unawaited(refreshFromScreen());
                    },
              child: const Text('Ver mis pedidos'),
            ),
        ]),
      ),
    if (actionError == null && market.signedIn && !market.online)
      retryNotice(
        market.connectionError ??
            'Actualiza los datos de tu pedido para poder confirmarlo.',
      ),
    if (market.signedIn && actionError is! OrderConfirmationUnknown)
      MarketButton(
        busy
            ? 'Registrando pedido…'
            : 'Confirmar pedido · ${money(market.total)}',
        onTap:
            busy ||
                !market.online ||
                !market.cartAvailable ||
                reviewedTotal != market.total
            ? null
            : submitOrder,
        icon: Icons.check,
      ),
  ]);

  Future<void> submitOrder() async {
    await action(() async {
      selectedOrder = await market.submitOrder();
    }, showNotice: false);
    if (mounted && actionError == null && selectedOrder != null) {
      go('confirmacion');
    }
  }

  Widget orderItems(MarketOrder order) => MarketPanel(
    child: stack([
      heading('Lo que pediste'),
      for (final item in order.items)
        Row(
          children: [
            art(item.product.art, width: 70, height: 65),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.quantity} × ${item.product.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  supporting(item.product.store),
                  if (order.deliveries.any(
                    (d) =>
                        d.rejected &&
                        (d.storeId == item.product.storeId ||
                            d.store == item.product.store),
                  ))
                    const Text(
                      'No se entregará · importe descontado',
                      style: TextStyle(color: actionRed, fontSize: 12),
                    ),
                  if (item.note.isNotEmpty) supporting(item.note),
                  Text(money(item.unitPrice * item.quantity)),
                ],
              ),
            ),
          ],
        ),
    ]),
  );

  Widget confirmation() {
    final order = selectedOrder!;
    return sections([
      hero(
        'Pedido registrado',
        '¡Gracias por',
        'tu pedido!',
        'Se guardó y está pendiente de aceptación.',
        art: 'gift',
      ),
      MarketPanel(
        child: stack([
          heading(order.shortId),
          Text('Total: ${money(order.total)}'),
          const MarketPill(
            'Pago pendiente · Sin cobro',
            icon: Icons.receipt_long_outlined,
          ),
          Text(order.address),
          supporting(
            '${order.deliveries.length} entregas independientes. Consulta el estado de cada comercio.',
          ),
        ]),
      ),
      MarketButton('Seguir mi pedido', onTap: () => go('seguimiento')),
      orderItems(order),
      MarketButton(
        'Volver al inicio',
        onTap: () => go('inicio'),
        secondary: true,
      ),
    ]);
  }

  Widget orders() => sections([
    hero(
      'Tus compras',
      'Todo aquí,',
      'a un toque.',
      'Tus pedidos y el estado de cada entrega.',
      art: 'parcel',
    ),
    if (!market.signedIn)
      MarketButton('Iniciar sesión', onTap: () => go('cuenta')),
    if (market.orders.isEmpty)
      MarketPanel(
        child: stack([
          heading('Aún no tienes pedidos'),
          supporting('Explora el catálogo y confirma tu primer pedido.'),
          MarketButton('Explorar productos', onTap: () => go('inicio')),
        ]),
      ),
    for (final order in market.orders)
      MarketPanel(
        child: InkWell(
          onTap: () {
            selectedOrder = order;
            go('seguimiento');
          },
          child: stack([
            heading(order.shortId),
            supporting(
              '${order.created.day}/${order.created.month}/${order.created.year} · ${order.deliveries.length} entregas',
            ),
            Row(
              children: [
                Expanded(
                  child: MarketPill(
                    order.label,
                    green: order.step == 3 && !order.cancelled,
                  ),
                ),
                price(order.total, size: 20),
                const Icon(Icons.chevron_right),
              ],
            ),
          ]),
        ),
      ),
  ]);
  Future<void> openNotice(Map<String, dynamic> notice) async {
    if (notice['kind'] == 'support') {
      supportOrderId = notice['order_id'] as String?;
      go('ayuda');
      return;
    }
    final id = notice['order_id'] as String?;
    if (id == null) return;
    await action(() async {
      selectedOrder = market.orders.where((o) => o.id == id).firstOrNull;
      if (selectedOrder == null) {
        final row = await market.client!
            .from('orders')
            .select('*,order_items(*),fulfillments(*),order_events(*)')
            .eq('id', id)
            .single();
        if (mounted) selectedOrder = MarketOrder.fromJson(row);
      }
    });
    if (mounted && actionError == null && selectedOrder != null)
      go('seguimiento');
  }

  Widget tracking() {
    final order = selectedOrder!;
    return sections([
      hero(
        'Tu pedido',
        order.cancelled ? 'Pedido' : 'Sigue cada',
        order.cancelled ? 'cancelado.' : 'entrega.',
        'El estado se actualiza desde el comercio.',
        art: 'parcel',
      ),
      MarketPanel(
        child: stack([
          heading(order.shortId),
          MarketPill(
            order.label,
            green:
                !order.cancelled &&
                !order.allRejected &&
                order.rejectedAmount == 0,
          ),
          summaryRow(
            'Productos y entregas originales',
            money(order.subtotal + order.shipping),
          ),
          if (order.rejectedAmount > 0)
            summaryRow(
              'Descuento por entregas rechazadas',
              '− ${money(order.rejectedAmount)}',
            ),
          summaryRow('Total vigente', money(order.total)),
          const Text('Pago pendiente. No se ha realizado ningún cobro.'),
          if (order.cancelReason != null) Text(order.cancelReason!),
        ]),
      ),
      for (final delivery in order.deliveries)
        MarketPanel(
          child: stack([
            heading(delivery.store),
            MarketPill(
              order.cancelled ? 'Cancelado' : delivery.label,
              green:
                  delivery.step == 3 && !order.cancelled && !delivery.rejected,
            ),
            LinearProgressIndicator(
              value: order.cancelled || delivery.rejected
                  ? 0
                  : (delivery.step + 1) / 4,
              color: actionRed,
              backgroundColor: const Color(0xFFFFE4EB),
            ),
            if (delivery.rejected)
              Text(
                delivery.reason ?? 'Entrega rechazada',
                style: const TextStyle(color: actionRed),
              ),
            summaryRow(
              'Entrega',
              money(delivery.rejected ? 0 : delivery.shipping),
            ),
          ]),
        ),
      if (order.events.isNotEmpty)
        MarketPanel(
          child: stack([
            heading('Actividad del pedido'),
            for (final event in order.events)
              Text(
                '${DateTime.parse(event['created_at']).toLocal().hour.toString().padLeft(2, '0')}:${DateTime.parse(event['created_at']).toLocal().minute.toString().padLeft(2, '0')} · ${event['message']}',
              ),
          ]),
        ),
      orderItems(order),
      summary(order: order),
      MarketPanel(
        child: stack([
          heading('Dirección de entrega'),
          Text('${order.receiver} · ${order.phone}'),
          Text(order.address),
          supporting(order.reference),
        ]),
      ),
      if (order.canCancel)
        MarketButton(
          'Cancelar pedido',
          secondary: true,
          onTap: busy
              ? null
              : () async {
                  final reason = await askText(
                    'Motivo de cancelación',
                    minimum: 5,
                  );
                  if (reason != null) {
                    await action(() => market.cancelOrder(order, reason));
                  }
                },
        ),
      MarketButton(
        'Volver a pedir',
        secondary: true,
        onTap: () {
          final skipped = market.repeatOrder(order);
          go('carrito');
          if (skipped.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'No se agregaron por disponibilidad: ${skipped.join(', ')}',
                ),
              ),
            );
          }
        },
      ),
      MarketButton(
        'Necesito ayuda',
        secondary: true,
        onTap: () {
          supportOrderId = order.id;
          go('ayuda');
        },
      ),
      MarketButton(
        'Ver todos mis pedidos',
        onTap: () => go('pedidos'),
        secondary: true,
      ),
    ]);
  }

  Widget membership() => sections([
    hero(
      'Tu membresía',
      'Beneficios',
      'para tu barrio.',
      'Puedes comprar sin suscribirte.',
      art: 'gift',
    ),
    MarketPanel(
      child: stack([
        MarketPill(
          market.isMember ? 'Membresía activa' : 'Próximamente',
          icon: Icons.workspace_premium_outlined,
        ),
        Text(
          market.isMember
              ? 'Tu precio de miembro se aplica a los productos habilitados.'
              : 'Las suscripciones todavía no están a la venta. Los precios de miembro se muestran como referencia y no se aplican sin una membresía activa.',
        ),
        supporting(
          'El precio, la vigencia y los beneficios de envío se definirán antes de habilitar las suscripciones. No hay cupones activos ni envíos gratuitos incluidos.',
        ),
        MarketButton('Explorar productos', onTap: () => go('categorias')),
      ]),
    ),
  ]);
  Widget savedAddresses() => sections([
    hero(
      'Tus direcciones',
      'Casa, trabajo,',
      'donde estés.',
      'Guarda tus datos para tu próxima compra.',
      art: 'parcel',
    ),
    if (!market.signedIn)
      MarketButton(
        'Inicia sesión para guardar direcciones',
        onTap: () => go('cuenta'),
      ),
    if (market.addresses.isEmpty)
      const MarketPanel(
        child: Text('Todavía no tienes direcciones guardadas.'),
      ),
    for (final saved in market.addresses)
      MarketPanel(
        child: stack([
          heading(saved['label']),
          Text(saved['address']),
          supporting('${saved['receiver']} · ${saved['phone']}'),
          Wrap(
            children: [
              TextButton(
                onPressed: () => useAddress(saved),
                child: const Text('Usar'),
              ),
              TextButton(
                onPressed: () => useAddress(saved, edit: true),
                child: const Text('Editar'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('¿Eliminar dirección?'),
                            content: Text(saved['address']),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancelar'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Eliminar'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await action(() => market.deleteAddress(saved['id']));
                        }
                      },
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ]),
      ),
    if (market.signedIn)
      MarketButton(
        'Agregar dirección',
        onTap: () {
          editingAddressId = null;
          receiver.text = market.profileName;
          phone.text = market.profilePhone;
          address.clear();
          reference.clear();
          go('direccion');
        },
      ),
  ]);
  Widget location() => sections([
    hero(
      'Tu ubicación',
      'Tu barrio,',
      'más cerca.',
      'Selecciona una zona habilitada.',
      art: 'parcel',
    ),
    MarketPanel(
      child: Column(
        children: [
          for (final z in market.zones.where((z) => z['active'] == true))
            ListTile(
              leading: const Icon(Icons.location_on_outlined, color: actionRed),
              title: Text(z['name']),
              subtitle: Text('${money(z['fee'])} por comercio'),
              trailing: market.zone == z['id']
                  ? const Icon(Icons.check, color: actionRed)
                  : null,
              onTap: () {
                market.zone = z['id'];
                market.changed();
                go('inicio');
              },
            ),
        ],
      ),
    ),
  ]);
  Widget content() {
    if (catalogUnavailable && const {'inicio', 'categorias'}.contains(route)) {
      return sections([retryNotice(market.catalogError!)]);
    }
    switch (route) {
      case 'inicio':
        return MarketHome(
          key: const ValueKey('home'),
          market: market,
          openProduct: openProduct,
          addProduct: add,
          openCategory: (value) {
            category = value;
            query = '';
            search.clear();
            go('categorias');
          },
          openCart: () => go('carrito'),
          openMembership: () => go('membresia'),
          openNotices: () => go('avisos'),
          openLocation: () => go('ubicacion'),
        );
      case 'categorias':
        return catalog();
      case 'comercio':
        return catalog(merchant: true);
      case 'producto':
        return productDetail();
      case 'carrito':
        return cart();
      case 'direccion':
        return addressForm();
      case 'pago':
        return paymentView();
      case 'confirmacion':
        return confirmation();
      case 'pedidos':
        return orders();
      case 'seguimiento':
        return tracking();
      case 'membresia':
        return membership();
      case 'avisos':
        return NotificationsView(market: market, onOpen: openNotice);
      case 'cuenta':
        return AccountView(
          key: ValueKey('${market.email}-${market.signedIn}'),
          market: market,
          navigate: (r) {
            if (r == 'ayuda') supportOrderId = null;
            go(r);
          },
        );
      case 'favoritos':
        return catalog(favorites: true);
      case 'direcciones':
        return savedAddresses();
      case 'ayuda':
        return SupportView(market: market, orderId: supportOrderId);
      case 'gestion':
        return AdminView(
          market: market,
          openOrder: (o) {
            selectedOrder = o;
            go('seguimiento');
          },
        );
      case 'ubicacion':
        return location();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: route == 'inicio',
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !busy) {
        go(
          backStack.isEmpty ? 'inicio' : backStack.removeLast(),
          remember: false,
        );
      }
    },
    child: Scaffold(
      backgroundColor: const Color(0xFFF5E9EE),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ColoredBox(
              color: marketBackground,
              child: Column(
                children: [
                  if (route != 'inicio')
                    Container(
                      color: marketRed,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Volver',
                            onPressed: busy
                                ? null
                                : () => go(
                                    backStack.isEmpty
                                        ? 'inicio'
                                        : backStack.removeLast(),
                                    remember: false,
                                  ),
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              titles[route]!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ver carrito',
                            onPressed: busy ? null : () => go('carrito'),
                            icon: Badge(
                              label: Text('${market.count}'),
                              child: const Icon(
                                Icons.shopping_cart_outlined,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final navHeight =
                            48.0 +
                            MediaQuery.textScalerOf(context).scale(11) * 1.25;
                        final showCart =
                            market.count > 0 &&
                            const [
                              'inicio',
                              'categorias',
                              'comercio',
                              'favoritos',
                            ].contains(route);
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            RefreshIndicator(
                              onRefresh: refreshFromScreen,
                              child: SingleChildScrollView(
                                controller: scroll,
                                padding: EdgeInsets.only(
                                  bottom: navHeight + 26 + (showCart ? 62 : 0),
                                ),
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: AnimatedSize(
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  alignment: Alignment.topCenter,
                                  child: content(),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 10,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (showCart)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: MarketButton(
                                        '${market.count} productos · ${money(market.subtotal)} · Ver carrito',
                                        onTap: () => go('carrito'),
                                        icon: Icons.shopping_cart_outlined,
                                      ),
                                    ),
                                  _GlassTabBar(
                                    route: route,
                                    height: navHeight,
                                    onSelect: busy
                                        ? null
                                        : (value) => go(value),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
