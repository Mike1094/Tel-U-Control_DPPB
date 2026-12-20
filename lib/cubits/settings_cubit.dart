import 'package:flutter_bloc/flutter_bloc.dart';
import '../config/api_config.dart';
import '../services/local_db.dart';
import '../services/settings_service.dart';
import 'settings_state.dart';

/// Mengelola pengaturan Auto-Login dan Server API Base URL.
class SettingsCubit extends Cubit<SettingsState> {
  final LocalDb db;
  final Future<bool> Function()? _getAutoLoginFn;
  final Future<void> Function(bool)? _setAutoLoginFn;
  final Future<String> Function()? _getBaseUrlFn;
  final Future<void> Function(String)? _setBaseUrlFn;

  SettingsCubit(
    this.db, {
    Future<bool> Function()? getAutoLoginFn,
    Future<void> Function(bool)? setAutoLoginFn,
    Future<String> Function()? getBaseUrlFn,
    Future<void> Function(String)? setBaseUrlFn,
  })  : _getAutoLoginFn = getAutoLoginFn,
        _setAutoLoginFn = setAutoLoginFn,
        _getBaseUrlFn = getBaseUrlFn,
        _setBaseUrlFn = setBaseUrlFn,
        super(SettingsState(apiBaseUrl: ApiConfig.baseUrl));

  /// Memuat pengaturan tersimpan dari SQLite & SharedPreferences.
  Future<void> loadSettings() async {
    emit(state.copyWith(isLoading: true));
    try {
      bool autoLogin = true;
      if (_getAutoLoginFn != null) {
        autoLogin = await _getAutoLoginFn();
      } else {
        final sqliteVal = await db.getSetting('auto_login');
        if (sqliteVal != null) {
          autoLogin = sqliteVal == 'true';
        } else {
          autoLogin = await SettingsService.getAutoLogin();
        }
      }

      String url = ApiConfig.baseUrl;
      if (_getBaseUrlFn != null) {
        url = await _getBaseUrlFn();
      } else {
        final sqliteUrl = await db.getSetting('api_base_url');
        if (sqliteUrl != null && sqliteUrl.isNotEmpty) {
          url = sqliteUrl;
        } else {
          url = await ApiConfig.getBaseUrl();
        }
      }

      emit(state.copyWith(autoLogin: autoLogin, apiBaseUrl: url));
    } catch (e) {
      emit(state.copyWith(message: 'Gagal memuat pengaturan: $e', isError: true));
    }
  }

  /// Mengubah dan menyimpan pengaturan Auto-Login.
  Future<void> setAutoLogin(bool value) async {
    emit(state.copyWith(autoLogin: value, isSaving: true));
    try {
      await db.saveSetting('auto_login', value ? 'true' : 'false');
      if (_setAutoLoginFn != null) {
        await _setAutoLoginFn(value);
      } else {
        try {
          await SettingsService.setAutoLogin(value);
        } catch (_) {
          // Abaikan bila SharedPreferences tidak tersedia di test terisolasi.
        }
      }
      emit(state.copyWith(autoLogin: value));
    } catch (e) {
      emit(
        state.copyWith(
          message: 'Gagal menyimpan pengaturan login otomatis: $e',
          isError: true,
        ),
      );
    }
  }

  /// Mengubah dan menyimpan URL server API aktif.
  Future<bool> setApiBaseUrl(String url) async {
    final trimmed = url.trim();
    emit(state.copyWith(isSaving: true));
    try {
      await db.saveSetting('api_base_url', trimmed);
      if (_setBaseUrlFn != null) {
        await _setBaseUrlFn(trimmed);
      } else {
        try {
          await ApiConfig.setBaseUrl(trimmed);
        } catch (_) {
          // Abaikan bila SharedPreferences tidak tersedia di test terisolasi.
        }
      }
      emit(
        state.copyWith(
          apiBaseUrl: trimmed,
          message: 'API URL diubah: $trimmed',
        ),
      );
      return true;
    } catch (e) {
      emit(
        state.copyWith(
          message: 'Gagal menyimpan URL API: $e',
          isError: true,
        ),
      );
      return false;
    }
  }
}
