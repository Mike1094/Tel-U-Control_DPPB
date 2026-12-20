import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/user.dart';
import 'api_service.dart';
import 'local_db.dart';
import 'settings_service.dart';

/// Authentication service for login/logout with SQLite session & SharedPreferences sync.
class AuthService {
  static const String _cachedUserKey = 'cached_user_json';
  static User? _cachedUser;

  static Future<void> saveCachedUser(User user) async {
    _cachedUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cachedUserKey, jsonEncode(user.toJson()));
    await LocalDb.instance.updateSessionUser(user);
  }

  static Future<User?> getCachedUser() async {
    if (_cachedUser != null) return _cachedUser;

    final sqliteUser = await LocalDb.instance.getSessionUser();
    if (sqliteUser != null) {
      _cachedUser = sqliteUser;
      return sqliteUser;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedUserKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _cachedUser = User.fromJson(decoded);
        return _cachedUser;
      }
      if (decoded is Map) {
        _cachedUser = User.fromJson(Map<String, dynamic>.from(decoded));
        return _cachedUser;
      }
    } catch (_) {
      // Ignore corrupt cached user payload
    }
    return null;
  }

  static Future<void> clearCachedUser() async {
    _cachedUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedUserKey);
    await LocalDb.instance.clearSession();
  }

  static Future<User?> resolveCurrentUser() async {
    try {
      return await getCurrentUser();
    } catch (_) {
      return await getCachedUser();
    }
  }

  /// Login user with email and password
  static Future<User> login(String email, String password) async {
    final response = await ApiService.post(
      ApiConfig.login,
      {'email': email, 'password': password},
      withAuth: false,
    );

    final data = response['data'];
    final token =
        data?['token'] ?? response['token'] ?? response['access_token'];
    if (token == null) {
      throw const ApiException('Token tidak ditemukan dalam response', 500);
    }

    final userData = data?['user'] ?? response['user'];
    if (userData == null) {
      throw const ApiException('Data user tidak ditemukan', 500);
    }

    final user = User.fromJson(Map<String, dynamic>.from(userData));
    await ApiService.setToken(token.toString());
    await LocalDb.instance.saveSession(token.toString(), user);
    await saveCachedUser(user);
    await SettingsService.enableAutoLoginOnLogin();
    return user;
  }

  /// Register new user
  static Future<User> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await ApiService.post(
      ApiConfig.register,
      {
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
        'role': 'civitas',
      },
      withAuth: false,
    );

    final data = response['data'];
    final token =
        data?['token'] ?? response['token'] ?? response['access_token'];
    final userData = data?['user'] ?? response['user'];
    if (userData != null) {
      final user = User.fromJson(Map<String, dynamic>.from(userData));
      if (token != null) {
        await ApiService.setToken(token.toString());
        await LocalDb.instance.saveSession(token.toString(), user);
      }
      await saveCachedUser(user);
      return user;
    }

    throw const ApiException('Registrasi berhasil, silakan login', 201);
  }

  /// Get current user info
  static Future<User> getCurrentUser() async {
    final response = await ApiService.get(ApiConfig.user);
    final userData = response['data'] ?? response['user'] ?? response;
    final user = User.fromJson(Map<String, dynamic>.from(userData));
    await saveCachedUser(user);
    return user;
  }

  /// Logout user
  static Future<void> logout() async {
    try {
      await ApiService.post(ApiConfig.logout, {});
    } catch (_) {
      // Tetap hapus sesi lokal meski request logout ke server gagal (offline).
    }
    await ApiService.clearToken();
    await clearCachedUser();
  }

  /// Check if user is logged in
  static Future<bool> isLoggedIn() async {
    final token = await ApiService.getToken();
    return token != null && token.isNotEmpty;
  }
}
