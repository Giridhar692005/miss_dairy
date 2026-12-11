import 'package:flutter/material.dart';
import 'database/diary_database.dart';
import 'database/sample_data.dart';
import 'database/task_database.dart';
import 'screens/planner_home_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  DiaryDatabase db = DiaryDatabase();
  await insertSampleData(db);

  // TEMPORARY: sample tasks so the calendar has something to show.
  // Delete these two lines (and insertSampleTasksIfEmpty) when you are done testing.
  TaskDatabase taskDb = TaskDatabase();
  await taskDb.insertSampleTasksIfEmpty();

  runApp(const MissDiaryApp());
}

class MissDiaryApp extends StatelessWidget {
  const MissDiaryApp({super.key});

  Widget _wrapWithLock(BuildContext context, Widget? child) {
    return LockGate(child: child!);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Miss Diary',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      builder: _wrapWithLock,
      home: const PlannerHomeScreen(),
    );
  }
}