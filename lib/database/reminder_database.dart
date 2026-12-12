import 'package:sqflite/sqflite.dart';
import '../models/reminder_item.dart';
import 'diary_database.dart';

class ReminderDatabase {
  static bool _tableChecked = false;

  // Reuses the diary's database connection and creates the table if it is missing
  Future<Database> get _db async {
    DiaryDatabase diaryDb = DiaryDatabase();
    Database db = await diaryDb.database;
    if (!_tableChecked) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS reminders (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          date TEXT NOT NULL DEFAULT '',
          time TEXT NOT NULL DEFAULT '',
          is_done INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        )
      ''');
      _tableChecked = true;
    }
    return db;
  }

  Future<int> addReminder(String title, String date, String time) async {
    Database db = await _db;
    return await db.insert('reminders', {
      'title': title,
      'date': date,
      'time': time,
      'is_done': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // Open reminders first, soonest date first, undated last, finished ones at the bottom
  Future<List<ReminderItem>> getAll() async {
    Database db = await _db;
    List<Map<String, dynamic>> rows = await db.query(
      'reminders',
      orderBy: "is_done ASC, (date = '') ASC, date ASC, time ASC, id DESC",
    );

    List<ReminderItem> items = [];
    for (int i = 0; i < rows.length; i++) {
      items.add(ReminderItem.fromMap(rows[i]));
    }
    return items;
  }

  Future<void> setDone(int id, bool done) async {
    Database db = await _db;
    int value = 0;
    if (done) {
      value = 1;
    }
    await db.update(
      'reminders',
      {'is_done': value},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteReminder(int id) async {
    Database db = await _db;
    await db.delete('reminders', where: 'id = ?', whereArgs: [id]);
  }
}