import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/scheduling/scheduling.dart';
import '../shared/shared.dart';

/// Callback to request local notification permission on the device.
typedef NotificationPermissionRequester = Future<bool> Function();

/// Callback to check whether notifications are currently enabled on the device.
typedef NotificationPermissionChecker = Future<bool> Function();

/// Callback to schedule a short-delay test notification for device verification.
typedef TestNotificationScheduler = Future<void> Function();

/// Settings screen for daily reminder permission, reminder time, scheduled
/// reminders preview, and WhatsApp message templates (`T20`).
class RemindersAndTemplatesScreen extends StatefulWidget {
  const RemindersAndTemplatesScreen({
    required this.schedulingRepository,
    required this.remindersRepository,
    required this.templatesRepository,
    required this.actorId,
    this.requestNotificationPermission,
    this.checkNotificationsEnabled,
    this.scheduleTestNotification,
    this.initialPermissionGranted = true,
    super.key,
  });

  final SchedulingRepository schedulingRepository;
  final RemindersRepository remindersRepository;
  final MessageTemplatesRepository templatesRepository;
  final String actorId;
  final NotificationPermissionRequester? requestNotificationPermission;
  final NotificationPermissionChecker? checkNotificationsEnabled;
  final TestNotificationScheduler? scheduleTestNotification;
  final bool initialPermissionGranted;

  @override
  State<RemindersAndTemplatesScreen> createState() =>
      _RemindersAndTemplatesScreenState();
}

