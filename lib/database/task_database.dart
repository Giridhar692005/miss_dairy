import 'package:sqflite/sqflite.dart';
import '../models/task_item.dart';
import '../utils/time_parser.dart';
import 'diary_database.dart';

class TaskDatabase {
  static bool _tableChecked = false;

  // Reuses the diary's database connection and creates the table if it is missing
  Future<Database> get _db async {
    DiaryDatabase diaryDb = DiaryDatabase();
    Database db = await diaryDb.database;
    if (!_tableChecked) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS tasks (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          title TEXT NOT NULL,
          time TEXT NOT NULL DEFAULT '',
          status TEXT NOT NULL DEFAULT 'pending',
          note TEXT NOT NULL DEFAULT '',
          sort_order INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_tasks_date ON tasks(date)');
      _tableChecked = true;
    }
    return db;
  }

  // If no time is given, tries to find one inside the title ("Walk at 5 am")
  Future<int> addTask(String date, String title, {String time = ''}) async {
    Database db = await _db;

    String finalTime = time;
    if (finalTime.isEmpty) {
      finalTime = extractTime(title);
    }

    return await db.insert('tasks', {
      'date': date,
      'title': title,
      'time': finalTime,
      'status': TaskStatus.pending,
      'note': '',
      'sort_order': DateTime.now().millisecondsSinceEpoch,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // Tasks with a time come first (earliest first), then the rest in the order added
  Future<List<TaskItem>> getTasksForDate(String date) async {
    Database db = await _db;
    List<Map<String, dynamic>> rows = await db.query(
      'tasks',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: "(time = '') ASC, time ASC, sort_order ASC",
    );

    List<TaskItem> tasks = [];
    for (int i = 0; i < rows.length; i++) {
      tasks.add(TaskItem.fromMap(rows[i]));
    }
    return tasks;
  }

  Future<void> updateStatus(int id, String status, String note) async {
    Database db = await _db;
    await db.update(
      'tasks',
      {'status': status, 'note': note},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteTask(int id) async {
    Database db = await _db;
    await db.delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  // Completion for every day that has tasks (used by the calendar)
  Future<Map<String, DayStat>> getDayStats() async {
    Database db = await _db;
    List<Map<String, dynamic>> rows = await db.rawQuery('''
      SELECT date, COUNT(*) AS total,
        SUM(CASE status WHEN 'done' THEN 1.0 WHEN 'partial' THEN 0.5 ELSE 0.0 END) AS score
      FROM tasks
      GROUP BY date
    ''');

    Map<String, DayStat> stats = {};
    for (int i = 0; i < rows.length; i++) {
      String date = rows[i]['date'];
      int total = rows[i]['total'];
      double score = (rows[i]['score'] as num).toDouble();
      stats[date] = DayStat(total: total, score: score);
    }
    return stats;
  }
    Future<List<TaskItem>> getPendingTasks(String date) async {
    Database db = await _db;
    List<Map<String, dynamic>> rows = await db.query(
      'tasks',
      where: 'date = ? AND status = ?',
      whereArgs: [date, TaskStatus.pending],
      orderBy: "(time = '') ASC, time ASC, sort_order ASC",
    );

    List<TaskItem> tasks = [];
    for (int i = 0; i < rows.length; i++) {
      tasks.add(TaskItem.fromMap(rows[i]));
    }
    return tasks;
  }

  // True if a task for [date] was added at or after [sinceIso] (an ISO time string)
  Future<bool> hasTasksCreatedSince(String date, String sinceIso) async {
    Database db = await _db;
    List<Map<String, dynamic>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM tasks WHERE date = ? AND created_at >= ?',
      [date, sinceIso],
    );
    int count = rows.first['c'] as int;
    return count > 0;
  }
}