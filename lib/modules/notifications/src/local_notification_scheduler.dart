import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'notification_models.dart';

/// In-memory [LocalNotificationScheduler] for unit and widget tests.
class InMemoryLocalNotificationScheduler implements LocalNotificationScheduler {
  List<ScheduledReminder> _reminders = <ScheduledReminder>[];

  @override
  Future<List<ScheduledReminder>> pendingReminders() async =>
      List<ScheduledReminder>.unmodifiable(_reminders);

  @override
  Future<void> replaceAll(List<ScheduledReminder> reminders) async {
    _reminders = List<ScheduledReminder>.of(reminders);
  }
}

/// File-backed [LocalNotificationScheduler] that persists scheduled reminders
/// to disk so they survive app restarts (`T19`).
class FileLocalNotificationScheduler implements LocalNotificationScheduler {
  FileLocalNotificationScheduler({Future<Directory> Function()? directoryProvider})
    : _directoryProvider =
          directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryProvider;

  Future<File> _file() async {
    final Directory dir = await _directoryProvider();
    return File('${dir.path}${Platform.pathSeparator}scheduled_reminders.json');
  }

  @override
  Future<List<ScheduledReminder>> pendingReminders() async {
    final File file = await _file();
    if (!await file.exists()) return const <ScheduledReminder>[];
    final String raw = await file.readAsString();
    if (raw.trim().isEmpty) return const <ScheduledReminder>[];
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(
          (Map<String, dynamic> m) =>
              ScheduledReminder.fromMap(m.cast<String, Object?>()),
        )
        .toList();
  }

  @override
  Future<void> replaceAll(List<ScheduledReminder> reminders) async {
    final File file = await _file();
    await file.parent.create(recursive: true);
    final List<Map<String, Object?>> encoded =
        reminders.map((ScheduledReminder r) => r.toMap()).toList();
    await file.writeAsString(jsonEncode(encoded), flush: true);
  }
}
