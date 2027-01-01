import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../orders/order_detail_screen.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';

/// Calendar screen showing deliveries per date, day load, Holiday/Reserved
/// markers, and access to the daily suit limit setting.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    required this.schedulingRepository,
    required this.ordersRepository,
    required this.customersRepository,
    required this.measurementsRepository,
    required this.actorId,
    this.photosRepository,
    this.billingRepository,
    this.templatesRepository,
    this.photoPicker,
    this.clock,
    super.key,
  });

  final SchedulingRepository schedulingRepository;
  final OrdersRepository ordersRepository;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final String actorId;
  final PhotosRepository? photosRepository;
  final BillingRepository? billingRepository;
  final MessageTemplatesRepository? templatesRepository;
  final PhotoPicker? photoPicker;
  final DateTime Function()? clock;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _selectedDate = dateOnlyLocal((widget.clock ?? DateTime.now)());
  late DateTime _focusedMonth = DateTime(
    _selectedDate.year,
    _selectedDate.month,
  );

  DateTime get _today => dateOnlyLocal((widget.clock ?? DateTime.now)());

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta);
    });
  }

  void _jumpToToday() {
    final DateTime today = _today;
    setState(() {
      _selectedDate = today;
      _focusedMonth = DateTime(today.year, today.month);
    });
  }

  Future<void> _openSuitLimitDialog(SchedulingSettings settings) async {
    final int? updated = await showDailySuitLimitDialog(
      context,
      schedulingRepository: widget.schedulingRepository,
      currentSettings: settings,
      actorId: widget.actorId,
    );
    if (!mounted || updated == null) return;
    showEniRemToast(
      context,
      message: 'Suit limit updated',
      subtitle: 'Daily limit set to $updated suits.',
    );
  }

  Future<void> _openMarkDayDialog(CalendarDay? existing) async {
    final _MarkDayResult? result = await showDialog<_MarkDayResult>(
      context: context,
      builder: (BuildContext context) => _MarkDayDialog(
        date: _selectedDate,
        existing: existing,
      ),
    );
    if (result == null || !mounted) return;

    if (result.clear) {
      await widget.schedulingRepository.clearDay(_selectedDate);
      if (!mounted) return;
      showEniRemToast(context, message: 'Day mark cleared');
      return;
    }

    await widget.schedulingRepository.markDay(
      date: _selectedDate,
      type: result.type!,
      note: result.note,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    showEniRemToast(
      context,
      message: '${result.type!.label} saved',
      subtitle: _formatLongDate(_selectedDate),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SchedulingSettings>(
      stream: widget.schedulingRepository.watchSettings(),
      builder: (
        BuildContext context,
        AsyncSnapshot<SchedulingSettings> settingsSnap,
      ) {
        final SchedulingSettings settings =
            settingsSnap.data ?? SchedulingSettings.defaults();

        return StreamBuilder<List<CalendarDay>>(
          stream: widget.schedulingRepository.watchCalendarDays(),
          builder: (
            BuildContext context,
            AsyncSnapshot<List<CalendarDay>> daysSnap,
          ) {
            final Map<String, CalendarDay> markedDays = <String, CalendarDay>{
              for (final CalendarDay d in daysSnap.data ?? const <CalendarDay>[])
                d.dateKey: d,
            };

            return StreamBuilder<List<OrderAggregate>>(
              stream: widget.ordersRepository.watchPendingOrders(),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<OrderAggregate>> pendingSnap,
              ) {
                return StreamBuilder<List<OrderAggregate>>(
                  stream: widget.ordersRepository.watchHistoryOrders(),
                  builder: (
                    BuildContext context,
                    AsyncSnapshot<List<OrderAggregate>> historySnap,
                  ) {
                    final List<OrderAggregate> orders = <OrderAggregate>[
                      ...?pendingSnap.data,
                      ...?historySnap.data,
                    ];

                    return StreamBuilder<List<Customer>>(
                      stream: widget.customersRepository.watchCustomers(),
                      builder: (
                        BuildContext context,
                        AsyncSnapshot<List<Customer>> customersSnap,
                      ) {
                    final Map<String, Customer> customerById = <String, Customer>{
                      for (final Customer c
                          in customersSnap.data ?? const <Customer>[])
                        c.id: c,
                    };

                    final Map<String, _DayStats> monthStats = _computeStats(
                      orders,
                    );
                    final String selectedKey = formatDateKey(_selectedDate);
                    final _DayStats selectedStats =
                        monthStats[selectedKey] ?? const _DayStats();
                    final CalendarDay? selectedMarker = markedDays[selectedKey];
                    final bool overLimit =
                        selectedStats.suitCount > settings.dailySuitLimit;

                    final List<_DeliveryEntry> deliveries = _deliveriesForDate(
                      orders: orders,
                      dateKey: selectedKey,
                      customerById: customerById,
                    );

                    return ListView(
                      padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Expanded(
                              child: Text(
                                'Calendar',
                                style: EniRemTypography.screenTitle,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Suit limit',
                              onPressed: () => _openSuitLimitDialog(settings),
                              icon: const Icon(Icons.tune_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: EniRemSpacing.md),
                        _MonthCalendarCard(
                          focusedMonth: _focusedMonth,
                          selectedDate: _selectedDate,
                          today: _today,
                          dailySuitLimit: settings.dailySuitLimit,
                          markedDays: markedDays,
                          dayStats: monthStats,
                          onPreviousMonth: () => _changeMonth(-1),
                          onNextMonth: () => _changeMonth(1),
                          onToday: _jumpToToday,
                          onSelectDate: (DateTime date) =>
                              setState(() => _selectedDate = date),
                        ),
                        const SizedBox(height: EniRemSpacing.md),
                        EniRemCard(
                          padding: const EdgeInsets.all(EniRemSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      _formatLongDate(_selectedDate),
                                      style: EniRemTypography.sectionTitle,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _openMarkDayDialog(selectedMarker),
                                    icon: Icon(
                                      selectedMarker == null
                                          ? Icons.event_busy_outlined
                                          : Icons.edit_calendar_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      selectedMarker == null
                                          ? 'Mark day'
                                          : 'Edit mark',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: EniRemSpacing.xs),
                              Wrap(
                                spacing: EniRemSpacing.sm,
                                runSpacing: EniRemSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    '${selectedStats.orderCount} '
                                    '${selectedStats.orderCount == 1 ? 'order' : 'orders'}'
                                    ' · ${selectedStats.itemCount} '
                                    '${selectedStats.itemCount == 1 ? 'item' : 'items'}'
                                    ' · ${selectedStats.suitCount}/'
                                    '${settings.dailySuitLimit} suits',
                                    style: EniRemTypography.bodyStrong.copyWith(
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (overLimit)
                                    const EniRemStatusChip(
                                      label: 'Over limit',
                                      tone: EniRemStatusTone.warning,
                                    ),
                                ],
                              ),
                              if (selectedMarker != null) ...<Widget>[
                                const SizedBox(height: EniRemSpacing.sm),
                                _CalendarMarkerBanner(
                                  marker: selectedMarker,
                                  onClear: () async {
                                    await widget.schedulingRepository.clearDay(
                                      _selectedDate,
                                    );
                                    if (!context.mounted) return;
                                    showEniRemToast(
                                      context,
                                      message: 'Day mark cleared',
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: EniRemSpacing.md),
                        Text(
                          'Deliveries (${deliveries.length})',
                          style: EniRemTypography.sectionTitle,
                        ),
                        const SizedBox(height: EniRemSpacing.sm),
                        if (deliveries.isEmpty)
                          const EniRemEmptyState(
                            icon: Icons.event_available_outlined,
                            title: 'No deliveries due',
                            message:
                                'Orders scheduled for this date will appear here.',
                          )
                        else
                          ...deliveries.map((_DeliveryEntry entry) {
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: EniRemSpacing.sm,
                              ),
                              child: EniRemCard(
                                onTap: () {
                                  Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (BuildContext context) =>
                                          OrderDetailScreen(
                                        orderId: entry.aggregate.order.id,
                                        ordersRepository:
                                            widget.ordersRepository,
                                        customersRepository:
                                            widget.customersRepository,
                                        measurementsRepository:
                                            widget.measurementsRepository,
                                        schedulingRepository:
                                            widget.schedulingRepository,
                                        billingRepository:
                                            widget.billingRepository,
                                        templatesRepository:
                                            widget.templatesRepository,
                                        photosRepository:
                                            widget.photosRepository,
                                        photoPicker: widget.photoPicker,
                                        actorId: widget.actorId,
                                        initialOrder: entry.aggregate,
                                        initialCustomer: entry.customer,
                                      ),
                                    ),
                                  );
                                },
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            '${entry.customer?.name ?? 'Customer'} · '
                                            '${entry.aggregate.order.number}',
                                            style: EniRemTypography.bodyStrong,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${entry.item.garmentName} · '
                                            '${entry.item.workType.label}'
                                            '${countsTowardSuitLimit(entry.item) ? ' · Suit' : ''}',
                                            style: EniRemTypography.secondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                    EniRemStatusChip(
                                      label: entry.item.status.label,
                                      tone: itemStatusTone(entry.item.status),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    );
                  },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Map<String, _DayStats> _computeStats(List<OrderAggregate> orders) {
    final Map<String, Set<String>> orderIdsByDate = <String, Set<String>>{};
    final Map<String, int> itemsByDate = <String, int>{};
    final Map<String, int> suitsByDate = <String, int>{};

    for (final OrderAggregate agg in orders) {
      for (final OrderItem item in agg.items) {
        if (item.status == OrderItemStatus.cancelled) continue;
        final String key = formatDateKey(item.deliveryDate);
        orderIdsByDate.putIfAbsent(key, () => <String>{}).add(agg.order.id);
        itemsByDate[key] = (itemsByDate[key] ?? 0) + 1;
        if (countsTowardSuitLimit(item)) {
          suitsByDate[key] = (suitsByDate[key] ?? 0) + 1;
        }
      }
    }

    final Map<String, _DayStats> result = <String, _DayStats>{};
    for (final String key in itemsByDate.keys) {
      result[key] = _DayStats(
        orderCount: orderIdsByDate[key]?.length ?? 0,
        itemCount: itemsByDate[key] ?? 0,
        suitCount: suitsByDate[key] ?? 0,
      );
    }
    return result;
  }

  List<_DeliveryEntry> _deliveriesForDate({
    required List<OrderAggregate> orders,
    required String dateKey,
    required Map<String, Customer> customerById,
  }) {
    final List<_DeliveryEntry> entries = <_DeliveryEntry>[];
    for (final OrderAggregate agg in orders) {
      final Customer? customer = customerById[agg.order.customerId];
      for (final OrderItem item in agg.items) {
        if (item.status == OrderItemStatus.cancelled) continue;
        if (formatDateKey(item.deliveryDate) == dateKey) {
          entries.add(
            _DeliveryEntry(aggregate: agg, item: item, customer: customer),
          );
        }
      }
    }
    return entries;
  }
}

/// Opens a dialog to update the daily suit limit setting.
Future<int?> showDailySuitLimitDialog(
  BuildContext context, {
  required SchedulingRepository schedulingRepository,
  required SchedulingSettings currentSettings,
  required String actorId,
}) {
  return showDialog<int>(
    context: context,
    builder: (BuildContext context) => _DailySuitLimitDialog(
      schedulingRepository: schedulingRepository,
      currentSettings: currentSettings,
      actorId: actorId,
    ),
  );
}

class _DailySuitLimitDialog extends StatefulWidget {
  const _DailySuitLimitDialog({
    required this.schedulingRepository,
    required this.currentSettings,
    required this.actorId,
  });

  final SchedulingRepository schedulingRepository;
  final SchedulingSettings currentSettings;
  final String actorId;

  @override
  State<_DailySuitLimitDialog> createState() => _DailySuitLimitDialogState();
}

class _DailySuitLimitDialogState extends State<_DailySuitLimitDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.currentSettings.dailySuitLimit.toString(),
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final int? parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1) {
      setState(() => _error = 'Enter a whole number of 1 or more.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    await widget.schedulingRepository.saveSettings(
      dailySuitLimit: parsed,
      reminderTime: widget.currentSettings.reminderTime,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Daily suit limit'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Warn when a delivery date has more than this many full suits.',
            style: EniRemTypography.secondary,
          ),
          const SizedBox(height: EniRemSpacing.md),
          EniRemTextField(
            label: 'Suits per day',
            controller: _controller,
            keyboardType: TextInputType.number,
            hintText: '4',
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.sm),
            Text(
              _error!,
              style: EniRemTypography.secondary.copyWith(
                color: EniRemColors.danger,
              ),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _MonthCalendarCard extends StatelessWidget {
  const _MonthCalendarCard({
    required this.focusedMonth,
    required this.selectedDate,
    required this.today,
    required this.dailySuitLimit,
    required this.markedDays,
    required this.dayStats,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onToday,
    required this.onSelectDate,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final DateTime today;
  final int dailySuitLimit;
  final Map<String, CalendarDay> markedDays;
  final Map<String, _DayStats> dayStats;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final DateTime firstOfMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month,
    );
    final int daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    // Monday = 1 .. Sunday = 7 -> leading empty cells 0..6
    final int leadingEmpty = firstOfMonth.weekday - 1;
    final int totalCells = leadingEmpty + daysInMonth;
    final int rowCount = (totalCells / 7).ceil();

    const List<String> weekdays = <String>[
      'M',
      'T',
      'W',
      'T',
      'F',
      'S',
      'S',
    ];

    return EniRemCard(
      padding: const EdgeInsets.all(EniRemSpacing.md),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                tooltip: 'Previous month',
                onPressed: onPreviousMonth,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  '${_monthName(focusedMonth.month)} ${focusedMonth.year}',
                  textAlign: TextAlign.center,
                  style: EniRemTypography.sectionTitle,
                ),
              ),
              TextButton(
                onPressed: onToday,
                child: const Text('Today'),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: onNextMonth,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.xs),
          Row(
            children: weekdays.map((String day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: EniRemTypography.secondary.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: EniRemSpacing.xs),
          ...List<Widget>.generate(rowCount, (int row) {
            return Row(
              children: List<Widget>.generate(7, (int col) {
                final int cellIndex = row * 7 + col;
                final int dayNum = cellIndex - leadingEmpty + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const Expanded(child: SizedBox(height: 44));
                }
                final DateTime cellDate = DateTime(
                  focusedMonth.year,
                  focusedMonth.month,
                  dayNum,
                );
                final String key = formatDateKey(cellDate);
                final bool isSelected =
                    cellDate.year == selectedDate.year &&
                    cellDate.month == selectedDate.month &&
                    cellDate.day == selectedDate.day;
                final bool isToday =
                    cellDate.year == today.year &&
                    cellDate.month == today.month &&
                    cellDate.day == today.day;
                final CalendarDay? marker = markedDays[key];
                final _DayStats? stats = dayStats[key];
                final int suits = stats?.suitCount ?? 0;
                final int items = stats?.itemCount ?? 0;

                Color? dotColor;
                if (marker != null) {
                  dotColor = marker.type == CalendarDayType.holiday
                      ? EniRemColors.danger
                      : EniRemColors.warning;
                } else if (suits > dailySuitLimit) {
                  dotColor = EniRemColors.warning;
                } else if (items > 0) {
                  dotColor = EniRemColors.primary;
                }

                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onSelectDate(cellDate),
                    child: Container(
                      height: 44,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? EniRemColors.primary
                            : isToday
                            ? EniRemColors.primarySoft
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: isToday && !isSelected
                            ? Border.all(color: EniRemColors.primary)
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            '$dayNum',
                            style: EniRemTypography.body.copyWith(
                              fontWeight: isSelected || isToday
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : EniRemColors.ink,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          if (dotColor != null)
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isSelected ? Colors.white : dotColor,
                                shape: BoxShape.circle,
                              ),
                            )
                          else
                            const SizedBox(height: 6),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            );
          }),
        ],
      ),
    );
  }
}

class _CalendarMarkerBanner extends StatelessWidget {
  const _CalendarMarkerBanner({
    required this.marker,
    required this.onClear,
  });

  final CalendarDay marker;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final bool isHoliday = marker.type == CalendarDayType.holiday;
    final Color bg =
        isHoliday ? EniRemColors.dangerBg : EniRemColors.warningBg;
    final Color fg = isHoliday ? EniRemColors.danger : EniRemColors.warning;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: EniRemSpacing.sm,
        vertical: EniRemSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isHoliday ? Icons.celebration_outlined : Icons.lock_clock_outlined,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  marker.type.label,
                  style: EniRemTypography.bodyStrong.copyWith(color: fg),
                ),
                if (marker.note != null && marker.note!.isNotEmpty)
                  Text(
                    marker.note!,
                    style: EniRemTypography.secondary.copyWith(color: fg),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: onClear,
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _MarkDayResult {
  const _MarkDayResult({this.type, this.note, this.clear = false});

  final CalendarDayType? type;
  final String? note;
  final bool clear;
}

class _MarkDayDialog extends StatefulWidget {
  const _MarkDayDialog({required this.date, this.existing});

  final DateTime date;
  final CalendarDay? existing;

  @override
  State<_MarkDayDialog> createState() => _MarkDayDialogState();
}

class _MarkDayDialogState extends State<_MarkDayDialog> {
  late CalendarDayType _type =
      widget.existing?.type ?? CalendarDayType.holiday;
  late final TextEditingController _noteController = TextEditingController(
    text: widget.existing?.note ?? '',
  );

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Mark ${_formatLongDate(widget.date)}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          EniRemSegmentedControl<CalendarDayType>(
            segments: const <(CalendarDayType, String)>[
              (CalendarDayType.holiday, 'Holiday'),
              (CalendarDayType.reserved, 'Reserved'),
            ],
            selected: _type,
            onChanged: (CalendarDayType value) =>
                setState(() => _type = value),
          ),
          const SizedBox(height: EniRemSpacing.md),
          EniRemTextField(
            label: 'Note (optional)',
            controller: _noteController,
            hintText: 'e.g. Eid, family wedding',
          ),
        ],
      ),
      actions: <Widget>[
        if (widget.existing != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _MarkDayResult(clear: true)),
            child: const Text('Clear mark'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _MarkDayResult(type: _type, note: _noteController.text.trim()),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _DayStats {
  const _DayStats({
    this.orderCount = 0,
    this.itemCount = 0,
    this.suitCount = 0,
  });

  final int orderCount;
  final int itemCount;
  final int suitCount;
}

class _DeliveryEntry {
  const _DeliveryEntry({
    required this.aggregate,
    required this.item,
    required this.customer,
  });

  final OrderAggregate aggregate;
  final OrderItem item;
  final Customer? customer;
}

String _monthName(int month) {
  const List<String> names = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return names[month - 1];
}

String _formatLongDate(DateTime date) {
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
  const List<String> weekdays = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
}
