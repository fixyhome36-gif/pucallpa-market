import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'market_errors.dart';

class Product {
  const Product(
    this.id,
    this.name,
    this.description,
    this.price,
    this.regular,
    this.store,
    this.category,
    this.art, {
    this.storeId = 1,
    this.stock = 0,
    this.active = true,
    this.isOpen = true,
    this.etaMin = 30,
    this.etaMax = 60,
  });
  final int id, price, regular, storeId, stock, etaMin, etaMax;
  final String name, description, store, category, art;
  final bool active, isOpen;
  bool get available => active && isOpen && stock > 0;
  factory Product.fromJson(Map<String, dynamic> j) {
    final s = Map<String, dynamic>.from(j['stores']);
    return Product(
      j['id'],
      j['name'],
      j['description'],
      j['member_price'],
      j['price'],
      s['name'],
      s['category'],
      j['art'],
      storeId: j['store_id'],
      stock: j['stock'],
      active: j['active'],
      isOpen: s['is_open'],
      etaMin: s['eta_min'],
      etaMax: s['eta_max'],
    );
  }
}

// Initial catalog for artwork/first render. Checkout always requires the server.
final products = <Product>[
  const Product(
    0,
    'Menú del día',
    'Pollo, arroz y ensalada',
    1600,
    1800,
    'Sabor de Pucallpa',
    'Comida',
    'food',
    stock: 30,
  ),
  const Product(
    1,
    'Fruta de temporada',
    'Variadas · 1 kg',
    900,
    1100,
    'Mercado del barrio',
    'Mercado',
    'fruit',
    storeId: 2,
    stock: 40,
  ),
  const Product(
    2,
    'Combo desayuno',
    'Pan + leche + huevos',
    2200,
    2400,
    'Mercado del barrio',
    'Mercado',
    'breakfast',
    storeId: 2,
    stock: 20,
  ),
  const Product(
    3,
    'Kit de herramientas',
    'Set básico, 6 piezas',
    2800,
    3200,
    'Ferretería del barrio',
    'Ferretería',
    'tools',
    storeId: 3,
    stock: 10,
  ),
  const Product(
    4,
    'Básicos del hogar',
    'Arroz 5 kg + aceite + papel',
    3600,
    4000,
    'Mercado del barrio',
    'Mercado',
    'home',
    storeId: 2,
    stock: 20,
  ),
  const Product(
    5,
    'Bebidas',
    'Gaseosas y agua',
    1200,
    1400,
    'Mercado del barrio',
    'Mercado',
    'drinks',
    storeId: 2,
    stock: 50,
  ),
  const Product(
    6,
    'Verduras frescas',
    'Seleccionadas · 1 kg',
    800,
    1000,
    'Mercado del barrio',
    'Mercado',
    'veg',
    storeId: 2,
    stock: 40,
  ),
];
Product productById(int id) => products.firstWhere((p) => p.id == id);
String money(int cents) => 'S/ ${(cents / 100).toStringAsFixed(2)}';
String normalized(String value) {
  var text = value.toLowerCase();
  for (final e in const {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
  }.entries) {
    text = text.replaceAll(e.key, e.value);
  }
  return text.trim();
}

class OrderItem {
  const OrderItem(
    this.productId,
    this.quantity,
    this.note, {
    required this.product,
    required this.unitPrice,
    required this.regularPrice,
    this.substitution = 'consultar',
  });
  final int productId, quantity, unitPrice, regularPrice;
  final String note, substitution;
  final Product product;
  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
    j['product_id'],
    j['quantity'],
    j['note'],
    unitPrice: j['unit_price'],
    regularPrice: j['regular_price'],
    substitution: j['substitution'],
    product: Product(
      j['product_id'],
      j['name'],
      '',
      j['unit_price'],
      j['regular_price'],
      j['store_name'],
      '',
      j['art'],
      storeId: j['store_id'],
    ),
  );
}

