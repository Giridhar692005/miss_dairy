import 'dart:convert';
import 'package:http/http.dart' as http;
import 'server_wake_service.dart';

class TranscriptionResult {
  String text;
  String language;

  TranscriptionResult({required this.text, required this.language});
}

class TranscriptionService {
    static const String serverUrl =
    '${ServerWakeService.baseUrl}/transcribe';

  Future<TranscriptionResult> transcribe(String audioPath) async {
    http.MultipartRequest request = http.MultipartRequest(
      'POST',
      Uri.parse(serverUrl),
    );
    request.files.add(await http.MultipartFile.fromPath('audio', audioPath));

    http.StreamedResponse streamed = await request.send().timeout(
      const Duration(seconds: 120),
    );
    String body = await streamed.stream
      .timeout(const Duration(seconds: 180))
      .transform(utf8.decoder)
      .join();

    if (streamed.statusCode != 200) {
      throw Exception('Server error ${streamed.statusCode}: $body');
    }

   Map<String, dynamic> data = jsonDecode(body);

final text = data['text'];
final language = data['language'];

if (text is! String || language is! String || text.trim().isEmpty) {
  throw Exception('Invalid transcription response from server.');
}

return TranscriptionResult(
  text: text.trim(),
  language: language,
);
  }
}