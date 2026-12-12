import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../database/task_database.dart';
import '../models/task_item.dart';
import 'check_in_service.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const int _checkInBaseId = 100;
  static const int _reminderBaseId = 1000;
  static const String _askedExactKey = 'asked_exact_alarm';

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'miss_diary_main',
      'Miss Diary',
      channelDescription: 'Check-ins and reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  // Call once, before runApp
  static Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      TimezoneInfo timeZoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneInfo.identifier));

      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const InitializationSettings settings =
          InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: settings);

      AndroidFlutterLocalNotificationsPlugin? android = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();

      _ready = true;
    } catch (e) {
      debugPrint('Notification setup failed: $e');
    }
  }

  // ---------- Helpers ----------

  static tz.TZDateTime _at(String date, int hour, int minute) {
    DateTime day = DateTime.parse(date);
    return tz.TZDateTime(tz.local, day.year, day.month, day.day, hour, minute);
  }

  static AndroidFlutterLocalNotificationsPlugin? _android() {
    return _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
  }

  // Exact time if Android allows it, otherwise "around" that time
  static Future<AndroidScheduleMode> _reminderMode() async {
    bool? canExact = await _android()?.canScheduleExactNotifications();
    if (canExact == true) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  // Opens the system "Alarms & reminders" screen once, so reminders can be exact
  static Future<void> _askExactOnce() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool asked = prefs.getBool(_askedExactKey) ?? false;
    if (asked) return;

    bool? canExact = await _android()?.canScheduleExactNotifications();
    if (canExact == true) return;

    await prefs.setBool(_askedExactKey, true);
    await _android()?.requestExactAlarmsPermission();
  }

  // ---------- Reminders ----------

  // A reminder with a date and time fires then. A date only fires at 9 am.
  // A time only means today. No date and no time means no notification.
  static Future<void> scheduleReminder({
    required int reminderId,
    required String title,
    required String date,
    required String time,
  }) async {
    if (!_ready) return;

    try {
      int id = _reminderBaseId + reminderId;
      await _plugin.cancel(id: id);

      String useDate = date;
      if (useDate.isEmpty) {
        if (time.isEmpty) return;
        useDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
      }

      int hour = 9;
      int minute = 0;
      if (time.isNotEmpty) {
        List<String> parts = time.split(':');
        hour = int.parse(parts[0]);
        minute = int.parse(parts[1]);
      }

      tz.TZDateTime when = _at(useDate, hour, minute);
      if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;

      await _askExactOnce();
      AndroidScheduleMode mode = await _reminderMode();

      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: mode,
        title: 'Reminder',
        body: title,
      );
    } catch (e) {
      debugPrint('Schedule reminder failed: $e');
    }
  }

  static Future<void> cancelReminder(int reminderId) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _reminderBaseId + reminderId);
    } catch (e) {
      debugPrint('Cancel reminder failed: $e');
    }
  }

  // ---------- Check-in ----------

  // Schedules the check-in message for today and the next 3 days, but only for
  // days that have tasks without an answer. Call it whenever tasks change.
  static Future<void> refreshCheckIn() async {
    if (!_ready) return;

    try {
      TaskDatabase taskDb = TaskDatabase();
      DateTime now = DateTime.now();

      for (int offset = 0; offset <= 3; offset++) {
        int id = _checkInBaseId + offset;
        await _plugin.cancel(id: id);

        DateTime day = now.add(Duration(days: offset));
        String date = DateFormat('yyyy-MM-dd').format(day);

        tz.TZDateTime when = _at(date, CheckInService.checkInHour, 0);
        if (!when.isAfter(tz.TZDateTime.now(tz.local))) continue;

        List<TaskItem> pending = await taskDb.getPendingTasks(date);
        if (pending.isEmpty) continue;

        String dayWord = 'today';
        if (offset == 1) {
          dayWord = 'tomorrow';
        } else if (offset > 1) {
          dayWord = DateFormat('EEEE').format(day);
        }

        await _plugin.zonedSchedule(
          id: id,
          scheduledDate: when,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'What about your tasks?',
          body: 'Your tasks for $dayWord are still open. Tap to check in.',
        );
      }
    } catch (e) {
      debugPrint('Check-in scheduling failed: $e');
    }
  }

  // ---------- Test ----------

  // Shows one notification now and schedules another in 10 seconds
  static Future<void> test() async {
    if (!_ready) {
      debugPrint('Notifications are not ready');
      return;
    }

    try {
      await _plugin.show(
        id: 998,
        title: 'Miss Diary test',
        body: 'If you can read this, notifications work.',
        notificationDetails: _details,
      );

      AndroidScheduleMode mode = await _reminderMode();
      await _plugin.zonedSchedule(
        id: 999,
        scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10)),
        notificationDetails: _details,
        androidScheduleMode: mode,
        title: 'Scheduled test',
        body: 'This one was scheduled 10 seconds ago.',
      );
    } catch (e) {
      debugPrint('Test notification failed: $e');
    }
  }
}