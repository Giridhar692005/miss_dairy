import 'dart:convert';
import 'package:http/http.dart' as http;
import 'server_wake_service.dart';
class ParsedItem {
  String title;
  String date; // "YYYY-MM-DD", or "" for a reminder with no date
  String time; // "HH:MM" or ""
  String kind; // "task" or "reminder"

  ParsedItem({
    required this.title,
    required this.date,
    required this.time,
    required this.kind,
  });
}

class TaskAiService {
 static const String parseUrl =
    '${ServerWakeService.baseUrl}/parse-tasks';

  Future<List<ParsedItem>> parse({
    required String text,
    required String today,
    required String defaultDate,
  }) async {
    http.Response response = await http
        .post(
          Uri.parse(parseUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'text': text,
            'today': today,
            'default_date': defaultDate,
          }),
        )
        .timeout(const Duration(seconds: 90));

    Map<String, dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));

    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Could not understand the plan.');
    }

    List<dynamic> rawItems = data['items'] as List<dynamic>;
    List<ParsedItem> items = [];
    for (int i = 0; i < rawItems.length; i++) {
      Map<String, dynamic> raw = rawItems[i] as Map<String, dynamic>;
      items.add(
        ParsedItem(
          title: raw['title'] as String,
          date: raw['date'] as String,
          time: raw['time'] as String,
          kind: raw['kind'] as String,
        ),
      );
    }
    return items;
  }
}