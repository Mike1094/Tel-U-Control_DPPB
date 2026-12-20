import '../models/lost_found.dart';

/// State daftar dan sinkronisasi offline-first modul Lost & Found.
class LostFoundState {
  final List<LostFound> items;
  final bool isLoading;
  final bool isSaving;
  final bool isSyncing;
  final bool isOffline;
  final DateTime? lastSync;
  final String? errorText;
  final String? message;
  final bool isError;

  const LostFoundState({
    this.items = const [],
    this.isLoading = false,
    this.isSaving = false,
    this.isSyncing = false,
    this.isOffline = false,
    this.lastSync,
    this.errorText,
    this.message,
    this.isError = false,
  });

  LostFoundState copyWith({
    List<LostFound>? items,
    bool isLoading = false,
    bool isSaving = false,
    bool isSyncing = false,
    bool? isOffline,
    DateTime? lastSync,
    String? errorText,
    String? message,
    bool isError = false,
  }) {
    return LostFoundState(
      items: items ?? this.items,
      isLoading: isLoading,
      isSaving: isSaving,
      isSyncing: isSyncing,
      isOffline: isOffline ?? this.isOffline,
      lastSync: lastSync ?? this.lastSync,
      errorText: errorText,
      message: message,
      isError: isError,
    );
  }
}
