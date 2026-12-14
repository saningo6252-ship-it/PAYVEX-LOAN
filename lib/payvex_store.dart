import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AdminConfig {
  static const String name = 'Loice Cherotich Marusoi';
  static const List<String> phones = ['0794363801', '0794 363801'];
  static const String pin = '3690';

  static String normalize(String p) {
    return p.replaceAll(RegExp(r'\s+'), '').trim();
  }

  static bool isAdminPhone(String p) {
    final clean = normalize(p);
    return phones.any((x) => normalize(x) == clean);
  }
}

class StorageKeys {
  static const String users = 'payvex_users_v1';
  static const String apps = 'payvex_apps_v1';
  static const String session = 'payvex_session_v1';
  static const String settings = 'payvex_settings_v1';
}

class AppStore {
  static Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  static Future<List>> getUsers() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.users);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  static Future<void> saveUsers(List> users) async {
    final p = await _prefs();
    await p.setString(StorageKeys.users, jsonEncode(users));
  }

  static Future<List>> getApps() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.apps);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  static Future<void> saveApps(List> apps) async {
    final p = await _prefs();
    await p.setString(StorageKeys.apps, jsonEncode(apps));
  }

  static Future> getSettings() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.settings);
    if (raw == null || raw.isEmpty) {
      final def = <String, dynamic>{
        'baseReferralUrl': 'https://payvexloan.app/invite?ref=',
        'customFields': <String>[],
      };
      await p.setString(StorageKeys.settings, jsonEncode(def));
      return def;
    }
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<void> saveSettings(Map<String, dynamic> settings) async {
    final p = await _prefs();
    await p.setString(StorageKeys.settings, jsonEncode(settings));
  }

  static Future?> getSession() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.session);
    if (raw == null || raw.isEmpty) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<void> setSession(Map<String, dynamic>? session) async {
    final p = await _prefs();
    if (session == null) {
      await p.remove(StorageKeys.session);
    } else {
      await p.setString(StorageKeys.session, jsonEncode(session));
    }
  }
}
