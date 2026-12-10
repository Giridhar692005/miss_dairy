import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class LockService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _hashKey = 'pin_hash';
  static const String _saltKey = 'pin_salt';

  Future<bool> hasPin() async {
    
    String? hash = await _storage.read(key: _hashKey);
    return hash != null;
  }

  String _makeSalt() {
    Random random = Random.secure();
    List<int> values = [];
    for (int i = 0; i < 16; i++) {
      values.add(random.nextInt(256));
    }
    return base64Encode(values);
  }

  String _hashPin(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }

  Future<void> setPin(String pin) async {
    String salt = _makeSalt();
    await _storage.write(key: _saltKey, value: salt);
    await _storage.write(key: _hashKey, value: _hashPin(pin, salt));
  }

  Future<bool> verifyPin(String pin) async {
    String? salt = await _storage.read(key: _saltKey);
    String? saved = await _storage.read(key: _hashKey);
    if (salt == null || saved == null) {
      return false;
    }
    return _hashPin(pin, salt) == saved;
  }

  Future<void> removePin() async {
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _saltKey);
  }
}