class TaskStatus {
  static const String pending = 'pending';
  static const String done = 'done';
  static const String partial = 'partial';
  static const String notDone = 'not_done';
}

class TaskItem {
  int? id;
  String date; // "2026-12-11"
  String title; // exactly as the user typed or said it
  String time; // "05:00" (24 hour), empty if no time was mentioned
  String status;
  String note; // only used for partly done
  int sortOrder;
  String createdAt;

  TaskItem({
    this.id,
    required this.date,
    required this.title,
    this.time = '',
    this.status = TaskStatus.pending,
    this.note = '',
    this.sortOrder = 0,
    required this.createdAt,
  });

  static TaskItem fromMap(Map<String, dynamic> map) {
    return TaskItem(
      id: map['id'],
      date: map['date'],
      title: map['title'],
      time: map['time'],
      status: map['status'],
      note: map['note'],
      sortOrder: map['sort_order'],
      createdAt: map['created_at'],
    );
  }
}

// Completion summary for one day, used by the calendar
class DayStat {
  int total;
  double score; // done = 1, partly = 0.5, everything else = 0

  DayStat({required this.total, required this.score});

  double get percent {
    if (total == 0) {
      return 0;
    }
    return score / total;
  }
}