class Delivery {
  Delivery(
    this.id,
    this.store,
    this.step,
    this.shipping, {
    this.rejected = false,
    this.reason,
    this.storeId = 0,
  });
  final String id, store;
  final int step, shipping, storeId;
  final bool rejected;
  final String? reason;
  String get label => rejected
      ? 'Rechazado'
      : const [
          'Pendiente de aceptación',
          'Preparando',
          'En camino',
          'Entregado',
        ][step];
  factory Delivery.fromJson(Map<String, dynamic> j) => Delivery(
    j['id'],
    j['store_name'],
    j['step'],
    j['shipping'],
    rejected: j['rejected'] == true,
    reason: j['rejection_reason'],
    storeId: j['store_id'] ?? 0,
  );
}

class MarketOrder {
  MarketOrder({
    required this.id,
    required this.created,
    required this.items,
    required this.receiver,
    required this.phone,
    required this.address,
    required this.reference,
    required this.zone,
    required this.shipping,
    required this.subtotal,
    required this.savings,
    this.rejectedAmount = 0,
    this.cancelled = false,
    this.cancelReason,
    this.deliveries = const [],
    this.events = const [],
  });
  final String id, receiver, phone, address, reference, zone;
  final String? cancelReason;
  final DateTime created;
  final List<OrderItem> items;
  final List<Delivery> deliveries;
  final List<Map<String, dynamic>> events;
  final int shipping, subtotal, savings, rejectedAmount;
  final bool cancelled;
  int get total => subtotal + shipping - rejectedAmount;
  Iterable<Delivery> get activeDeliveries =>
      deliveries.where((d) => !d.rejected);
  bool get allRejected => deliveries.isNotEmpty && activeDeliveries.isEmpty;
  int get step => activeDeliveries.isEmpty
      ? 0
      : activeDeliveries.map((d) => d.step).reduce(min);
  bool get canCancel =>
      !cancelled && !allRejected && activeDeliveries.every((d) => d.step == 0);
  String get label => cancelled
      ? 'Cancelado'
      : allRejected
      ? 'Rechazado'
      : rejectedAmount > 0
      ? 'Parcial · ${const ['Pendiente', 'Preparando', 'En camino', 'Entregado'][step]}'
      : const ['Recibido', 'Preparando', 'En camino', 'Entregado'][step];
  String get shortId => 'PM-${id.substring(0, 8).toUpperCase()}';
  factory MarketOrder.fromJson(Map<String, dynamic> j) => MarketOrder(
    id: j['id'],
    created: DateTime.parse(j['created_at']).toLocal(),
    items: (j['order_items'] as List)
        .map((v) => OrderItem.fromJson(Map<String, dynamic>.from(v)))
        .toList(),
    receiver: j['receiver'],
    phone: j['phone'],
    address: j['address'],
    reference: j['reference'],
    zone: j['zone'],
    shipping: j['shipping'],
    subtotal: j['subtotal'],
    savings: j['savings'],
    rejectedAmount: j['rejected_amount'] ?? 0,
    cancelled: j['cancelled'],
    cancelReason: j['cancel_reason'],
    deliveries: (j['fulfillments'] as List)
        .map((v) => Delivery.fromJson(Map<String, dynamic>.from(v)))
        .toList(),
    events:
        (j['order_events'] as List)
            .map((v) => Map<String, dynamic>.from(v))
            .toList()
          ..sort(
            (a, b) => (a['created_at'] as String).compareTo(
              b['created_at'] as String,
            ),
          ),
  );
}

