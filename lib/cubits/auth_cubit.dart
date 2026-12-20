import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/local_db.dart';
import '../services/settings_service.dart';
import 'auth_state.dart';

/// Mengelola sesi login, validasi token SQLite saat offline/online, dan profil user.
class AuthCubit extends Cubit<AuthState> {
  final LocalDb db;
  final Future<User> Function(String email, String password)? _loginFn;
  final Future<User> Function()? _getMeFn;
  final Future<void> Function()? _logoutFn;
  final Future<bool> Function()? _getAutoLoginFn;
  final bool _allowPrefsFallback;

  AuthCubit(
    this.db, {
    Future<User> Function(String email, String password)? loginFn,
    Future<User> Function()? getMeFn,
    Future<void> Function()? logoutFn,
    Future<bool> Function()? getAutoLoginFn,
    bool allowPrefsFallback = true,
  })  : _loginFn = loginFn,
        _getMeFn = getMeFn,
        _logoutFn = logoutFn,
        _getAutoLoginFn = getAutoLoginFn,
        _allowPrefsFallback = allowPrefsFallback,
        super(const AuthState(isChecking: true));

  Future<bool> _readAutoLogin() async {
    if (_getAutoLoginFn != null) return _getAutoLoginFn();
    final sqliteVal = await db.getSetting('auto_login');
    if (sqliteVal != null) return sqliteVal == 'true';
    if (_allowPrefsFallback) {
      try {
        return await SettingsService.getAutoLogin();
      } catch (_) {}
    }
    return true;
  }

  Future<String?> _readToken() async {
    final sqliteToken = await db.getToken();
    if (sqliteToken != null && sqliteToken.isNotEmpty) return sqliteToken;
    if (_allowPrefsFallback) {
      try {
        return await ApiService.getToken();
      } catch (_) {}
    }
    return null;
  }

  Future<User?> _readSavedUser() async {
    final sqliteUser = await db.getSessionUser();
    if (sqliteUser != null) return sqliteUser;
    if (_allowPrefsFallback) {
      try {
        return await AuthService.getCachedUser();
      } catch (_) {}
    }
    return null;
  }

  Future<void> _clearAllSession() async {
    await db.clearSession();
    if (_allowPrefsFallback) {
      try {
        await ApiService.clearToken();
        await AuthService.clearCachedUser();
      } catch (_) {}
    }
  }

  /// Mengecek token di SQLite saat aplikasi dibuka atau saat koneksi kembali.
  /// Jika offline (statusCode == 0), pengguna tetap masuk memakai data user dari SQLite.
  Future<void> checkLogin({bool silent = false}) async {
    final autoLogin = await _readAutoLogin();
    if (!autoLogin) {
      emit(const AuthState());
      return;
    }

    final token = await _readToken();
    if (token == null || token.isEmpty) {
      emit(const AuthState());
      return;
    }

    final savedUser = await _readSavedUser();

    try {
      final user = await (_getMeFn?.call() ?? AuthService.getCurrentUser());
      await db.saveSession(token, user);
      emit(AuthState(user: user, isOfflineSession: false));
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearAllSession();
        emit(
          AuthState(
            message: silent ? null : e.message,
            isError: !silent,
          ),
        );
      } else if (savedUser != null) {
        emit(AuthState(user: savedUser, isOfflineSession: true));
      } else {
        emit(
          AuthState(
            message: silent ? null : e.message,
            isError: !silent,
          ),
        );
      }
    } catch (_) {
      if (savedUser != null) {
        emit(AuthState(user: savedUser, isOfflineSession: true));
      } else {
        emit(const AuthState());
      }
    }
  }

  /// Login dengan email dan password; mengembalikan true bila berhasil.
  Future<bool> login(String email, String password) async {
    emit(const AuthState(isLoading: true));
    try {
      final user = await (_loginFn?.call(email, password) ??
          AuthService.login(email, password));
      final token = await _readToken();
      if (token != null && token.isNotEmpty) {
        await db.saveSession(token, user);
      }
      await db.saveSetting('auto_login', 'true');
      emit(AuthState(user: user, message: 'Login berhasil. Halo, ${user.name}!'));
      return true;
    } on ApiException catch (e) {
      emit(AuthState(message: e.message, isError: true));
      return false;
    } catch (e) {
      emit(
        AuthState(
          message: e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        ),
      );
      return false;
    }
  }

  /// Memperbarui data profil dari server dengan fallback sesi SQLite saat offline.
  Future<void> refreshProfile() async {
    final savedUser = state.user ?? await _readSavedUser();
    if (savedUser != null && state.user == null) {
      emit(AuthState(user: savedUser, isLoading: true));
    } else {
      emit(AuthState(user: state.user, isLoading: true));
    }

    try {
      final user = await (_getMeFn?.call() ?? AuthService.getCurrentUser());
      await db.updateSessionUser(user);
      emit(AuthState(user: user, isOfflineSession: false));
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearAllSession();
        emit(AuthState(message: e.message, isError: true));
      } else if (savedUser != null) {
        emit(AuthState(user: savedUser, isOfflineSession: true));
      } else {
        emit(AuthState(message: e.message, isError: true));
      }
    } catch (e) {
      if (savedUser != null) {
        emit(AuthState(user: savedUser, isOfflineSession: true));
      } else {
        emit(
          AuthState(
            message: e.toString().replaceFirst('Exception: ', ''),
            isError: true,
          ),
        );
      }
    }
  }

  /// Menghapus token dari server dan membersihkan sesi SQLite.
  Future<void> logout() async {
    emit(AuthState(user: state.user, isLoading: true));
    try {
      await (_logoutFn?.call() ?? AuthService.logout());
    } catch (_) {
      // Tetap lanjutkan pembersihan sesi lokal meski offline.
    }
    await _clearAllSession();
    emit(const AuthState(message: 'Logout berhasil. Sampai jumpa!'));
  }
}
