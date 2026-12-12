class ReminderItem {
  int? id;
  String title;
  String date; // "YYYY-MM-DD" or "" when there is no date
  String time; // "HH:MM" or ""
  bool isDone;
  String createdAt;

  ReminderItem({
    this.id,
    required this.title,
    this.date = '',
    this.time = '',
    this.isDone = false,
    required this.createdAt,
  });

  static ReminderItem fromMap(Map<String, dynamic> map) {
    return ReminderItem(
      id: map['id'],
      title: map['title'],
      date: map['date'],
      time: map['time'],
      isDone: map['is_done'] == 1,
      createdAt: map['created_at'],
    );
  }
}