class MarketState extends ChangeNotifier {
  MarketState({this.persist = true, this.client});
  final bool persist;
  final SupabaseClient? client;
  final quantities = List<int>.filled(7, 0, growable: true);
  final notes = List<String>.filled(7, '', growable: true);
  final substitutions = List<String>.filled(7, 'consultar', growable: true);
  final List<MarketOrder> orders = [], managedOrders = [];
  final List<Map<String, dynamic>> addresses = [],
      stores = [],
      supportRequests = [];
  final List<Map<String, dynamic>> notifications = [];
  int get unreadNotices =>
      notifications.where((n) => n['read_at'] == null).length;
  RealtimeChannel? _noticesChannel;
  Timer? _noticeDebounce;
  final favorites = <int>{};
  final recentSearches = <String>[];
  List<Map<String, dynamic>> zones = [
    {'id': 'centro', 'name': 'Centro de Pucallpa', 'fee': 400, 'active': true},
    {'id': 'yarina', 'name': 'Yarinacocha', 'fee': 600, 'active': true},
  ];
  String receiver = '',
      phone = '',
      address = '',
      reference = '',
      zone = 'centro',
      profileName = '',
      profilePhone = '';
  String? avatarPath, _avatarUrl;
  bool avatarRemoved = false;
  DateTime? _avatarExpiry;
  String get displayName => profileName.trim().isNotEmpty
      ? profileName.trim()
      : (client?.auth.currentUser?.userMetadata?['full_name'] ??
                client?.auth.currentUser?.userMetadata?['name'] ??
                '')
            .toString()
            .trim();
  String? get avatarUrl => avatarRemoved
      ? null
      : avatarPath != null
      ? _avatarUrl
      : client?.auth.currentUser?.userMetadata?['avatar_url'] as String?;
  String get firstName => displayName.split(RegExp(r'\s+')).first;
  String? connectionError,
      catalogError,
      _accountId,
      _requestId,
      _requestFingerprint;
  String? recoveredOrderId;
  bool online = false,
      loading = false,
      isAdmin = false,
      isMember = false,
      _disposed = false,
      recoveryRequested = false;
  DateTime? updatedAt;
  StreamSubscription<AuthState>? _auth;
  Future<void> _writeQueue = Future.value();
  bool get signedIn => client?.auth.currentUser != null;
  String get email => client?.auth.currentUser?.email ?? '';
  String get storageKey => 'pucallpa_market_v2_${_accountId ?? 'guest'}';
  int get count => quantities.fold(0, (s, q) => s + q);
  int priceFor(Product p) => isMember ? p.price : p.regular;
  int get subtotal =>
      products.fold(0, (s, p) => s + priceFor(p) * quantities[p.id]);
  int get savings => products.fold(
    0,
    (s, p) => s + (p.regular - priceFor(p)) * quantities[p.id],
  );
  Set<String> get cartStores =>
      products.where((p) => quantities[p.id] > 0).map((p) => p.store).toSet();
  int get zoneFee =>
      zones
              .where((z) => z['id'] == zone && z['active'] == true)
              .firstOrNull?['fee']
          as int? ??
      0;
  int get shipping => zoneFee * cartStores.length;
  int get total => subtotal + shipping;
  String get zoneName =>
      zones.where((z) => z['id'] == zone).firstOrNull?['name'] as String? ??
      'Selecciona tu zona';
  bool get validAddress =>
      receiver.trim().length >= 3 &&
      receiver.trim().length <= 100 &&
      RegExp(r'^9\d{8}$').hasMatch(phone.replaceAll(' ', '')) &&
      address.trim().length >= 8 &&
      address.trim().length <= 250 &&
      reference.length <= 250 &&
      zones.any((z) => z['id'] == zone && z['active'] == true);
  bool get cartAvailable =>
      count > 0 &&
      products
          .where((p) => quantities[p.id] > 0)
          .every((p) => p.available && quantities[p.id] <= p.stock);
  void _capacity(int id) {
    while (quantities.length <= id) {
      quantities.add(0);
      notes.add('');
      substitutions.add('consultar');
    }
  }

  Future<void> load({bool refreshCatalog = true}) async {
    _accountId = client?.auth.currentUser?.id;
    await _loadCart();
    if (client == null) return;
    _auth = client!.auth.onAuthStateChange.listen((event) async {
      if (event.event == AuthChangeEvent.passwordRecovery) {
        recoveryRequested = true;
        _notify();
      }
      final id = client!.auth.currentUser?.id;
      if (id == _accountId) return;
      if (id == null) recoveryRequested = false;
      _accountId = id;
      _clearPrivate();
      _subscribeNotices();
      _notify();
      await _loadCart();
      if (id != _accountId || _disposed) return;
      changed();
      await refresh();
    }, onError: logMarketError);
    _subscribeNotices();
    if (refreshCatalog) await refresh();
  }

