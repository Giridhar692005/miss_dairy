import 'package:flutter/services.dart';

class LocalWhisperService {
  static const MethodChannel _channel =
      MethodChannel('miss_dairy/whisper');

  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await _channel.invokeMethod<String>('initialize');
      _isInitialized = true;
    } on PlatformException catch (e) {
      throw Exception('Whisper initialization failed: ${e.message}');
    }
  }

  Future<String> transcribeFile(String audioPath) async {
    if (!_isInitialized) {
      throw Exception('Whisper has not been initialized.');
    }

    try {
      final result = await _channel.invokeMethod<String>(
        'transcribeFile',
        {'audioPath': audioPath},
      );

      return result ?? '';
    } on PlatformException catch (e) {
      throw Exception('Whisper transcription failed: ${e.message}');
    }
  }

  Future<void> release() async {
    if (!_isInitialized) return;

    try {
      await _channel.invokeMethod<bool>('release');
    } finally {
      _isInitialized = false;
    }
  }
}