import 'dart:convert';
import 'package:http/http.dart' as http;

class TranscriptionResult {
  String text;
  String language;

  TranscriptionResult({required this.text, required this.language});
}

class TranscriptionService {
    static const String serverUrl = 'https://miss-dairy-backend.onrender.com/transcribe';

  Future<TranscriptionResult> transcribe(String audioPath) async {
    http.MultipartRequest request = http.MultipartRequest(
      'POST',
      Uri.parse(serverUrl),
    );
    request.files.add(await http.MultipartFile.fromPath('audio', audioPath));

    http.StreamedResponse streamed = await request.send().timeout(
      const Duration(seconds: 120),
    );
    String body = await streamed.stream.bytesToString();

    if (streamed.statusCode != 200) {
      throw Exception('Server error ${streamed.statusCode}: $body');
    }

    Map<String, dynamic> data = jsonDecode(body);
    return TranscriptionResult(
      text: data['text'],
      language: data['language'],
    );
  }
}