  void completePasswordRecovery() {
    recoveryRequested = false;
    _notify();
  }

  void _clearPrivate() {
    notifications.clear();
    orders.clear();
    managedOrders.clear();
    addresses.clear();
    supportRequests.clear();
    favorites.clear();
    recentSearches.clear();
    online = false;
    connectionError = null;
    zone = 'centro';
    isAdmin = isMember = false;
    profileName = profilePhone = '';
    avatarPath = _avatarUrl = null;
    avatarRemoved = false;
    _avatarExpiry = null;
    receiver = phone = address = reference = '';
    quantities.fillRange(0, quantities.length, 0);
    notes.fillRange(0, notes.length, '');
    substitutions.fillRange(0, substitutions.length, 'consultar');
    _requestId = _requestFingerprint = null;
    recoveredOrderId = null;
  }

  Future<void> _loadCart() async {
    if (!persist || _accountId == null) return;
    try {
      final key = storageKey;
      final raw = await SharedPreferencesAsync().getString(key);
      if (key != storageKey || _disposed) return;
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final qty = List<int>.from(j['quantities']);
      for (var i = 0; i < qty.length; i++) {
        _capacity(i);
        quantities[i] = qty[i].clamp(0, 20);
        notes[i] = (j['notes'] as List)[i];
        substitutions[i] = (j['substitutions'] as List)[i];
      }
      receiver = j['receiver'] ?? '';
      phone = j['phone'] ?? '';
      address = j['address'] ?? '';
      reference = j['reference'] ?? '';
      zone = j['zone'] ?? 'centro';
      recentSearches
        ..clear()
        ..addAll(List<String>.from(j['searches'] ?? []).take(8));
      _requestId = j['request_id'];
      _requestFingerprint = j['request_fingerprint'];
    } catch (error, stackTrace) {
      logMarketError(error, stackTrace);
    }
  }

