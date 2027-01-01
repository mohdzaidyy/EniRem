import '../../orders/orders.dart';
import '../../scheduling/scheduling.dart';
import 'notification_models.dart';

/// Default starter templates (`specs/01-data-model.md`).
List<MessageTemplate> defaultMessageTemplates(DateTime now) =>
    <MessageTemplate>[
      MessageTemplate(
        id: 'tpl-ready',
        type: MessageTemplateType.ready,
        name: 'Order ready',
        text:
            'Hi {name}, your {item} is ready at EniRem Boutique! Balance: {balance}.',
        createdAt: now,
        createdBy: 'system',
        updatedAt: now,
      ),
      MessageTemplate(
        id: 'tpl-trial',
        type: MessageTemplateType.trial,
        name: 'Trial reminder',
        text:
            'Hi {name}, your {item} is ready for trial on {date} at EniRem Boutique.',
        createdAt: now,
        createdBy: 'system',
        updatedAt: now,
      ),
      MessageTemplate(
        id: 'tpl-reminder',
        type: MessageTemplateType.reminder,
        name: 'Delivery reminder',
        text:
            'Hi {name}, reminder for your {item} delivery on {date}. Balance: {balance}.',
        createdAt: now,
        createdBy: 'system',
        updatedAt: now,
      ),
    ];

/// Fills `{name}`, `{item}`, `{date}`, and `{balance}` placeholders.
String fillMessageTemplate(
  String template, {
  required String customerName,
  required String itemName,
  required DateTime deliveryDate,
  required int balance,
}) {
  final String balanceText = balance < 0
      ? 'Refund ₹${-balance}'
      : balance == 0
      ? '₹0 (Settled)'
      : '₹$balance';

  return template
      .replaceAll('{name}', customerName.trim())
      .replaceAll('{item}', itemName.trim())
      .replaceAll('{date}', _formatShortDate(deliveryDate))
      .replaceAll('{balance}', balanceText);
}

/// Normalizes a phone number to `+91...` E.164 format for WhatsApp.
///
/// - 10-digit local Indian number -> `+91XXXXXXXXXX`
/// - 11-digit leading `0` -> `+91XXXXXXXXXX`
/// - 12-digit leading `91` -> `+91XXXXXXXXXX`
/// - Empty or invalid (< 10 digits) -> `''`
String normalizeWhatsAppPhone(String raw) {
  final String digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 10) return '+91$digits';
  if (digits.length == 11 && digits.startsWith('0')) {
    return '+91${digits.substring(1)}';
  }
  if (digits.length >= 11) return '+$digits';
  return '';
}

/// Builds a `https://wa.me/...` URI with normalized `+91` digits and [message].
Uri buildWhatsAppMessageUri({required String phone, required String message}) {
  final String normalized = normalizeWhatsAppPhone(phone);
  final String digits = normalized.replaceAll('+', '');
  final String path = digits.isNotEmpty ? '/$digits' : '/';
  return Uri.https('wa.me', path, <String, String>{'text': message});
}

/// Parses `HH:mm` reminder time (e.g. `'09:00'`), falling back to 09:00.
({int hour, int minute}) parseReminderTime(String raw) {
  final List<String> parts = raw.trim().split(':');
  if (parts.length == 2) {
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h != null && m != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
      return (hour: h, minute: m);
    }
  }
  return (hour: 9, minute: 0);
}

/// Computes local reminders from pending [orders] (`specs/02-business-rules.md`):
/// - Daily at [reminderTime]: overdue, due today, and due tomorrow items.
/// - 2 days before delivery: items still `Booked` or `Cutting`.
List<ScheduledReminder> computeReminders({
  required Iterable<OrderAggregate> orders,
  required String reminderTime,
  required DateTime now,
}) {
  final DateTime today = dateOnlyLocal(now);
  final DateTime tomorrow = today.add(const Duration(days: 1));
  final DateTime twoDaysAhead = today.add(const Duration(days: 2));
  final ({int hour, int minute}) time = parseReminderTime(reminderTime);
  final DateTime scheduledAt = DateTime(
    today.year,
    today.month,
    today.day,
    time.hour,
    time.minute,
  );
  final String dateKey = formatDateKey(today);

  final List<OrderItem> overdue = <OrderItem>[];
  final List<OrderItem> dueToday = <OrderItem>[];
  final List<OrderItem> dueTomorrow = <OrderItem>[];
  final List<OrderItem> twoDaysBookedOrCutting = <OrderItem>[];

  for (final OrderAggregate agg in orders) {
    for (final OrderItem item in agg.items) {
      if (item.status.isClosed) continue;
      final DateTime due = dateOnlyLocal(item.deliveryDate);
      if (due.isBefore(today)) {
        overdue.add(item);
      } else if (due == today) {
        dueToday.add(item);
      } else if (due == tomorrow) {
        dueTomorrow.add(item);
      } else if (due == twoDaysAhead &&
          (item.status == OrderItemStatus.booked ||
              item.status == OrderItemStatus.cutting)) {
        twoDaysBookedOrCutting.add(item);
      }
    }
  }

  final List<ScheduledReminder> reminders = <ScheduledReminder>[];

  if (overdue.isNotEmpty) {
    reminders.add(
      ScheduledReminder(
        id: 'rem-overdue-$dateKey',
        category: ReminderCategory.overdue,
        scheduledAt: scheduledAt,
        title: '${overdue.length} overdue item(s)',
        body: overdue.map((OrderItem i) => i.garmentName).join(', '),
        itemIds: overdue.map((OrderItem i) => i.id).toList(),
      ),
    );
  }
  if (dueToday.isNotEmpty) {
    reminders.add(
      ScheduledReminder(
        id: 'rem-today-$dateKey',
        category: ReminderCategory.dueToday,
        scheduledAt: scheduledAt,
        title: '${dueToday.length} item(s) due today',
        body: dueToday.map((OrderItem i) => i.garmentName).join(', '),
        itemIds: dueToday.map((OrderItem i) => i.id).toList(),
      ),
    );
  }
  if (dueTomorrow.isNotEmpty) {
    reminders.add(
      ScheduledReminder(
        id: 'rem-tomorrow-$dateKey',
        category: ReminderCategory.dueTomorrow,
        scheduledAt: scheduledAt,
        title: '${dueTomorrow.length} item(s) due tomorrow',
        body: dueTomorrow.map((OrderItem i) => i.garmentName).join(', '),
        itemIds: dueTomorrow.map((OrderItem i) => i.id).toList(),
      ),
    );
  }
  if (twoDaysBookedOrCutting.isNotEmpty) {
    reminders.add(
      ScheduledReminder(
        id: 'rem-2days-$dateKey',
        category: ReminderCategory.bookedOrCuttingTwoDays,
        scheduledAt: scheduledAt,
        title:
            '${twoDaysBookedOrCutting.length} item(s) due in 2 days still Booked/Cutting',
        body: twoDaysBookedOrCutting
            .map((OrderItem i) => '${i.garmentName} (${i.status.label})')
            .join(', '),
        itemIds: twoDaysBookedOrCutting.map((OrderItem i) => i.id).toList(),
      ),
    );
  }

  return reminders;
}

String _formatShortDate(DateTime date) {
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final DateTime local = date.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
