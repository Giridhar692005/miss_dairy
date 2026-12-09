import 'package:material_ui/material_ui.dart';
import 'database/diary_database.dart';
import 'database/sample_data.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  DiaryDatabase db = DiaryDatabase();
  await insertSampleData(db);

  runApp(const MissDiaryApp());
}

class MissDiaryApp extends StatelessWidget {
  const MissDiaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Miss Diary',
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}