  Future<void> refresh() async {
    if (client == null || loading || _disposed) return;
    loading = true;
    _notify();
    final account = _accountId;
    var catalogFetched = false;
    try {
      final catalog = await client!
          .from('products')
          .select('*,stores(*)')
          .order('id')
          .timeout(const Duration(seconds: 15));
      final loaded = catalog.map(Product.fromJson).toList();
      if (account != _accountId || _disposed) return;
      for (final p in loaded) {
        _capacity(p.id);
      }
      products
        ..clear()
        ..addAll(loaded);
      catalogFetched = true;
      catalogError = null;
      zones = List<Map<String, dynamic>>.from(
        await client!.from('delivery_zones').select().order('id'),
      );
      stores
        ..clear()
        ..addAll(await client!.from('stores').select().order('id'));
      if (signedIn) {
        final profile = await client!
            .from('profiles')
            .select()
            .eq('id', account!)
            .maybeSingle();
        final aa = await client!
            .from('addresses')
            .select()
            .eq('user_id', account)
            .order('label');
        final ff = await client!
            .from('favorites')
            .select('product_id')
            .eq('user_id', account);
        final mm = await client!
            .from('memberships')
            .select()
            .eq('user_id', account)
            .maybeSingle();
        final admin = await client!.rpc('market_is_admin') as bool;
        final oo = await client!
            .from('orders')
            .select('*,order_items(*),fulfillments(*),order_events(*)')
            .eq('user_id', account)
            .order('created_at', ascending: false)
            .limit(100);
        final all = admin
            ? await client!
                  .from('orders')
                  .select('*,order_items(*),fulfillments(*),order_events(*)')
                  .order('created_at', ascending: false)
                  .limit(100)
            : <Map<String, dynamic>>[];
        final tickets = await client!
            .from('support_requests')
            .select()
            .order('created_at', ascending: false)
            .limit(100);
        final notices = await client!
            .from('user_notifications')
            .select()
            .order('created_at', ascending: false)
            .limit(100);
        if (account != _accountId || _disposed) return;
        notifications
          ..clear()
          ..addAll(List<Map<String, dynamic>>.from(notices));
        profileName = profile?['name'] ?? '';
        avatarRemoved = profile?['avatar_removed'] == true;
        final path = profile?['avatar_path'] as String?;
        if (path != avatarPath ||
            _avatarExpiry == null ||
            DateTime.now().isAfter(_avatarExpiry!)) {
          String? url;
          if (path != null && !avatarRemoved) {
            try {
              url = await client!.storage
                  .from('profile-photos')
                  .createSignedUrl(path, 3600);
            } catch (_) {
              /* Keep the profile usable when a photo cannot be loaded. */
            }
          }
          if (account != _accountId || _disposed) return;
          avatarPath = path;
          _avatarUrl = url;
          _avatarExpiry = DateTime.now().add(const Duration(minutes: 50));
        }
        profilePhone = profile?['phone'] ?? '';
        isMember =
            mm != null &&
            DateTime.parse(mm['expires_at']).isAfter(DateTime.now());
        isAdmin = admin;
        addresses
          ..clear()
          ..addAll(aa);
        favorites
          ..clear()
          ..addAll(ff.map((f) => f['product_id'] as int));
        orders
          ..clear()
          ..addAll(oo.map(MarketOrder.fromJson));
        if (_requestId != null) {
          final recovered = oo
              .where((o) => o['request_id'] == _requestId)
              .firstOrNull;
          if (recovered != null) {
            recoveredOrderId = recovered['id'];
            // Only clear the cart that was actually submitted. New edits are preserved.
            if (_requestFingerprint == _fingerprint()) {
              quantities.fillRange(0, quantities.length, 0);
              notes.fillRange(0, notes.length, '');
            }
            _requestId = _requestFingerprint = null;
            changed();
          }
        }
        managedOrders
          ..clear()
          ..addAll(all.map(MarketOrder.fromJson));
        supportRequests
          ..clear()
          ..addAll(tickets);
      }
      online = true;
      connectionError = null;
      updatedAt = DateTime.now();
    } catch (e, stackTrace) {
      logMarketError(e, stackTrace);
      if (account == _accountId) {
        online = false;
        connectionError = friendlyError(e);
        if (!catalogFetched) {
          catalogError = friendlyError(
            e,
            fallback: 'No pudimos cargar los productos. Inténtalo de nuevo.',
          );
        }
      }
    } finally {
      loading = false;
      _notify();
      if (account != _accountId && !_disposed) unawaited(refresh());
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void changed() {
    _notify();
    if (!persist) return;
    final key = storageKey;
    final snapshot = jsonEncode({
      'quantities': quantities,
      'notes': notes,
      'substitutions': substitutions,
      'receiver': receiver,
      'phone': phone,
      'address': address,
      'reference': reference,
      'zone': zone,
      'searches': recentSearches,
      'request_id': _requestId,
      'request_fingerprint': _requestFingerprint,
    });
    _writeQueue = _writeQueue.then((_) async {
      try {
        await SharedPreferencesAsync().setString(key, snapshot);
      } catch (error, stackTrace) {
        logMarketError(error, stackTrace);
      }
    });
  }

  Future<void> flush() => _writeQueue;
  bool add(Product p, int amount, [String note = '']) {
    _capacity(p.id);
    if (amount < 1 ||
        !p.available ||
        quantities[p.id] + amount > min(20, p.stock)) {
      return false;
    }
    quantities[p.id] += amount;
    if (note.trim().isNotEmpty) notes[p.id] = note.trim();
    changed();
    return true;
  }

  void setQuantity(int id, int quantity) {
    final p = productById(id);
    quantities[id] = quantity.clamp(0, min(20, p.stock));
    if (quantities[id] == 0) notes[id] = '';
    changed();
  }

  void rememberSearch(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    recentSearches.remove(q);
    recentSearches.insert(0, q);
    if (recentSearches.length > 8) recentSearches.removeLast();
    changed();
  }

  Future<void> toggleFavorite(int id) async {
    if (!signedIn) {
      throw const MarketUserException('Inicia sesión para guardar favoritos.');
    }
    if (favorites.contains(id)) {
      await client!
          .from('favorites')
          .delete()
          .eq('user_id', _accountId!)
          .eq('product_id', id);
      favorites.remove(id);
    } else {
      await client!.from('favorites').upsert({
        'user_id': _accountId,
        'product_id': id,
      });
      favorites.add(id);
    }
    _notify();
  }

  Future<void> saveProfile(String name, String phone) async {
    if (!signedIn) throw const MarketUserException('Inicia sesión.');
    if (name.trim().length < 2 ||
        name.trim().length > 100 ||
        (phone.trim().isNotEmpty &&
            !RegExp(r'^9\d{8}$').hasMatch(phone.trim()))) {
      throw const MarketUserException('Revisa tu nombre y celular.');
    }
    final account = client!.auth.currentUser!.id;
    await client!.from('profiles').upsert({
      'id': account,
      'name': name.trim(),
      'phone': phone.trim(),
    });
    if (client!.auth.currentUser?.id != account || _disposed) return;
    profileName = name.trim();
    profilePhone = phone.trim();
    _notify();
  }

  Future<void> setProfilePhoto(Uint8List? bytes) async {
    final account = client?.auth.currentUser?.id;
    if (account == null) throw const MarketUserException('Inicia sesión.');
    final bucket = client!.storage.from('profile-photos');
    final previous = avatarPath;
    String? path;
    if (bytes != null) {
      if (bytes.length > 2097152) {
        throw const MarketUserException('Elige una foto de hasta 2 MB.');
      }
      final type = bytes.length > 12 && bytes[0] == 0xff && bytes[1] == 0xd8
          ? 'jpeg'
          : bytes.length > 12 &&
                bytes[0] == 0x89 &&
                bytes[1] == 0x50 &&
                bytes[2] == 0x4e &&
                bytes[3] == 0x47
          ? 'png'
          : bytes.length > 12 &&
                String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
                String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP'
          ? 'webp'
          : null;
      if (type == null) {
        throw const MarketUserException('Usa una imagen JPG, PNG o WebP.');
      }
      path = '$account/${DateTime.now().microsecondsSinceEpoch}.$type';
      await bucket.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: 'image/$type'),
      );
    }
    try {
      if (client!.auth.currentUser?.id != account) {
        throw const MarketUserException(
          'Tu sesión cambió. Vuelve a intentarlo.',
        );
      }
      await client!.from('profiles').upsert({
        'id': account,
        'avatar_path': path,
        'avatar_removed': bytes == null,
      });
    } catch (_) {
      if (path != null) {
        try {
          await bucket.remove([path]);
        } catch (_) {}
      }
      rethrow;
    }
    if (previous != null && previous != path) {
      try {
        await bucket.remove([previous]);
      } catch (_) {}
    }
    if (client!.auth.currentUser?.id != account || _disposed) return;
    avatarPath = path;
    avatarRemoved = bytes == null;
    _avatarUrl = null;
    _avatarExpiry = null;
    _notify();
    if (path != null) {
      try {
        final url = await bucket.createSignedUrl(path, 3600);
        if (client!.auth.currentUser?.id != account || _disposed) return;
        _avatarUrl = url;
        _avatarExpiry = DateTime.now().add(const Duration(minutes: 50));
      } finally {
        _notify();
      }
    }
  }