class _RemindersAndTemplatesScreenState
    extends State<RemindersAndTemplatesScreen> {
  late bool _permissionGranted = widget.initialPermissionGranted;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final NotificationPermissionChecker? checker =
        widget.checkNotificationsEnabled;
    if (checker == null) return;
    final bool enabled = await checker();
    if (!mounted) return;
    setState(() => _permissionGranted = enabled);
  }

  Future<void> _requestPermission() async {
    final bool granted = widget.requestNotificationPermission != null
        ? await widget.requestNotificationPermission!()
        : true;
    if (!mounted) return;
    setState(() => _permissionGranted = granted);
    showEniRemToast(
      context,
      message: granted ? 'Reminders enabled' : 'Notifications not allowed',
      subtitle: granted
          ? 'Daily delivery reminders are active.'
          : 'Enable notifications in phone settings.',
      isError: !granted,
    );
  }

  Future<void> _pickReminderTime(SchedulingSettings settings) async {
    final ({int hour, int minute}) current = parseReminderTime(
      settings.reminderTime,
    );
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null || !mounted) return;

    final String formatted =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';

    await widget.schedulingRepository.saveSettings(
      dailySuitLimit: settings.dailySuitLimit,
      reminderTime: formatted,
      actorId: widget.actorId,
    );
    await widget.remindersRepository.refreshReminders();
    if (!mounted) return;
    showEniRemToast(
      context,
      message: 'Reminder time updated',
      subtitle: 'Daily reminders set for $formatted.',
    );
  }

  Future<void> _refreshNow() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final List<ScheduledReminder> list =
        await widget.remindersRepository.refreshReminders();
    if (!mounted) return;
    setState(() => _refreshing = false);
    showEniRemToast(
      context,
      message: 'Reminders refreshed',
      subtitle: '${list.length} active reminder group(s).',
    );
  }

  Future<void> _editTemplate({MessageTemplate? existing}) async {
    final _TemplateEditResult? res = await showDialog<_TemplateEditResult>(
      context: context,
      builder: (BuildContext context) => _TemplateEditorDialog(
        existing: existing,
      ),
    );
    if (res == null || !mounted) return;

    if (res.delete && existing != null) {
      await widget.templatesRepository.deleteTemplate(existing.id);
      if (!mounted) return;
      showEniRemToast(context, message: 'Template deleted');
      return;
    }

    await widget.templatesRepository.saveTemplate(
      id: existing?.id,
      type: res.type!,
      name: res.name!,
      text: res.text!,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    showEniRemToast(
      context,
      message: existing == null ? 'Template added' : 'Template saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(title: const Text('Reminders & messages')),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
            children: <Widget>[
              if (!_permissionGranted) ...<Widget>[
                EniRemCard(
                  padding: const EdgeInsets.all(EniRemSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Notification permission',
                        style: EniRemTypography.sectionTitle,
                      ),
                      const SizedBox(height: EniRemSpacing.xs),
                      const Text(
                        'Allow notifications so daily delivery reminders arrive even when the app is closed.',
                        style: EniRemTypography.secondary,
                      ),
                      const SizedBox(height: EniRemSpacing.md),
                      EniRemPrimaryButton(
                        label: 'Enable reminders',
                        icon: Icons.notifications_active_outlined,
                        onPressed: _requestPermission,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: EniRemSpacing.md),
              ],
              StreamBuilder<SchedulingSettings>(
                stream: widget.schedulingRepository.watchSettings(),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<SchedulingSettings> settingsSnap,
                ) {
                  final SchedulingSettings settings =
                      settingsSnap.data ?? SchedulingSettings.defaults();
                  return EniRemCard(
                    padding: const EdgeInsets.all(EniRemSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Expanded(
                              child: Text(
                                'Daily reminder time',
                                style: EniRemTypography.sectionTitle,
                              ),
                            ),
                            EniRemStatusChip(
                              label: _permissionGranted ? 'Enabled' : 'Off',
                              tone: _permissionGranted
                                  ? EniRemStatusTone.success
                                  : EniRemStatusTone.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: EniRemSpacing.xs),
                        Text(
                          'Reminds about today, tomorrow, overdue, and 2-day Booked/Cutting items at ${settings.reminderTime}.',
                          style: EniRemTypography.secondary,
                        ),
                        const SizedBox(height: EniRemSpacing.md),
                        Wrap(
                          spacing: EniRemSpacing.sm,
                          runSpacing: EniRemSpacing.sm,
                          children: <Widget>[
                            OutlinedButton.icon(
                              onPressed: () => _pickReminderTime(settings),
                              icon: const Icon(Icons.schedule_rounded, size: 18),
                              label: Text('Time: ${settings.reminderTime}'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _refreshing ? null : _refreshNow,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                _refreshing ? 'Refreshing...' : 'Refresh now',
                              ),
                            ),
                            if (widget.scheduleTestNotification != null)
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await widget.scheduleTestNotification!();
                                  if (!context.mounted) return;
                                  showEniRemToast(
                                    context,
                                    message: 'Test reminder scheduled',
                                    subtitle:
                                        'Arrives in ~5 seconds even if app is closed.',
                                  );
                                },
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 18,
                                ),
                                label: const Text('Send test (5s)'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: EniRemSpacing.md),
              StreamBuilder<List<ScheduledReminder>>(
                stream: widget.remindersRepository.watchScheduledReminders(),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<ScheduledReminder>> snap,
                ) {
                  final List<ScheduledReminder> reminders =
                      snap.data ?? const <ScheduledReminder>[];
                  return EniRemCard(
                    padding: const EdgeInsets.all(EniRemSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Scheduled reminders (${reminders.length})',
                          style: EniRemTypography.sectionTitle,
                        ),
                        const SizedBox(height: EniRemSpacing.sm),
                        if (reminders.isEmpty)
                          const Text(
                            'No pending reminders right now.',
                            style: EniRemTypography.secondary,
                          )
                        else
                          for (final ScheduledReminder r in reminders)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    r.title,
                                    style: EniRemTypography.bodyStrong,
                                  ),
                                  Text(
                                    r.body,
                                    style: EniRemTypography.secondary,
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: EniRemSpacing.lg),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'WhatsApp templates',
                      style: EniRemTypography.sectionTitle,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _editTemplate(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add template'),
                  ),
                ],
              ),
              const SizedBox(height: EniRemSpacing.xs),
              const Text(
                'Placeholders: {name}, {item}, {date}, {balance}',
                style: EniRemTypography.secondary,
              ),
              const SizedBox(height: EniRemSpacing.sm),
              StreamBuilder<List<MessageTemplate>>(
                stream: widget.templatesRepository.watchTemplates(),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<MessageTemplate>> tplSnap,
                ) {
                  final List<MessageTemplate> templates =
                      tplSnap.data ?? const <MessageTemplate>[];
                  return Column(
                    children: templates.map((MessageTemplate tpl) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: EniRemSpacing.sm),
                        child: EniRemCard(
                          onTap: () => _editTemplate(existing: tpl),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          tpl.name,
                                          style: EniRemTypography.bodyStrong,
                                        ),
                                        const SizedBox(width: 8),
                                        EniRemStatusChip(
                                          label: tpl.type.label,
                                          tone: EniRemStatusTone.neutral,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      tpl.text,
                                      style: EniRemTypography.secondary,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.edit_outlined,
                                color: EniRemColors.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateEditResult {
  const _TemplateEditResult({
    this.type,
    this.name,
    this.text,
    this.delete = false,
  });

  final MessageTemplateType? type;
  final String? name;
  final String? text;
  final bool delete;
}

class _TemplateEditorDialog extends StatefulWidget {
  const _TemplateEditorDialog({this.existing});

  final MessageTemplate? existing;

  @override
  State<_TemplateEditorDialog> createState() => _TemplateEditorDialogState();
}

class _TemplateEditorDialogState extends State<_TemplateEditorDialog> {
  late MessageTemplateType _type =
      widget.existing?.type ?? MessageTemplateType.custom;
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _textController = TextEditingController(
    text: widget.existing?.text ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _save() {
    final String name = _nameController.text.trim();
    final String text = _textController.text.trim();
    if (name.isEmpty || text.isEmpty) {
      setState(() => _error = 'Enter both template name and message text.');
      return;
    }
    Navigator.of(context).pop(
      _TemplateEditResult(type: _type, name: name, text: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add template' : 'Edit template'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: EniRemSpacing.xs,
              runSpacing: EniRemSpacing.xs,
              children: MessageTemplateType.values.map((MessageTemplateType t) {
                return EniRemFilterChip(
                  label: t.label,
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                );
              }).toList(),
            ),
            const SizedBox(height: EniRemSpacing.md),
            EniRemTextField(
              label: 'Template name',
              controller: _nameController,
              hintText: 'e.g. Order ready',
            ),
            const SizedBox(height: EniRemSpacing.md),
            EniRemTextField(
              label: 'Message text',
              controller: _textController,
              maxLines: 4,
              hintText: 'Hi {name}, your {item} is ready. Balance: {balance}.',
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
      ),
      actions: <Widget>[
        if (widget.existing != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(
              const _TemplateEditResult(delete: true),
            ),
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
