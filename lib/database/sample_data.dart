import 'package:intl/intl.dart';
import '../models/diary_entry.dart';
import 'diary_database.dart';

String formatDate(DateTime day) {
  return DateFormat('yyyy-MM-dd').format(day);
}

Future<void> insertSampleData(DiaryDatabase db) async {
  // Only insert if the database is empty, so we never duplicate
  List<String> existingDates = await db.getAllDates();
  if (existingDates.isNotEmpty) {
    return;
  }

  List<int> daysAgo = [0, 1, 2, 4, 7];

  List<String> transcripts = [
    'Today I worked on my Flutter app and finally got it running on my phone.',
    'Had a long lecture day, then played football in the evening.',
    'आज मैंने दोस्तों के साथ चाय पी और DSA के कुछ सवाल हल किए।',
    'Studied for the exam the whole day, felt a bit tired.',
    'आज हॉस्टल में सब लोग मिलकर खाना खाने गए, बहुत मज़ा आया।',
  ];

  List<String> summaries = [
    'Got the Flutter app running on the phone.',
    'Busy lectures, football in the evening.',
    'Chai with friends and solved some DSA problems.',
    'A tiring day of exam study.',
    'Fun group dinner with hostel friends.',
  ];

  List<String> languages = ['en', 'en', 'hi', 'en', 'hi'];

  for (int i = 0; i < daysAgo.length; i++) {
    DateTime day = DateTime.now().subtract(Duration(days: daysAgo[i]));
    String now = DateTime.now().toIso8601String();

    DiaryEntry entry = DiaryEntry(
      date: formatDate(day),
      transcript: transcripts[i],
      summary: summaries[i],
      language: languages[i],
      createdAt: now,
      updatedAt: now,
    );

    await db.saveEntry(entry);
  }
}