  Future<void> saveAddress(String label, {String? id}) async {
    if (!signedIn || !validAddress) {
      throw const MarketUserException('Revisa tus datos de entrega.');
    }
    final data = {
      'user_id': _accountId,
      'label': label.trim(),
      'receiver': receiver.trim(),
      'phone': phone.replaceAll(' ', ''),
      'address': address.trim(),
      'reference': reference.trim(),
      'zone': zone,
    };
    if (id == null) {
      await client!.from('addresses').insert(data);
    } else {
      await client!
          .from('addresses')
          .update(data)
          .eq('id', id)
          .eq('user_id', _accountId!);
    }
    await refresh();
  }

  Future<void> deleteAddress(String id) async {
    await client!
        .from('addresses')
        .delete()
        .eq('id', id)
        .eq('user_id', _accountId!);
    await refresh();
  }

  void selectAddress(Map<String, dynamic> a) {
    receiver = a['receiver'];
    phone = a['phone'];
    address = a['address'];
    reference = a['reference'];
    zone = a['zone'];
    changed();
  }

  String _uuid() {
    final r = Random.secure(), b = List<int>.generate(16, (_) => 0);
    for (var i = 0; i < 16; i++) {
      b[i] = r.nextInt(256);
    }
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final s = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
  }

  List<Map<String, dynamic>> _cartPayload() => products
      .where((p) => quantities[p.id] > 0)
      .map(
        (p) => <String, dynamic>{
          'id': p.id,
          'qty': quantities[p.id],
          'note': notes[p.id],
          'substitution': substitutions[p.id],
        },
      )
      .toList();
  Map<String, String> _deliveryPayload() => {
    'receiver': receiver.trim(),
    'phone': phone.replaceAll(' ', ''),
    'address': address.trim(),
    'reference': reference.trim(),
    'zone': zone,
  };
  String _fingerprint() =>
      jsonEncode([_cartPayload(), _deliveryPayload(), total]);

