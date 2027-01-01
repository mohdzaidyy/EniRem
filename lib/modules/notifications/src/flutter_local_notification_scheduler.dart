import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'local_notification_scheduler.dart';
import 'notification_models.dart';

/// Real Android/device [LocalNotificationScheduler] backed by
/// `flutter_local_notifications` and persisted to disk via
/// [FileLocalNotificationScheduler] so reminders survive restarts.
class FlutterLocalNotificationScheduler implements LocalNotificationScheduler {
  FlutterLocalNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    FileLocalNotificationScheduler? persistence,
    this.timeZoneName = 'Asia/Kolkata',
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _persistence = persistence ?? FileLocalNotificationScheduler();

  static const String channelId = 'enirem_daily_reminders';
  static const String channelName = 'Delivery reminders';
  static const String channelDescription =
      'Daily tailoring delivery and overdue item reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  final FileLocalNotificationScheduler _persistence;
  final String timeZoneName;
  bool _initialized = false;

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const InitializationSettings initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  /// Requests Android 13+ notification permission and exact-alarm permission.
  Future<bool> requestPermission() async {
    await ensureInitialized();
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    final bool granted =
        await android.requestNotificationsPermission() ?? false;
    await android.requestExactAlarmsPermission();
    return granted;
  }

  /// Checks whether Android notifications are currently enabled.
  Future<bool> areNotificationsEnabled() async {
    await ensureInitialized();
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    return await android.areNotificationsEnabled() ?? true;
  }

  NotificationDetails _details() => const NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  @override
  Future<List<ScheduledReminder>> pendingReminders() =>
      _persistence.pendingReminders();

  @override
  Future<void> replaceAll(List<ScheduledReminder> reminders) async {
    await _persistence.replaceAll(reminders);
    if (kIsWeb) return;
    await ensureInitialized();
    await _plugin.cancelAll();

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    for (int i = 0; i < reminders.length; i++) {
      final ScheduledReminder r = reminders[i];
      final int id = 1000 + i;
      final tz.TZDateTime target = tz.TZDateTime.from(r.scheduledAt, tz.local);

      if (target.isAfter(now)) {
        await _plugin.zonedSchedule(
          id: id,
          title: r.title,
          body: r.body,
          scheduledDate: target,
          notificationDetails: _details(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } else {
        // Already past today's reminder time: schedule for tomorrow at same time
        // and show immediately if due today/overdue? Schedule next occurrence so
        // it arrives reliably with app closed.
        final tz.TZDateTime next = target.add(const Duration(days: 1));
        await _plugin.zonedSchedule(
          id: id,
          title: r.title,
          body: r.body,
          scheduledDate: next,
          notificationDetails: _details(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }

  /// Schedules a one-off reminder [delay] from now (used for device verification).
  Future<void> scheduleTestNotification({
    Duration delay = const Duration(seconds: 5),
    String title = 'EniRem test reminder',
    String body = 'Daily delivery reminders are working.',
  }) async {
    await ensureInitialized();
    final tz.TZDateTime when = tz.TZDateTime.now(tz.local).add(delay);
    await _plugin.zonedSchedule(
      id: 9999,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
