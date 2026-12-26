import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One scheduled reminder: shown every week on [weekday] (1 = Monday) at
/// [hour]:[minute] local time.
class WeeklyReminder {
  final int id;
  final int weekday;
  final int hour;
  final int minute;
  final String title;
  final String body;
  const WeeklyReminder(
      this.id, this.weekday, this.hour, this.minute, this.title, this.body);
}

/// A reminder shown once, at [at] local time.
class DatedReminder {
  final int id;
  final DateTime at;
  final String title;
  final String body;
  const DatedReminder(this.id, this.at, this.title, this.body);
}

/// Local reminders (Android and iOS; nothing on web or desktop).
class ReminderService {
  ReminderService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// The last scheduling error, if any (shown to the user as a short note).
  static Object? lastError;

  /// Daily revision reminders use ids 101..114: one single reminder for each
  /// of the next 14 days, rebuilt every time the app opens or a revision
  /// ends. So a day whose revision is already done gets no reminder.
  /// The Friday Al-Kahf reminder (weekly) uses 200.
  static const int dailyBase = 100;
  static const int dailyDays = 14;
  static const int fridayId = 200;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> init() async {
    if (!isSupported) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_taahad'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ));
      _ready = true;
    } catch (e) {
      debugPrint('Reminder init failed: $e');
    }
  }

  /// Asks the system for permission. Returns true if reminders can be shown.
  static Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      return await _requestPermission()
          .timeout(const Duration(seconds: 30), onTimeout: () => false);
    } catch (e) {
      debugPrint('Permission request failed: $e');
      return false;
    }
  }

  static Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(
            alert: true, badge: true, sound: true) ??
        false;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      // A new channel: Android never raises the importance of an old one.
      'reminders',
      'التذكيرات',
      channelDescription: 'المراجعة اليومية وسورة الكهف وقبل الصلاة',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFF004D40),
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(),
  );

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      defaultTargetPlatform == TargetPlatform.android
          ? _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          : null;

  /// Whether the phone lets the app show notifications at all.
  static Future<bool> allowed() async {
    if (!_ready) return false;
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Whether reminders can come on the minute (Android 12 and later ask).
  static Future<bool> exact() async {
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> askExact() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Exact alarms: $e');
    }
  }

  static Future<AndroidScheduleMode> _mode() async => await exact()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// The app's page in the phone's own notification settings.
  static Future<void> openSettings() async {
    try {
      await const MethodChannel('taahad/widget')
          .invokeMethod('notificationSettings');
    } catch (e) {
      debugPrint('Notification settings: $e');
    }
  }

  /// One notification straight away, so the user can see that they work.
  static Future<bool> test(String title, String body) async {
    if (!await requestPermission()) return false;
    try {
      await _plugin.show(999, title, body, _details);
      return true;
    } catch (e) {
      lastError = e;
      return false;
    }
  }

  /// How many reminders the phone is holding.
  static Future<int> pending() async {
    try {
      return (await _plugin.pendingNotificationRequests()).length;
    } catch (_) {
      return 0;
    }
  }

  /// Replaces every reminder whose id is in [ids] with [reminders].
  static Future<void> replace(
      Iterable<int> ids, List<WeeklyReminder> reminders) async {
    if (!_ready) return;
    for (final id in ids) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
    final mode = await _mode();
    lastError = null;
    for (final r in reminders) {
      try {
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        r.body,
        _nextWeekly(r.weekday, r.hour, r.minute),
        _details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      } catch (e) {
        debugPrint('Could not schedule reminder ${r.id}: $e');
        lastError = e;
      }
    }
  }

  /// Next local occurrence, expressed in UTC so no time-zone name is needed.
  static tz.TZDateTime _nextWeekly(int weekday, int hour, int minute) {
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, hour, minute);
    while (next.weekday != weekday || !next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }
    return tz.TZDateTime.from(next.toUtc(), tz.UTC);
  }

  static Iterable<int> get dailyIds =>
      [for (var d = 1; d <= 7; d++) dailyBase + d, // old weekly ids (v1.2)
       for (var d = 8; d <= dailyDays; d++) dailyBase + d];

  /// What was set in this run, by id; null = known to be cancelled.
  static final _set = <int, Object?>{};

  /// Replaces every reminder whose id is in [ids] with one-off reminders.
  /// Those already set the same way in this run are left alone: setting all
  /// of them again after every exercise kept the phone busy for nothing.
  static Future<void> replaceOnce(
      Iterable<int> ids, List<DatedReminder> reminders) async {
    if (!_ready) return;
    final now = DateTime.now();
    final mode = await _mode();
    final want = {
      for (final r in reminders)
        if (r.at.isAfter(now)) r.id: (r.at, r.title, r.body, mode)
    };
    for (final id in ids) {
      if (_set.containsKey(id) && _set[id] == want[id]) continue;
      try {
        await _plugin.cancel(id);
        _set[id] = null;
      } catch (_) {
        _set.remove(id);
      }
    }
    lastError = null;
    for (final r in reminders) {
      if (want[r.id] == null || _set[r.id] == want[r.id]) continue;
      try {
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        r.body,
        tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
        _details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      _set[r.id] = want[r.id];
      } catch (e) {
        debugPrint('Could not schedule reminder ${r.id}: $e');
        lastError = e;
      }
    }
  }
}
