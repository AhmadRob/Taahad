import 'package:flutter/foundation.dart';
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
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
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
      'revision',
      'Revision reminders',
      channelDescription: 'Daily revision and Friday Al-Kahf reminders',
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// Replaces every reminder whose id is in [ids] with [reminders].
  static Future<void> replace(
      Iterable<int> ids, List<WeeklyReminder> reminders) async {
    if (!_ready) return;
    for (final id in ids) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
    for (final r in reminders) {
      try {
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        r.body,
        _nextWeekly(r.weekday, r.hour, r.minute),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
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

  /// Replaces every reminder whose id is in [ids] with one-off reminders.
  static Future<void> replaceOnce(
      Iterable<int> ids, List<DatedReminder> reminders) async {
    if (!_ready) return;
    for (final id in ids) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
    final now = DateTime.now();
    for (final r in reminders) {
      if (!r.at.isAfter(now)) continue;
      try {
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        r.body,
        tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      } catch (e) {
        debugPrint('Could not schedule reminder ${r.id}: $e');
        lastError = e;
      }
    }
  }
}
