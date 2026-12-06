import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'market_state.dart';
import 'market_errors.dart';
import 'market_auth.dart';
import 'market_design.dart';
import 'market_operations.dart';

class StoreEditor extends StatefulWidget {
  const StoreEditor({super.key, this.store});
  final Map<String, dynamic>? store;
  @override
  State<StoreEditor> createState() => _StoreEditorState();
}

class _StoreEditorState extends State<StoreEditor> {
  final name = TextEditingController(),
      etaMin = TextEditingController(),
      etaMax = TextEditingController();
  final form = GlobalKey<FormState>();
  late String category;
  @override
  void initState() {
    super.initState();
    final s = widget.store;
    name.text = s?['name'] ?? '';
    etaMin.text = '${s?['eta_min'] ?? 30}';
    etaMax.text = '${s?['eta_max'] ?? 60}';
    category = s?['category'] ?? 'Mercado';
  }

  @override
  void dispose() {
    name.dispose();
    etaMin.dispose();
    etaMax.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.store == null ? 'Agregar comercio' : 'Editar comercio'),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Nombre del comercio',
                ),
                validator: (v) =>
                    (v ?? '').trim().length < 3 ? 'Mínimo 3 caracteres.' : null,
              ),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: const ['Comida', 'Mercado', 'Ferretería']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => category = v!,
              ),
              for (final entry in [
                (etaMin, 'Tiempo mínimo (min)'),
                (etaMax, 'Tiempo máximo (min)'),
              ])
                TextFormField(
                  controller: entry.$1,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: entry.$2),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n == null || n < 1 || n > 1440
                        ? 'Usa entre 1 y 1440 minutos.'
                        : null;
                  },
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          final low = int.parse(etaMin.text), high = int.parse(etaMax.text);
          if (high < low) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'El tiempo máximo debe ser mayor o igual al mínimo.',
                ),
              ),
            );
            return;
          }
          Navigator.pop(context, {
            'name': name.text.trim(),
            'category': category,
            'eta_min': low,
            'eta_max': high,
          });
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}

class SupportReplyDialog extends StatefulWidget {
  const SupportReplyDialog({super.key});
  @override
  State<SupportReplyDialog> createState() => _SupportReplyDialogState();
}

class _SupportReplyDialogState extends State<SupportReplyDialog> {
  final text = TextEditingController();
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Responder solicitud'),
    content: Form(
      key: form,
      child: TextFormField(
        controller: text,
        maxLines: 4,
        maxLength: 2000,
        decoration: const InputDecoration(
          labelText: 'Respuesta para el cliente',
        ),
        validator: (v) =>
            (v ?? '').trim().length < 3 ? 'Escribe una respuesta.' : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, text.text.trim());
          }
        },
        child: const Text('Responder y resolver'),
      ),
    ],
  );
}

typedef AsyncAction = Future<void> Function();

