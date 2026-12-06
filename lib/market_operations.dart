import 'package:flutter/material.dart';
import 'market_design.dart';
import 'market_state.dart';
import 'market_errors.dart';

class RejectDeliveryDialog extends StatefulWidget {
  const RejectDeliveryDialog({super.key, required this.store});
  final String store;
  @override
  State<RejectDeliveryDialog> createState() => _RejectDeliveryDialogState();
}

class _RejectDeliveryDialogState extends State<RejectDeliveryDialog> {
  final reason = TextEditingController(), form = GlobalKey<FormState>();
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rechazar entrega'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.store,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Se devolverá el stock reservado y se descontarán estos productos y su entrega del total. El cliente recibirá el motivo.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: reason,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              maxLength: 250,
              decoration: const InputDecoration(
                labelText: 'Motivo para el cliente',
              ),
              validator: (v) => (v ?? '').trim().length < 5
                  ? 'Escribe al menos 5 caracteres.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, reason.text.trim());
          }
        },
        child: const Text('Rechazar entrega'),
      ),
    ],
  );
}

class NotificationsView extends StatefulWidget {
  const NotificationsView({
    super.key,
    required this.market,
    required this.onOpen,
  });
  final MarketState market;
  final ValueChanged<Map<String, dynamic>> onOpen;
  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  bool busy = false;
  Future<void> read([Map<String, dynamic>? notice]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.market.markNoticesRead(notice?['id'] as String?);
      if (mounted && notice != null) widget.onOpen(notice);
    } catch (e, stackTrace) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e, stackTrace: stackTrace))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarketPanel(
          color: marketRed,
          padding: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TU ACTIVIDAD',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .6,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      const TextSpan(
                        text: 'Todo sobre\n',
                        children: [
                          TextSpan(
                            text: 'tus pedidos.',
                            style: TextStyle(color: marketYellow),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 80,
                    height: 90,
                    child: MarketArt('parcel', fit: BoxFit.contain),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Cambios de entrega y respuestas de soporte en un solo lugar.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: heading('Avisos')),
            Flexible(
              flex: 2,
              child: TextButton(
                onPressed: busy || widget.market.unreadNotices == 0
                    ? null
                    : () => read(),
                child: const Text(
                  'Marcar todos como leídos',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
        if (widget.market.notifications.isEmpty)
          const MarketPanel(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Aún no tienes avisos. Aquí verás las novedades de tus pedidos y soporte.',
              ),
            ),
          ),
        for (final n in widget.market.notifications)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MarketPanel(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  n['kind'] == 'support'
                      ? Icons.support_agent_outlined
                      : Icons.local_shipping_outlined,
                  color: n['read_at'] == null ? actionRed : marketMuted,
                ),
                title: Text(
                  n['title'] as String,
                  style: TextStyle(
                    fontWeight: n['read_at'] == null
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n['body'] as String),
                    const SizedBox(height: 6),
                    Text(
                      _time(n['created_at'] as String),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
                trailing: n['read_at'] == null
                    ? const Icon(Icons.circle, size: 9, color: actionRed)
                    : null,
                onTap: busy ? null : () => read(n),
              ),
            ),
          ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            'Estos avisos se consultan dentro de la app. Se actualizan al abrirla y mientras la usas.',
            style: TextStyle(fontSize: 12, color: marketMuted),
          ),
        ),
      ],
    ),
  );
  String _time(String source) {
    final d = DateTime.parse(source).toLocal();
    return '${d.day}/${d.month} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}
