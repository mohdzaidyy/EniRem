import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/orders/orders.dart';
import '../billing/billing_ui.dart';
import '../shared/shared.dart';

/// Opens a dialog to pick a message template, preview/edit the filled message,
/// and open WhatsApp (`https://wa.me/+91...`) with the text prefilled.
Future<void> showSendWhatsAppDialog(
  BuildContext context, {
  required MessageTemplatesRepository templatesRepository,
  required OrderAggregate aggregate,
  required OrderBillSummary bill,
  Customer? customer,
  WhatsAppLauncher? whatsAppLauncher,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => _SendWhatsAppDialog(
      templatesRepository: templatesRepository,
      aggregate: aggregate,
      bill: bill,
      customer: customer,
      whatsAppLauncher: whatsAppLauncher,
      hostContext: context,
    ),
  );
}

class _SendWhatsAppDialog extends StatefulWidget {
  const _SendWhatsAppDialog({
    required this.templatesRepository,
    required this.aggregate,
    required this.bill,
    required this.hostContext,
    this.customer,
    this.whatsAppLauncher,
  });

  final MessageTemplatesRepository templatesRepository;
  final OrderAggregate aggregate;
  final OrderBillSummary bill;
  final Customer? customer;
  final WhatsAppLauncher? whatsAppLauncher;
  final BuildContext hostContext;

  @override
  State<_SendWhatsAppDialog> createState() => _SendWhatsAppDialogState();
}

class _SendWhatsAppDialogState extends State<_SendWhatsAppDialog> {
  final TextEditingController _messageController = TextEditingController();
  List<MessageTemplate> _templates = const <MessageTemplate>[];
  MessageTemplate? _selectedTemplate;
  late OrderItem? _selectedItem = _defaultItem();
  bool _loading = true;

  OrderItem? _defaultItem() {
    for (final OrderItem item in widget.aggregate.items) {
      if (item.status != OrderItemStatus.cancelled) return item;
    }
    return widget.aggregate.items.isNotEmpty
        ? widget.aggregate.items.first
        : null;
  }

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadTemplates() async {
    final List<MessageTemplate> list =
        await widget.templatesRepository.listTemplates();
    if (!mounted) return;
    setState(() {
      _templates = list;
      _selectedTemplate = list.isNotEmpty ? list.first : null;
      _loading = false;
    });
    _applyTemplate();
  }

  void _applyTemplate() {
    final MessageTemplate? tpl = _selectedTemplate;
    final OrderItem? item = _selectedItem;
    if (tpl == null) return;
    final String filled = fillMessageTemplate(
      tpl.text,
      customerName: widget.customer?.name ?? 'Customer',
      itemName: item?.garmentName ?? 'order ${widget.aggregate.order.number}',
      deliveryDate: item?.deliveryDate ?? widget.aggregate.order.orderDate,
      balance: widget.bill.balance,
    );
    _messageController.text = filled;
  }

  Future<void> _send() async {
    final String message = _messageController.text.trim();
    if (message.isEmpty) return;

    final String? phone = widget.customer?.whatsapp ?? widget.customer?.phone;
    final Uri uri = buildWhatsAppMessageUri(
      phone: phone ?? '',
      message: message,
    );
    final WhatsAppLauncher launcher =
        widget.whatsAppLauncher ??
        ((Uri u) => launchUrl(u, mode: LaunchMode.externalApplication));

    final bool launched = await launcher(uri);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (!widget.hostContext.mounted) return;
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: message));
      if (!widget.hostContext.mounted) return;
      showEniRemToast(
        widget.hostContext,
        message: 'WhatsApp not available',
        subtitle: 'Message copied to clipboard instead.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? rawPhone =
        widget.customer?.whatsapp ?? widget.customer?.phone;
    final String normalizedPhone =
        rawPhone == null ? '' : normalizeWhatsAppPhone(rawPhone);
    final List<OrderItem> activeItems = widget.aggregate.items
        .where((OrderItem i) => i.status != OrderItemStatus.cancelled)
        .toList();

    return AlertDialog(
      title: const Text('Send on WhatsApp'),
      content: _loading
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (normalizedPhone.isNotEmpty) ...<Widget>[
                    Text(
                      'To: $normalizedPhone',
                      style: EniRemTypography.secondaryStrong,
                    ),
                    const SizedBox(height: EniRemSpacing.sm),
                  ],
                  const Text('Template', style: EniRemTypography.label),
                  const SizedBox(height: EniRemSpacing.xs),
                  Wrap(
                    spacing: EniRemSpacing.xs,
                    runSpacing: EniRemSpacing.xs,
                    children: _templates.map((MessageTemplate tpl) {
                      return EniRemFilterChip(
                        label: tpl.name,
                        selected: _selectedTemplate?.id == tpl.id,
                        onTap: () {
                          setState(() => _selectedTemplate = tpl);
                          _applyTemplate();
                        },
                      );
                    }).toList(),
                  ),
                  if (activeItems.length > 1) ...<Widget>[
                    const SizedBox(height: EniRemSpacing.md),
                    const Text('Item', style: EniRemTypography.label),
                    const SizedBox(height: EniRemSpacing.xs),
                    Wrap(
                      spacing: EniRemSpacing.xs,
                      runSpacing: EniRemSpacing.xs,
                      children: activeItems.map((OrderItem item) {
                        return EniRemFilterChip(
                          label: item.garmentName,
                          selected: _selectedItem?.id == item.id,
                          onTap: () {
                            setState(() => _selectedItem = item);
                            _applyTemplate();
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: EniRemSpacing.md),
                  EniRemTextField(
                    label: 'Message',
                    controller: _messageController,
                    maxLines: 4,
                    hintText: 'Message text',
                  ),
                ],
              ),
            ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : _send,
          icon: const Icon(Icons.send_outlined, size: 18),
          label: const Text('Send on WhatsApp'),
        ),
      ],
    );
  }
}
