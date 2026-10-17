// Token and email in secure storage.
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  SessionStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<({String token, String email})?> read() async {
    final token = await _storage.read(key: 'token');
    if (token == null) return null;
    return (token: token, email: await _storage.read(key: 'email') ?? '');
  }

  Future<void> save(String token, String email) async {
    await _storage.write(key: 'token', value: token);
    await _storage.write(key: 'email', value: email);
  }

  Future<void> clear() async {
    await _storage.delete(key: 'token');
    await _storage.delete(key: 'email');
  }
}
