import 'package:flutter/material.dart';
import 'database/diary_database.dart';
import 'database/sample_data.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  DiaryDatabase db = DiaryDatabase();
  await insertSampleData(db);

  runApp(const MissDiaryApp());
}

class MissDiaryApp extends StatelessWidget {
  const MissDiaryApp({super.key});

  @override
  Widget _wrapWithLock(BuildContext context, Widget? child) {
    return LockGate(child: child!);
  }
  Widget build(BuildContext context) {
        return MaterialApp(
      title: 'Miss Diary',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: const HomeScreen(),
    );
  }
}