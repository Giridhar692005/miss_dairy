import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import '../models/task_item.dart';
import '../utils/time_parser.dart';
import 'diary_database.dart';

class TaskDatabase {
  // Reuses the same database connection as the diary
  Future<Database> get _db async {
    DiaryDatabase diaryDb = DiaryDatabase();
    return await diaryDb.database;
  }

  Future<void> addTask(String date, String title) async {
    Database db = await _db;
    await _insertRaw(
      db,
      date,
      title,
      TaskStatus.pending,
      '',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> _insertRaw(
    Database db,
    String date,
    String title,
    String status,
    String note,
    int sortOrder,
  ) async {
    await db.insert('tasks', {
      'date': date,
      'title': title,
      'time': extractTime(title),
      'status': status,
      'note': note,
      'sort_order': sortOrder,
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

  // TEMPORARY: fills the last 6 days plus today and tomorrow so the calendar
  // has something to show. Delete this method and its call in main.dart when done testing.
  Future<void> insertSampleTasksIfEmpty() async {
    Database db = await _db;
    List<Map<String, dynamic>> existing = await db.query('tasks', limit: 1);
    if (existing.isNotEmpty) {
      return;
    }

    const String d = TaskStatus.done;
    const String p = TaskStatus.partial;
    const String n = TaskStatus.notDone;

    List<String> titles = [
      'Walk at 5 am',
      'DSA problems',
      'Gym at 6 pm',
      'Call home',
      'Read 20 pages',
    ];

    List<List<String>> patterns = [
      [d, d, d, d, d],
      [d, d, p, d, n],
      [d, n, n, p, d],
      [n, n, d, n, n],
      [d, d, d, p, d],
      [p, d, d, d, n],
    ];

    for (int offset = 1; offset <= patterns.length; offset++) {
      DateTime day = DateTime.now().subtract(Duration(days: offset));
      String date = DateFormat('yyyy-MM-dd').format(day);
      for (int i = 0; i < titles.length; i++) {
        String status = patterns[offset - 1][i];
        String note = '';
        if (status == p) {
          note = 'About half done';
        }
        await _insertRaw(db, date, titles[i], status, note, i);
      }
    }

    String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await _insertRaw(db, today, 'Walk at 5 am', d, '', 0);
    await _insertRaw(db, today, 'DSA problems', TaskStatus.pending, '', 1);
    await _insertRaw(db, today, 'Gym at 6 pm', TaskStatus.pending, '', 2);
    await _insertRaw(db, today, 'Call home', TaskStatus.pending, '', 3);

    String tomorrow = DateFormat('yyyy-MM-dd').format(
      DateTime.now().add(const Duration(days: 1)),
    );
    await _insertRaw(db, tomorrow, 'Walk at 5 am', TaskStatus.pending, '', 0);
    await _insertRaw(db, tomorrow, 'Lab report', TaskStatus.pending, '', 1);
    await _insertRaw(db, tomorrow, 'Gym at 6 pm', TaskStatus.pending, '', 2);
  }
}