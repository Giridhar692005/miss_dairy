import 'dart:convert';
import 'package:http/http.dart' as http;

class DiaryGenerationService {
  static const String serverUrl =
      'http://127.0.0.1:5000/generate-diary';

  Future<String> generateDiaryEntry({
    required String transcript,
    String language = 'english',
  }) async {
    if (transcript.trim().isEmpty) {
      throw Exception('Transcript cannot be empty.');
    }

    final response = await http
        .post(
          Uri.parse(serverUrl),
          headers: {
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'transcript': transcript,
            'language': language,
          }),
        )
        .timeout(const Duration(seconds: 120));

    final data = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(
        data['error'] ?? 'Failed to generate diary entry.',
      );
    }

    final diaryEntry = data['diary_entry'];

    if (diaryEntry is! String || diaryEntry.trim().isEmpty) {
      throw Exception('Gemini returned an empty diary entry.');
    }

    return diaryEntry.trim();
  }
}