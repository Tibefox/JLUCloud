import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jlu_login_route.dart';

class SessionStore {
  SessionStore._();

  static const _key = 'jlu_cookies';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<String?> readCookies() async {
    final secure = await _storage.read(key: _key);
    if (secure != null) return secure;

    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(_key);
    if (legacy != null) {
      await _storage.write(key: _key, value: legacy);
      await prefs.remove(_key);
    }
    return legacy;
  }

  static Future<void> writeCookies(String value) async {
    await _storage.write(key: _key, value: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  static Future<void> clearCookies() async {
    await _storage.delete(key: _key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove('jlu_login_base');
  }

  static Future<void> writeLoginRoute(JluLoginRoute route) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jlu_login_base', route.base);
  }

  static Future<JluLoginRoute?> readLoginRoute() async {
    final prefs = await SharedPreferences.getInstance();
    final base = prefs.getString('jlu_login_base');
    return base == null ? null : JluLoginRoute.fromUrl('$base/jwapp/');
  }
}
