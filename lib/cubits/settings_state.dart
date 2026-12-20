import '../config/api_config.dart';

/// State pengaturan aplikasi (auto-login & URL server API aktif).
class SettingsState {
  final bool autoLogin;
  final String apiBaseUrl;
  final bool isLoading;
  final bool isSaving;
  final String? message;
  final bool isError;

  const SettingsState({
    this.autoLogin = true,
    this.apiBaseUrl = ApiConfig.defaultLocalUrl,
    this.isLoading = false,
    this.isSaving = false,
    this.message,
    this.isError = false,
  });

  SettingsState copyWith({
    bool? autoLogin,
    String? apiBaseUrl,
    bool isLoading = false,
    bool isSaving = false,
    String? message,
    bool isError = false,
  }) {
    return SettingsState(
      autoLogin: autoLogin ?? this.autoLogin,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      isLoading: isLoading,
      isSaving: isSaving,
      message: message,
      isError: isError,
    );
  }
}