class AccountView extends StatefulWidget {
  const AccountView({super.key, required this.market, required this.navigate});
  final MarketState market;
  final ValueChanged<String> navigate;
  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final name = TextEditingController(), phone = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false;
  String? message;
  bool profileEdited = false;
  @override
  void initState() {
    super.initState();
    name.text = widget.market.displayName;
    phone.text = widget.market.profilePhone;
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AccountView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!profileEdited) {
      name.text = widget.market.displayName;
      phone.text = widget.market.profilePhone;
    }
  }

  Future<void> action(AsyncAction fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
      if (mounted) setState(() => message = 'Cambios guardados.');
    } catch (e, stackTrace) {
      if (mounted) {
        setState(() => message = friendlyError(e, stackTrace: stackTrace));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.market;
    if (!m.signedIn || m.recoveryRequested) return AuthView(market: m);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MarketPanel(
            child: Column(
              children: [
                MarketAvatar(name: m.displayName, url: m.avatarUrl, size: 88),
                const SizedBox(height: 12),
                Text(
                  m.displayName.isEmpty ? 'Tu perfil' : m.displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  m.email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: marketMuted),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: const Text('Cambiar foto'),
                      onPressed: busy
                          ? null
                          : () => action(() async {
                              final photo = await ImagePicker().pickImage(
                                source: ImageSource.gallery,
                                maxWidth: 720,
                                maxHeight: 720,
                                imageQuality: 85,
                              );
                              if (photo != null && mounted) {
                                final bytes = await photo.readAsBytes();
                                if (mounted) await m.setProfilePhoto(bytes);
                              }
                            }),
                    ),
                    if (m.avatarUrl != null || m.avatarPath != null)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => action(() => m.setProfilePhoto(null)),
                        child: const Text('Quitar foto'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          const SizedBox(height: 12),
          MarketPanel(
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading('Tu perfil'),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: name,
                    onChanged: (_) => profileEdited = true,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo',
                    ),
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Escribe tu nombre.'
                        : null,
                  ),
                  TextFormField(
                    controller: phone,
                    onChanged: (_) => profileEdited = true,
                    keyboardType: TextInputType.phone,
                    maxLength: 9,
                    decoration: const InputDecoration(labelText: 'Celular'),
                    validator: (v) =>
                        (v ?? '').isEmpty ||
                            RegExp(r'^9\d{8}$').hasMatch(v ?? '')
                        ? null
                        : 'Usa un celular de 9 dígitos.',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('profile-email'),
                    initialValue: m.email,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Correo de la cuenta',
                      helperText: 'Correo utilizado para iniciar sesión.',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.location_on_outlined,
                      color: actionRed,
                    ),
                    title: const Text('Direcciones de entrega'),
                    subtitle: Text(
                      '${m.addresses.length} direcciones guardadas',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => widget.navigate('direcciones'),
                  ),
                  if (message != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(message!),
                    ),
                  MarketButton(
                    busy ? 'Guardando…' : 'Guardar perfil',
                    onTap: busy
                        ? null
                        : () {
                            if (form.currentState!.validate()) {
                              action(
                                () => m.saveProfile(name.text, phone.text),
                              );
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          MarketPanel(
            child: Column(
              children: [
                for (final item in [
                  ('favoritos', 'Mis favoritos', Icons.favorite_outline),
                  (
                    'direcciones',
                    'Mis direcciones',
                    Icons.location_on_outlined,
                  ),
                  ('pedidos', 'Mis pedidos', Icons.receipt_long_outlined),
                  ('avisos', 'Avisos', Icons.notifications_outlined),
                  ('membresia', 'Membresía', Icons.workspace_premium_outlined),
                  ('ayuda', 'Ayuda y soporte', Icons.support_agent_outlined),
                  if (m.isAdmin)
                    (
                      'gestion',
                      'Administrar Pucallpa Market',
                      Icons.dashboard_outlined,
                    ),
                ])
                  ListTile(
                    leading: Icon(item.$3, color: actionRed),
                    title: Text(item.$2),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => widget.navigate(item.$1),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MarketButton(
            'Cambiar contraseña',
            secondary: true,
            onTap: busy
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          MarketAuthPage(market: m, changePassword: true),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          MarketButton(
            'Cerrar sesión',
            secondary: true,
            onTap: busy
                ? null
                : () => action(() async {
                    await m.client!.auth.signOut();
                  }),
          ),
          const SizedBox(height: 16),
          supporting(
            'Pagos y recargas se habilitarán más adelante. No necesitas una membresía para comprar.',
          ),
        ],
      ),
    );
  }
}

class SupportView extends StatefulWidget {
  const SupportView({super.key, required this.market, this.orderId});
  final MarketState market;
  final String? orderId;
  @override
  State<SupportView> createState() => _SupportViewState();
}

class _SupportViewState extends State<SupportView> {
  final text = TextEditingController();
  bool busy = false;
  String? message;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CampaignHero(
          eyebrow: 'Te ayudamos',
          title: 'Estamos',
          highlight: 'para ti.',
          description: 'Consulta tus dudas y solicita ayuda con un pedido.',
          art: 'parcel',
        ),
        const MarketPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExpansionTile(
                title: Text('¿Cómo se entregan mis compras?'),
                children: [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Cada comercio genera una entrega con su tarifa. La comida se prepara y entrega sin esperar a otros comercios. Revisa el desglose antes de confirmar.',
                    ),
                  ),
                ],
              ),
              ExpansionTile(
                title: Text('¿Puedo cancelar?'),
                children: [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Puedes cancelar mientras ningún comercio haya comenzado a preparar el pedido. Después, solicita ayuda desde el detalle del pedido.',
                    ),
                  ),
                ],
              ),
              ExpansionTile(
                title: Text('¿Cómo se paga?'),
                children: [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Los pagos todavía no están habilitados. Los pedidos se registran con pago pendiente, sin realizar cobros.',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!widget.market.signedIn)
          const MarketPanel(
            child: Text(
              'Inicia sesión desde Cuenta para enviar una solicitud.',
            ),
          )
        else
          MarketPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(
                  widget.orderId == null
                      ? 'Escríbenos'
                      : 'Ayuda con este pedido',
                ),
                TextField(
                  controller: text,
                  maxLines: 4,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: '¿Qué necesitas resolver?',
                  ),
                ),
                if (message != null) Text(message!),
                MarketButton(
                  busy ? 'Enviando…' : 'Enviar solicitud',
                  onTap: busy
                      ? null
                      : () async {
                          if (text.text.trim().length < 10) {
                            setState(
                              () => message = 'Escribe al menos 10 caracteres.',
                            );
                            return;
                          }
                          setState(() => busy = true);
                          try {
                            await widget.market.sendSupport(
                              text.text,
                              orderId: widget.orderId,
                            );
                            text.clear();
                            message =
                                'Solicitud registrada. Puedes ver su estado aquí.';
                          } catch (e, stackTrace) {
                            message = friendlyError(e, stackTrace: stackTrace);
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                ),
              ],
            ),
          ),
        for (final ticket in widget.market.supportRequests.where(
          (t) =>
              !widget.market.isAdmin ||
              t['user_id'] == widget.market.client?.auth.currentUser?.id,
        ))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: MarketPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarketPill(
                    ticket['status'] == 'open'
                        ? 'Solicitud abierta'
                        : 'Resuelta',
                    green: ticket['status'] == 'resolved',
                  ),
                  const SizedBox(height: 8),
                  Text(ticket['message']),
                  if ((ticket['response'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Respuesta de soporte',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(ticket['response']),
                  ],
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class AdminView extends StatefulWidget {
  const AdminView({super.key, required this.market, required this.openOrder});
  final MarketState market;
  final ValueChanged<MarketOrder> openOrder;
  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  Future<void> editStore([Map<String, dynamic>? store]) async {
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => StoreEditor(store: store),
    );
    if (values != null) {
      await action(() => widget.market.saveStore(values, id: store?['id']));
    }
  }

  Future<void> reply(Map<String, dynamic> ticket) async {
    final values = await showDialog<String>(
      context: context,
      builder: (_) => const SupportReplyDialog(),
    );
    if (values != null) {
      await action(() => widget.market.resolveSupport(ticket['id'], values));
    }
  }

  String tab = 'Pedidos';
  bool busy = false;
  String? message;
  Future<void> action(AsyncAction fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
      message = 'Cambios guardados.';
    } catch (e, stackTrace) {
      message = friendlyError(e, stackTrace: stackTrace);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editProduct([Product? p]) async {
    final name = TextEditingController(text: p?.name ?? ''),
        description = TextEditingController(text: p?.description ?? ''),
        regular = TextEditingController(
          text: p == null ? '' : (p.regular / 100).toStringAsFixed(2),
        ),
        member = TextEditingController(
          text: p == null ? '' : (p.price / 100).toStringAsFixed(2),
        ),
        stock = TextEditingController(text: '${p?.stock ?? 0}');
    final form = GlobalKey<FormState>();
    var active = p?.active ?? true;
    var storeId = p?.storeId ?? widget.market.stores.first['id'] as int;
    var art = p?.art ?? 'home';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(p == null ? 'Nuevo producto' : 'Editar producto'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      maxLength: 100,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                      validator: (v) => (v ?? '').trim().length < 3
                          ? 'Mínimo 3 caracteres.'
                          : null,
                    ),
                    TextFormField(
                      controller: description,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Descripción',
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Describe el producto.'
                          : null,
                    ),
                    DropdownButtonFormField<int>(
                      initialValue: storeId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Comercio'),
                      items: widget.market.stores
                          .map(
                            (s) => DropdownMenuItem(
                              value: s['id'] as int,
                              child: Text(s['name']),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => update(() => storeId = v!),
                    ),
                    for (final field in [
                      (regular, 'Precio regular (S/)'),
                      (member, 'Precio de miembro (S/)'),
                    ])
                      TextFormField(
                        controller: field.$1,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(labelText: field.$2),
                        validator: (v) {
                          final n = double.tryParse(
                            (v ?? '').replaceAll(',', '.'),
                          );
                          if (n == null ||
                              !n.isFinite ||
                              n <= 0 ||
                              n > 100000) {
                            return 'Precio no válido.';
                          }
                          return null;
                        },
                      ),
                    TextFormField(
                      controller: stock,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Unidades disponibles',
                      ),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 0 || n > 100000
                            ? 'Stock no válido.'
                            : null;
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: art,
                      decoration: const InputDecoration(
                        labelText: 'Imagen del catálogo',
                      ),
                      items:
                          const [
                                'food',
                                'fruit',
                                'breakfast',
                                'tools',
                                'home',
                                'drinks',
                                'veg',
                              ]
                              .map(
                                (v) =>
                                    DropdownMenuItem(value: v, child: Text(v)),
                              )
                              .toList(),
                      onChanged: (v) => update(() => art = v!),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Visible en el catálogo'),
                      value: active,
                      onChanged: (v) => update(() => active = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                final r =
                        (double.parse(regular.text.replaceAll(',', '.')) * 100)
                            .round(),
                    m = (double.parse(member.text.replaceAll(',', '.')) * 100)
                        .round();
                if (m > r) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'El precio de miembro no puede superar el regular.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.pop(context, {
                  'name': name.text.trim(),
                  'description': description.text.trim(),
                  'price': r,
                  'member_price': m,
                  'stock': int.parse(stock.text),
                  'store_id': storeId,
                  'art': art,
                  'active': active,
                });
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    // Controllers remain alive until the dialog's closing animation completes.
    if (result != null) {
      await action(
        () => p == null
            ? widget.market.createProduct(result)
            : widget.market.updateProduct(p, result),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.market;
    if (!m.isAdmin) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Acceso reservado a administración.'),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CampaignHero(
            eyebrow: 'Administración',
            title: 'Tu mercado,',
            highlight: 'en movimiento.',
            description: 'Gestiona pedidos, productos, comercios y soporte.',
            art: 'shop',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: ['Pedidos', 'Catálogo', 'Comercios', 'Soporte']
                .map(
                  (v) => ChoiceChip(
                    label: Text(v),
                    selected: tab == v,
                    onSelected: busy ? null : (_) => setState(() => tab = v),
                  ),
                )
                .toList(),
          ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(message!),
            ),
          if (busy) const LinearProgressIndicator(),
          if (tab == 'Pedidos') ...[
            if (m.managedOrders.isEmpty)
              const MarketPanel(child: Text('Aún no hay pedidos.')),
            for (final o in m.managedOrders)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: MarketPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(o.shortId),
                        subtitle: Text('${o.receiver} · ${o.label}'),
                        trailing: Text(money(o.total)),
                        onTap: () => widget.openOrder(o),
                      ),
                      for (final d in o.deliveries)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('${d.store} · ${d.label}'),
                            for (final item in o.items.where(
                              (i) =>
                                  i.product.storeId == d.storeId ||
                                  i.product.store == d.store,
                            ))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.quantity} × ${item.product.name} · ${money(item.unitPrice * item.quantity)}',
                                    ),
                                    if (item.note.isNotEmpty)
                                      Text(
                                        item.note,
                                        style: const TextStyle(
                                          color: marketMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    Text(
                                      item.substitution == 'quitar'
                                          ? 'Si falta: quitar'
                                          : 'Si falta: consultar al cliente',
                                      style: const TextStyle(
                                        color: marketMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (d.rejected)
                              Text(
                                d.reason ?? 'Entrega rechazada',
                                style: const TextStyle(color: actionRed),
                              ),
                            if (!o.cancelled && !d.rejected && d.step < 3)
                              MarketButton(
                                const [
                                  '',
                                  'Aceptar y preparar',
                                  'Marcar en camino',
                                  'Confirmar entrega',
                                ][d.step + 1],
                                onTap: busy
                                    ? null
                                    : () => action(() => m.advanceDelivery(d)),
                                secondary: true,
                              ),
                            if (!o.cancelled && !d.rejected && d.step == 0)
                              TextButton.icon(
                                icon: const Icon(Icons.close),
                                label: const Text('Rechazar entrega'),
                                onPressed: busy
                                    ? null
                                    : () async {
                                        final reason = await showDialog<String>(
                                          context: context,
                                          builder: (_) => RejectDeliveryDialog(
                                            store: d.store,
                                          ),
                                        );
                                        if (reason != null && mounted) {
                                          await action(
                                            () => m.rejectDelivery(d, reason),
                                          );
                                        }
                                      },
                              ),
                            const SizedBox(height: 8),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
          ],
          if (tab == 'Catálogo') ...[
            MarketButton(
              'Agregar producto',
              onTap: busy ? null : () => editProduct(),
            ),
            for (final p in products)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: MarketPanel(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.name),
                    subtitle: Text(
                      '${p.store}\n${money(p.regular)} · ${p.stock} unidades · ${p.active ? 'Visible' : 'Oculto'}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: busy ? null : () => editProduct(p),
                  ),
                ),
              ),
          ],
          if (tab == 'Comercios') ...[
            MarketButton(
              'Agregar comercio',
              onTap: busy ? null : () => editStore(),
            ),
            for (final s in m.stores)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: MarketPanel(
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s['name']),
                        subtitle: Text(
                          s['is_open'] ? 'Abierto para pedidos' : 'Cerrado',
                        ),
                        value: s['is_open'],
                        onChanged: busy
                            ? null
                            : (v) => action(() => m.updateStore(s['id'], v)),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => editStore(s),
                        child: const Text('Editar comercio y tiempos'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (tab == 'Soporte') ...[
            if (m.supportRequests.isEmpty)
              const MarketPanel(child: Text('No hay solicitudes.')),
            for (final t in m.supportRequests)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: MarketPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MarketPill(
                        t['status'] == 'open' ? 'Abierta' : 'Resuelta',
                        green: t['status'] == 'resolved',
                      ),
                      const SizedBox(height: 8),
                      Text(t['message']),
                      if ((t['response'] ?? '').toString().isNotEmpty)
                        Text('Respuesta: ${t['response']}'),
                      if (t['order_id'] != null)
                        TextButton(
                          onPressed: () => Clipboard.setData(
                            ClipboardData(text: t['order_id']),
                          ),
                          child: const Text('Copiar identificador del pedido'),
                        ),
                      if (t['status'] == 'open')
                        MarketButton(
                          'Responder y resolver',
                          onTap: busy ? null : () => reply(t),
                          secondary: true,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
