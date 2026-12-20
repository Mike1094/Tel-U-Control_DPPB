import '../models/user.dart';

/// State autentikasi dan profil pengguna aktif.
class AuthState {
  final User? user;
  final bool isLoading;
  final bool isChecking;
  final bool isOfflineSession;
  final String? message;
  final bool isError;

  const AuthState({
    this.user,
    this.isLoading = false,
    this.isChecking = false,
    this.isOfflineSession = false,
    this.message,
    this.isError = false,
  });

  bool get isLoggedIn => user != null;
}
