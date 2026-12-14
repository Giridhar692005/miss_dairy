import 'package:http/http.dart' as http;

class ServerWakeService {
  static const String baseUrl =
      'https://miss-dairy-backend.onrender.com';

  Future<bool> wake() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 90));

      return response.statusCode == 200;
    } catch (e) {
      print('Server wake-up failed: $e');
      return false;
    }
  }
}