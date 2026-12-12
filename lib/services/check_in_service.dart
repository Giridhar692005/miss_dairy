import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/task_database.dart';
import '../models/task_item.dart';
import 'package:flutter/foundation.dart';

class CheckInTarget {
  String date;
  int pendingCount;

  CheckInTarget({required this.date, required this.pendingCount});
}

class CheckInService {
  // Today's check-in starts at this hour (24 hour clock)
  static const int checkInHour = 20;

  // Also look this many days back for unanswered tasks
  static const int daysBack = 3;

  static const String _dismissedKey = 'checkin_dismissed_dates';

  TaskDatabase taskDb = TaskDatabase();

  String _format(DateTime day) {
    return DateFormat('yyyy-MM-dd').format(day);
  }

  Future<bool> _isDismissed(String date) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> dismissed = prefs.getStringList(_dismissedKey) ?? [];
    return dismissed.contains(date);
  }

  Future<void> dismiss(String date) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> dismissed = List<String>.from(
      prefs.getStringList(_dismissedKey) ?? [],
    );
    if (!dismissed.contains(date)) {
      dismissed.add(date);
    }
    while (dismissed.length > 20) {
      dismissed.removeAt(0);
    }
    await prefs.setStringList(_dismissedKey, dismissed);
  }

  // Returns the most recent day that still needs a check-in, or null
    // Returns the most recent day that still needs a check-in, or null
  Future<CheckInTarget?> findTarget() async {
    DateTime now = DateTime.now();

    for (int back = 0; back <= daysBack; back++) {
      DateTime day = now.subtract(Duration(days: back));
      String date = _format(day);

      // Today only counts after the check-in hour
      if (back == 0 && now.hour < checkInHour) {
        debugPrint('CHECKIN: $date skipped, before $checkInHour:00');
        continue;
      }

      if (await _isDismissed(date)) {
        debugPrint('CHECKIN: $date skipped, dismissed');
        continue;
      }

      List<TaskItem> pending = await taskDb.getPendingTasks(date);
      if (pending.isEmpty) {
        debugPrint('CHECKIN: $date skipped, no pending tasks');
        continue;
      }

      // Planning the next day after the check-in hour clears the message
      String nextDate = _format(day.add(const Duration(days: 1)));
      String hourText = checkInHour.toString().padLeft(2, '0');
      String since = '${date}T$hourText:00:00';
      bool planned = await taskDb.hasTasksCreatedSince(nextDate, since);
      if (planned) {
        debugPrint('CHECKIN: $date skipped, tasks for $nextDate were added since $since');
        continue;
      }

      debugPrint('CHECKIN: showing banner for $date, ${pending.length} pending');
      return CheckInTarget(date: date, pendingCount: pending.length);
    }

    debugPrint('CHECKIN: nothing to show');
    return null;
  }
}