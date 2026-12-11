import 'dart:convert';
import 'package:http/http.dart' as http;

class DiaryGenerationService {
  static const String processUrl =
      'http://127.0.0.1:5000/process-diary';

  static const String diaryUrl =
      'http://127.0.0.1:5000/generate-diary';

  Future<Map<String, String>> processDiary({
    required String transcript,
    required String language,
  }) async {
    if (transcript.trim().isEmpty) {
      throw Exception('Transcript cannot be empty.');
    }

    final response = await http
        .post(
          Uri.parse(processUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'transcript': transcript,
            'language': language,
          }),
        )
        .timeout(const Duration(seconds: 180));

    final data = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Diary processing failed.');
    }

    final formattedTranscript = data['transcript'];
    final diaryEntry = data['diary_entry'];

    if (formattedTranscript is! String ||
        diaryEntry is! String ||
        formattedTranscript.trim().isEmpty ||
        diaryEntry.trim().isEmpty) {
      throw Exception('Gemini returned incomplete data.');
    }

    return {
      'transcript': formattedTranscript.trim(),
      'diary_entry': diaryEntry.trim(),
    };
  }

  // Retained temporarily for existing date_screen.dart calls.
  Future<String> generateDiaryEntry({
    required String transcript,
    String language = 'english',
  }) async {
    final response = await http
        .post(
          Uri.parse(diaryUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'transcript': transcript,
            'language': language,
          }),
        )
        .timeout(const Duration(seconds: 120));

    final data = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Diary generation failed.');
    }

    return data['diary_entry'];
  }
}