  Future<MarketOrder> submitOrder() async {
    if (!signedIn) {
      throw const MarketUserException('Inicia sesión para confirmar.');
    }
    if (!online || !validAddress || !cartAvailable) {
      throw const MarketUserException(
        'Actualiza el catálogo y revisa el carrito y la dirección.',
      );
    }
    final cart = products
        .where((p) => quantities[p.id] > 0)
        .map(
          (p) => {
            'id': p.id,
            'qty': quantities[p.id],
            'note': notes[p.id],
            'substitution': substitutions[p.id],
          },
        )
        .toList();
    final delivery = {
      'receiver': receiver.trim(),
      'phone': phone.replaceAll(' ', ''),
      'address': address.trim(),
      'reference': reference.trim(),
      'zone': zone,
    };
    final fingerprint = jsonEncode([cart, delivery, total]);
    if (_requestFingerprint != fingerprint) {
      _requestId = _uuid();
      _requestFingerprint = fingerprint;
      changed();
      await flush();
    }
    var orderRegistered = false;
    final MarketOrder order;
    try {
      final oid = await client!
          .rpc(
            'market_submit_order',
            params: {
              'request_id': _requestId,
              'delivery': delivery,
              'cart': cart,
              'expected_total': total,
            },
          )
          .timeout(const Duration(seconds: 25));
      orderRegistered = true;
      final json = await client!
          .from('orders')
          .select('*,order_items(*),fulfillments(*),order_events(*)')
          .eq('id', oid)
          .single();
      order = MarketOrder.fromJson(json);
    } catch (error, stackTrace) {
      if (!orderRegistered &&
          error is PostgrestException &&
          const {'P0001', 'PGRST301', 'PGRST303'}.contains(error.code)) {
        rethrow;
      }
      Error.throwWithStackTrace(OrderConfirmationUnknown(error), stackTrace);
    }
    quantities.fillRange(0, quantities.length, 0);
    notes.fillRange(0, notes.length, '');
    _requestId = _requestFingerprint = null;
    orders.removeWhere((o) => o.id == order.id);
    orders.insert(0, order);
    changed();
    await refresh();
    return order;
  }

