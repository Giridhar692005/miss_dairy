String _formatTime(int hour, int minute) {
  String h = hour.toString().padLeft(2, '0');
  String m = minute.toString().padLeft(2, '0');
  return '$h:$m';
}

// Finds a time inside the task text: "walk at 5 am", "gym 6:30pm", "call at 17:45".
// Returns "HH:MM" (24 hour) or an empty string if there is no time.
String extractTime(String text) {
  RegExp amPm = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b', caseSensitive: false);
  Match? match = amPm.firstMatch(text);

  if (match != null) {
    int hour = int.parse(match.group(1)!);
    int minute = 0;
    if (match.group(2) != null) {
      minute = int.parse(match.group(2)!);
    }
    String period = match.group(3)!.toLowerCase();

    if (hour < 1 || hour > 12 || minute > 59) {
      return '';
    }
    if (period == 'pm' && hour != 12) {
      hour = hour + 12;
    }
    if (period == 'am' && hour == 12) {
      hour = 0;
    }
    return _formatTime(hour, minute);
  }

  RegExp clock = RegExp(r'\b([01]?\d|2[0-3]):([0-5]\d)\b');
  match = clock.firstMatch(text);
  if (match != null) {
    return _formatTime(int.parse(match.group(1)!), int.parse(match.group(2)!));
  }

  return '';
}

// "17:00" -> "5:00 PM"
String formatTimeLabel(String time) {
  if (time.isEmpty) {
    return '';
  }
  List<String> parts = time.split(':');
  int hour = int.parse(parts[0]);
  int minute = int.parse(parts[1]);

  String period = 'AM';
  if (hour >= 12) {
    period = 'PM';
  }
  int shownHour = hour % 12;
  if (shownHour == 0) {
    shownHour = 12;
  }
  String m = minute.toString().padLeft(2, '0');
  return '$shownHour:$m $period';
}