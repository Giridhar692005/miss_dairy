import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/diary_entry.dart';

class DiaryDatabase {
  static Database? _database;

  // Opens the database the first time, then reuses the same connection
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    String folder = await getDatabasesPath();
    String dbPath = join(folder, 'miss_diary.db');

    return await openDatabase(
      dbPath,
      version: 3,
      onCreate: _createTables,
      onUpgrade: _onUpgrade,
    );
  }

  // Runs when the database is created for the first time
  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL UNIQUE,
        transcript TEXT NOT NULL,
        diary_entry TEXT NOT NULL DEFAULT '',
        summary TEXT NOT NULL,
        language TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _createTasksTable(db);
  }

  // Upgrades existing databases without deleting their data
  Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('''
        ALTER TABLE entries
        ADD COLUMN diary_entry TEXT NOT NULL DEFAULT ''
      ''');
    }
    if (oldVersion < 3) {
      await _createTasksTable(db);
    }
  }

  // Insert if that date has no entry, otherwise update the existing one
  Future<void> saveEntry(DiaryEntry entry) async {
    Database db = await database;
    DiaryEntry? existing = await getEntryByDate(entry.date);

    if (existing == null) {
      await db.insert('entries', entry.toMap());
    } else {
      entry.id = existing.id;
      entry.createdAt = existing.createdAt;

      await db.update(
        'entries',
        entry.toMap(),
        where: 'date = ?',
        whereArgs: [entry.date],
      );
    }
  }

  // Returns the entry for one date, or null if there isn't one
  Future<DiaryEntry?> getEntryByDate(String date) async {
    Database db = await database;

    List<Map<String, dynamic>> rows = await db.query(
      'entries',
      where: 'date = ?',
      whereArgs: [date],
    );

    if (rows.isEmpty) {
      return null;
    }

    return DiaryEntry.fromMap(rows.first);
  }

  // Returns every date that has an entry (for the calendar dots)
  Future<List<String>> getAllDates() async {
    Database db = await database;

    List<Map<String, dynamic>> rows = await db.query(
      'entries',
      columns: ['date'],
    );

    List<String> dates = [];

    for (int i = 0; i < rows.length; i++) {
      dates.add(rows[i]['date']);
    }

    return dates;
  }

  // Returns only completed diary pages, in chronological book order.
  Future<List<DiaryEntry>> getDiaryEntries() async {
    final db = await database;
    final rows = await db.query(
      'entries',
      where: "TRIM(diary_entry) != ''",
      orderBy: 'date ASC',
    );
    return rows.map((row) => DiaryEntry.fromMap(row)).toList();
  }

  Future<void> deleteEntry(String date) async {
    Database db = await database;

    await db.delete(
      'entries',
      where: 'date = ?',
      whereArgs: [date],
    );
  }
    // Finds every entry whose transcript or summary contains the text
  Future<List<DiaryEntry>> searchEntries(String query) async {
    Database db = await database;
    String pattern = '%$query%';

    List<Map<String, dynamic>> rows = await db.query(
      'entries',
      where: 'transcript LIKE ? OR summary LIKE ?',
      whereArgs: [pattern, pattern],
      orderBy: 'date DESC',
    );

    List<DiaryEntry> results = [];
    for (int i = 0; i < rows.length; i++) {
      results.add(DiaryEntry.fromMap(rows[i]));
    }
    return results;
  }
    Future<void> _createTasksTable(Database db) async {
    await db.execute('''
      CREATE TABLE tasks (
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
    await db.execute('CREATE INDEX idx_tasks_date ON tasks(date)');
  }
}