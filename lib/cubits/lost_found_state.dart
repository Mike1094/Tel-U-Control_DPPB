import '../models/lost_found.dart';
import '../models/lost_found_claim.dart';
import '../models/lost_found_match.dart';

/// State daftar, detail klaim, ML matching, dan sinkronisasi offline-first modul Lost & Found.
class LostFoundState {
  final List<LostFound> items;
  final Map<int, List<LostFoundClaim>> claimsByItemId;
  final Map<int, LostFoundMatchResult> matchesByItemId;
  final Set<int> loadingMatchesItemIds;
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
    this.claimsByItemId = const {},
    this.matchesByItemId = const {},
    this.loadingMatchesItemIds = const {},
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
    Map<int, List<LostFoundClaim>>? claimsByItemId,
    Map<int, LostFoundMatchResult>? matchesByItemId,
    Set<int>? loadingMatchesItemIds,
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
      claimsByItemId: claimsByItemId ?? this.claimsByItemId,
      matchesByItemId: matchesByItemId ?? this.matchesByItemId,
      loadingMatchesItemIds:
          loadingMatchesItemIds ?? this.loadingMatchesItemIds,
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