  Future<void> cancelOrder(MarketOrder o, String reason) async {
    await client!.rpc(
      'market_cancel_order',
      params: {'order_id': o.id, 'reason': reason},
    );
    await refresh();
  }

  List<String> repeatOrder(MarketOrder o) {
    final skipped = <String>[];
    for (final i in o.items) {
      final p = products.where((p) => p.id == i.productId).firstOrNull;
      if (p == null || !add(p, i.quantity, i.note)) {
        skipped.add(i.product.name);
      } else {
        substitutions[p.id] = i.substitution;
      }
    }
    changed();
    return skipped;
  }

  void _subscribeNotices() {
    final previous = _noticesChannel;
    _noticesChannel = null;
    _noticeDebounce?.cancel();
    if (previous != null && client != null) {
      unawaited(client!.removeChannel(previous));
    }
    final account = _accountId;
    if (account == null || client == null || !persist) return;
    _noticesChannel = client!
        .channel(
          'market-notices-$account-${DateTime.now().microsecondsSinceEpoch}',
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'user_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: account,
          ),
          callback: (_) {
            if (account != _accountId || _disposed) return;
            _noticeDebounce?.cancel();
            _noticeDebounce = Timer(const Duration(milliseconds: 300), () {
              if (account == _accountId && !_disposed) refresh();
            });
          },
        )
        .subscribe();
  }

  Future<void> markNoticesRead([String? id]) async {
    final account = client?.auth.currentUser?.id;
    if (account == null) return;
    var query = client!
        .from('user_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', account)
        .isFilter('read_at', null);
    if (id != null) query = query.eq('id', id);
    await query;
    if (client!.auth.currentUser?.id != account || _disposed) return;
    for (final n in notifications) {
      if (id == null || n['id'] == id) {
        n['read_at'] = DateTime.now().toIso8601String();
      }
    }
    _notify();
  }

  Future<void> rejectDelivery(Delivery d, String reason) async {
    await client!.rpc(
      'market_reject_delivery',
      params: {'delivery_id': d.id, 'reason': reason.trim()},
    );
    await refresh();
  }

  Future<void> advanceDelivery(Delivery d) async {
    await client!.rpc(
      'market_advance_delivery',
      params: {'delivery_id': d.id, 'next_step': d.step + 1},
    );
    await refresh();
  }

  Future<void> sendSupport(String message, {String? orderId}) async {
    if (!signedIn) {
      throw const MarketUserException(
        'Inicia sesión para contactar a soporte.',
      );
    }
    await client!.from('support_requests').insert({
      'user_id': _accountId,
      'order_id': orderId,
      'message': message.trim(),
    });
    await refresh();
  }

  Future<void> resolveSupport(String id, String response) async {
    await client!
        .from('support_requests')
        .update({'status': 'resolved', 'response': response.trim()})
        .eq('id', id);
    await refresh();
  }

  Future<void> updateProduct(Product p, Map<String, dynamic> values) async {
    if (!isAdmin) throw const MarketUserException('Acceso reservado.');
    await client!.from('products').update(values).eq('id', p.id);
    await refresh();
  }

  Future<void> createProduct(Map<String, dynamic> values) async {
    if (!isAdmin) throw const MarketUserException('Acceso reservado.');
    await client!.from('products').insert(values);
    await refresh();
  }

  Future<void> updateStore(int id, bool open) async {
    if (!isAdmin) throw const MarketUserException('Acceso reservado.');
    await client!.from('stores').update({'is_open': open}).eq('id', id);
    await refresh();
  }

  Future<void> saveStore(Map<String, dynamic> values, {int? id}) async {
    if (!isAdmin) throw const MarketUserException('Acceso reservado.');
    if (id == null) {
      await client!.from('stores').insert(values);
    } else {
      await client!.from('stores').update(values).eq('id', id);
    }
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _auth?.cancel();
    _noticeDebounce?.cancel();
    if (_noticesChannel != null && client != null) {
      unawaited(client!.removeChannel(_noticesChannel!));
    }
    super.dispose();
  }
}
