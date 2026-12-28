import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/lost_found.dart';
import '../models/lost_found_claim.dart';
import '../models/lost_found_match.dart';
import '../services/api_service.dart';
import '../services/local_db.dart';
import '../services/lost_found_matching_service.dart';
import '../services/lost_found_service.dart';
import '../services/offline_image_cache.dart';
import 'lost_found_state.dart';

/// Mengelola CRUD, klaim kepemilikan, pencocokan ML TF-IDF + Cosine Similarity,
/// dan cache SQLite offline-first modul Lost & Found.
class LostFoundCubit extends Cubit<LostFoundState> {
  static const String _syncKey = 'lost_found_last_sync';

  final LocalDb db;
  final OfflineImageCacheService _imageCache;
  final Future<List<LostFound>> Function()? _getAllFn;
  final Future<LostFound> Function(int id)? _getByIdFn;
  final Future<LostFoundDetailPayload> Function(int id)? _getDetailFn;
  final Future<LostFound> Function(LostFound item, {File? fotoFile})? _createFn;
  final Future<LostFound> Function(int id, LostFound item, {File? fotoFile})?
      _updateFn;
  final Future<void> Function(int id)? _deleteFn;
  final Future<LostFound> Function(int id)? _confirmReturnFn;
  final Future<LostFoundClaim> Function(
    int itemId, {
    required String keteranganKlaim,
    required String kontakPengklaim,
    File? fotoBukti,
  })? _submitClaimFn;
  final Future<LostFoundClaim> Function(
    int claimId, {
    required String action,
    String? catatanVerifikasi,
  })? _verifyClaimFn;
  final Future<LostFoundMatchResult> Function(int itemId)?
      _recalculateMatchesFn;
  final Future<Map<String, dynamic>> Function(
    int sourceItemId,
    int candidateItemId, {
    required String action,
  })? _markCandidateFn;

  final Map<int, Set<int>> _localMarkedCandidates = {};

  LostFoundCubit(
    this.db, {
    OfflineImageCacheService? imageCache,
    Future<List<LostFound>> Function()? getAllFn,
    Future<LostFound> Function(int id)? getByIdFn,
    Future<LostFoundDetailPayload> Function(int id)? getDetailFn,
    Future<LostFound> Function(LostFound item, {File? fotoFile})? createFn,
    Future<LostFound> Function(int id, LostFound item, {File? fotoFile})?
        updateFn,
    Future<void> Function(int id)? deleteFn,
    Future<LostFound> Function(int id)? confirmReturnFn,
    Future<LostFoundClaim> Function(
      int itemId, {
      required String keteranganKlaim,
      required String kontakPengklaim,
      File? fotoBukti,
    })? submitClaimFn,
    Future<LostFoundClaim> Function(
      int claimId, {
      required String action,
      String? catatanVerifikasi,
    })? verifyClaimFn,
    Future<LostFoundMatchResult> Function(int itemId)? recalculateMatchesFn,
    Future<Map<String, dynamic>> Function(
      int sourceItemId,
      int candidateItemId, {
      required String action,
    })? markCandidateFn,
  })  : _imageCache = imageCache ?? OfflineImageCacheService.instance,
        _getAllFn = getAllFn,
        _getByIdFn = getByIdFn,
        _getDetailFn = getDetailFn,
        _createFn = createFn,
        _updateFn = updateFn,
        _deleteFn = deleteFn,
        _confirmReturnFn = confirmReturnFn,
        _submitClaimFn = submitClaimFn,
        _verifyClaimFn = verifyClaimFn,
        _recalculateMatchesFn = recalculateMatchesFn,
        _markCandidateFn = markCandidateFn,
        super(const LostFoundState());

  /// Membaca cache SQLite lebih dulu agar data tampil saat offline, lalu sinkron dari server.
  Future<void> loadItems() async {
    if (state.items.isEmpty) {
      final cached = await db.getLostFoundItems();
      final lastSync = await db.getLastSync(_syncKey);
      emit(
        state.copyWith(
          items: cached,
          lastSync: lastSync,
          isLoading: cached.isEmpty,
        ),
      );
    }
    await syncItems();
  }

  /// Menyinkronkan daftar Lost & Found terbaru dari server ke SQLite & cache gambar lokal.
  Future<void> syncItems({bool notify = false}) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, isLoading: state.isLoading));

    try {
      final previousItems = await db.getLostFoundItems();
      final prevById = {
        for (final i in previousItems)
          if (i.id != null) i.id!: i,
      };

      final fetched = await (_getAllFn?.call() ?? LostFoundService.getAll());
      final initialItems = <LostFound>[];
      for (final item in fetched) {
        final prev = item.id != null ? prevById[item.id!] : null;
        final reusablePath = prev?.foto == item.foto ? prev?.localFoto : null;
        final existingPath = await _imageCache.resolveExistingCachedPath(
          item.foto,
          existingLocalPath: reusablePath,
        );
        initialItems.add(
          existingPath != null ? item.copyWith(localFoto: existingPath) : item,
        );
      }

      final now = DateTime.now();
      await db.replaceLostFound(initialItems);
      await db.saveLastSync(now, _syncKey);

      if (isClosed) return;
      emit(
        state.copyWith(
          items: initialItems,
          isOffline: false,
          lastSync: now,
          message: notify ? 'Data Lost & Found berhasil disinkronkan' : null,
        ),
      );

      final pendingImages = initialItems.where(
        (i) =>
            i.foto != null &&
            i.foto!.isNotEmpty &&
            (i.localFoto == null || i.localFoto!.isEmpty),
      );

      await _imageCache.runBounded<LostFound>(
        pendingImages,
        (item) async {
          final localPath = await _imageCache.cacheImageFromUrl(item.foto);
          if (localPath == null || isClosed) return;

          final idx = state.items.indexWhere(
            (i) =>
                (item.id != null && i.id == item.id) ||
                (item.id == null &&
                    i.foto == item.foto &&
                    i.namaBarang == item.namaBarang),
          );
          if (idx == -1) return;
          final current = state.items[idx];
          if (current.foto != item.foto) return;

          final updated = current.copyWith(localFoto: localPath);
          await db.saveLostFound(updated);
          if (isClosed) return;

          emit(
            state.copyWith(
              items: _replaceItem(updated),
              isLoading: state.isLoading,
              isSaving: state.isSaving,
              isSyncing: state.isSyncing,
              isOffline: state.isOffline,
              errorText: state.errorText,
            ),
          );
        },
        concurrency: 4,
      );

      final activePaths = state.items
          .map((i) => i.localFoto)
          .whereType<String>()
          .toSet();
      final obsoletePaths = previousItems
          .map((i) => i.localFoto)
          .whereType<String>()
          .where((path) => path.isNotEmpty && !activePaths.contains(path));
      await _imageCache.deleteCachedImages(obsoletePaths);
    } catch (e) {
      if (isClosed) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      final isNetworkErr = e is! ApiException || e.statusCode == 0;
      emit(
        state.copyWith(
          isOffline: isNetworkErr ? true : null,
          errorText: state.items.isEmpty ? msg : null,
        ),
      );
    }
  }

  /// Memuat detail item Lost & Found, riwayat klaim (sesuai hak akses), dan rekomendasi ML.
  Future<void> loadItemDetail(int id) async {
    try {
      final existing = await db.getLostFoundItem(id);
      final oldLocalPath = existing?.localFoto;

      LostFoundDetailPayload payload;
      if (_getDetailFn != null) {
        payload = await _getDetailFn(id);
      } else if (_getByIdFn != null) {
        final item = await _getByIdFn(id);
        payload = LostFoundDetailPayload(
          item: item,
          claims: item.claims ?? const [],
        );
      } else {
        payload = await LostFoundService.getDetailWithExtras(id);
      }

      final item = payload.item;
      final localPath = await _imageCache.cacheImageFromUrl(
        item.foto,
        existingLocalPath: existing?.foto == item.foto ? oldLocalPath : null,
      );
      final resolved =
          localPath != null ? item.copyWith(localFoto: localPath) : item;
      await db.saveLostFound(resolved);
      await _deleteIfUnused(
        oldLocalPath,
        keepPath: resolved.localFoto,
        exceptId: id,
      );

      final nextItems = _replaceItem(resolved);
      final matchResult = payload.matching ??
          LostFoundMatchingService.computeLocalMatches(
            resolved,
            nextItems,
            markedCandidateIds: _localMarkedCandidates[id] ?? const {},
          );

      if (isClosed) return;
      emit(
        state.copyWith(
          items: nextItems,
          claimsByItemId: {
            ...state.claimsByItemId,
            id: payload.claims,
          },
          matchesByItemId: {
            ...state.matchesByItemId,
            id: matchResult,
          },
          isOffline: false,
        ),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        await _loadOfflineDetail(id);
        return;
      }
      if (e.statusCode == 404) {
        final existing = await db.getLostFoundItem(id);
        await db.deleteLostFound(id);
        await _deleteIfUnused(existing?.localFoto, exceptId: id);
      }
      if (isClosed) return;
      emit(state.copyWith(message: e.message, isError: true));
    } catch (_) {
      await _loadOfflineDetail(id);
    }
  }

  Future<void> _loadOfflineDetail(int id) async {
    final cached = await db.getLostFoundItem(id);
    final nextItems = cached == null ? state.items : _replaceItem(cached);
    final targetItem = cached ??
        nextItems.cast<LostFound?>().firstWhere(
              (i) => i?.id == id,
              orElse: () => null,
            );

    final nextMatches = Map<int, LostFoundMatchResult>.from(
      state.matchesByItemId,
    );
    if (targetItem != null) {
      nextMatches[id] = LostFoundMatchingService.computeLocalMatches(
        targetItem,
        nextItems,
        markedCandidateIds: _localMarkedCandidates[id] ?? const {},
      );
    }

    if (isClosed) return;
    emit(
      state.copyWith(
        items: nextItems,
        matchesByItemId: nextMatches,
        isOffline: true,
      ),
    );
  }

  /// Hitung kecocokan lokal langsung dari state saat ini (instan untuk preview & offline).
  LostFoundMatchResult ensureMatchesForItem(LostFound item) {
    final itemId = item.id;
    if (itemId != null && state.matchesByItemId.containsKey(itemId)) {
      return state.matchesByItemId[itemId]!;
    }
    return LostFoundMatchingService.computeLocalMatches(
      item,
      state.items,
      markedCandidateIds:
          itemId != null ? (_localMarkedCandidates[itemId] ?? const {}) : const {},
    );
  }

  /// Menjalankan ulang perhitungan TF-IDF + Cosine Similarity (server API, fallback lokal bila offline).
  Future<void> recalculateMatches(LostFound item) async {
    final itemId = item.id;
    if (itemId == null) return;

    emit(
      state.copyWith(
        loadingMatchesItemIds: {...state.loadingMatchesItemIds, itemId},
      ),
    );

    try {
      final result = await (_recalculateMatchesFn?.call(itemId) ??
          LostFoundService.recalculateMatches(itemId));
      if (isClosed) return;
      final nextLoading = Set<int>.from(state.loadingMatchesItemIds)
        ..remove(itemId);
      emit(
        state.copyWith(
          loadingMatchesItemIds: nextLoading,
          matchesByItemId: {
            ...state.matchesByItemId,
            itemId: result,
          },
          isOffline: false,
          message: 'Rekomendasi kecocokan TF-IDF + Cosine Similarity diperbarui',
        ),
      );
    } catch (_) {
      final localResult = LostFoundMatchingService.computeLocalMatches(
        item,
        state.items,
        markedCandidateIds: _localMarkedCandidates[itemId] ?? const {},
      );
      if (isClosed) return;
      final nextLoading = Set<int>.from(state.loadingMatchesItemIds)
        ..remove(itemId);
      emit(
        state.copyWith(
          loadingMatchesItemIds: nextLoading,
          matchesByItemId: {
            ...state.matchesByItemId,
            itemId: localResult,
          },
          message:
              'Kecocokan dihitung secara lokal (${localResult.recommendations.length} kandidat ditemukan)',
        ),
      );
    }
  }

  /// Menandai atau membatalkan tanda kandidat hasil pencocokan ML.
  Future<bool> markCandidate(
    int sourceItemId,
    int candidateItemId, {
    required bool marked,
  }) async {
    final action = marked ? 'mark' : 'unmark';
    final nextStatus = marked ? 'marked' : 'suggested';

    final markedSet = _localMarkedCandidates.putIfAbsent(
      sourceItemId,
      () => <int>{},
    );
    if (marked) {
      markedSet.add(candidateItemId);
    } else {
      markedSet.remove(candidateItemId);
    }

    try {
      await (_markCandidateFn?.call(
            sourceItemId,
            candidateItemId,
            action: action,
          ) ??
          LostFoundService.markCandidate(
            sourceItemId,
            candidateItemId,
            action: action,
          ));

      _updateLocalMatchRecommendationStatus(
        sourceItemId,
        candidateItemId,
        nextStatus,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            matchesByItemId: state.matchesByItemId,
            message: marked
                ? 'Kandidat ditandai sebagai kecocokan potensial'
                : 'Tanda kandidat dibatalkan',
          ),
        );
      }
      return true;
    } catch (e) {
      if (e is ApiException && e.statusCode == 403) {
        // Kembalikan state lokal jika ditolak otorisasi
        if (marked) {
          markedSet.remove(candidateItemId);
        } else {
          markedSet.add(candidateItemId);
        }
        if (!isClosed) _emitActionError(e);
        return false;
      }

      // Offline fallback: simpan status penandaan di sesi lokal
      _updateLocalMatchRecommendationStatus(
        sourceItemId,
        candidateItemId,
        nextStatus,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            matchesByItemId: state.matchesByItemId,
            message: marked
                ? 'Kandidat ditandai secara lokal'
                : 'Tanda kandidat dibatalkan',
          ),
        );
      }
      return true;
    }
  }

  void _updateLocalMatchRecommendationStatus(
    int sourceItemId,
    int candidateItemId,
    String nextStatus,
  ) {
    final existing = state.matchesByItemId[sourceItemId];
    if (existing == null) return;
    final updatedRecs = existing.recommendations.map((rec) {
      if (rec.candidateItem.id == candidateItemId) {
        return rec.copyWith(candidateStatus: nextStatus);
      }
      return rec;
    }).toList();
    state.matchesByItemId[sourceItemId] = existing.copyWith(
      recommendations: updatedRecs,
    );
  }

  /// Mengajukan klaim kepemilikan barang ke server.
  Future<bool> submitClaim(
    int itemId, {
    required String keteranganKlaim,
    required String kontakPengklaim,
    File? fotoBukti,
  }) async {
    emit(state.copyWith(isSaving: true));
    try {
      final created = await (_submitClaimFn?.call(
            itemId,
            keteranganKlaim: keteranganKlaim,
            kontakPengklaim: kontakPengklaim,
            fotoBukti: fotoBukti,
          ) ??
          LostFoundService.submitClaim(
            itemId,
            keteranganKlaim: keteranganKlaim,
            kontakPengklaim: kontakPengklaim,
            fotoBukti: fotoBukti,
          ));

      final existingClaims = state.claimsByItemId[itemId] ?? const [];
      if (isClosed) return true;
      emit(
        state.copyWith(
          claimsByItemId: {
            ...state.claimsByItemId,
            itemId: [created, ...existingClaims],
          },
          message:
              'Pengajuan klaim berhasil dikirim dan menunggu verifikasi.',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Memverifikasi klaim (setujui atau tolak) oleh pelapor, admin, atau satpam.
  Future<bool> verifyClaim(
    int itemId,
    int claimId, {
    required String action,
    String? catatanVerifikasi,
  }) async {
    emit(state.copyWith(isSaving: true));
    try {
      final verified = await (_verifyClaimFn?.call(
            claimId,
            action: action,
            catatanVerifikasi: catatanVerifikasi,
          ) ??
          LostFoundService.verifyClaim(
            claimId,
            action: action,
            catatanVerifikasi: catatanVerifikasi,
          ));

      final currentClaims = state.claimsByItemId[itemId] ?? const [];
      final updatedClaims = currentClaims.map((c) {
        if (c.id == claimId) return verified;
        if (action == 'approve' && c.isPending) {
          return LostFoundClaim(
            id: c.id,
            lostFoundItemId: c.lostFoundItemId,
            userId: c.userId,
            claimantName: c.claimantName,
            claimantRole: c.claimantRole,
            keteranganKlaim: c.keteranganKlaim,
            kontakPengklaim: c.kontakPengklaim,
            fotoBukti: c.rawFotoBukti,
            status: 'rejected',
            catatanVerifikasi: 'Klaim lain untuk barang ini telah disetujui.',
            createdAt: c.createdAt,
          );
        }
        return c;
      }).toList();

      var nextItems = state.items;
      if (action == 'approve') {
        final target = nextItems.cast<LostFound?>().firstWhere(
              (i) => i?.id == itemId,
              orElse: () => null,
            );
        if (target != null) {
          final claimedItem = target.copyWith(status: 'claimed');
          await db.saveLostFound(claimedItem);
          nextItems = _replaceItem(claimedItem);
        }
      }

      if (isClosed) return true;
      emit(
        state.copyWith(
          items: nextItems,
          claimsByItemId: {
            ...state.claimsByItemId,
            itemId: updatedClaims,
          },
          message: action == 'approve'
              ? 'Klaim disetujui! Status barang berubah menjadi claimed.'
              : 'Pengajuan klaim ditolak.',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Konfirmasi pengembalian barang menjadi resolved.
  Future<bool> confirmReturn(int itemId) async {
    emit(state.copyWith(isSaving: true));
    try {
      final updated = await (_confirmReturnFn?.call(itemId) ??
          LostFoundService.confirmReturn(itemId));
      await db.saveLostFound(updated);
      if (isClosed) return true;
      emit(
        state.copyWith(
          items: _replaceItem(updated),
          message: 'Status barang diperbarui menjadi selesai (resolved)!',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Menambahkan data Lost & Found (termasuk upload foto opsional).
  Future<bool> createItem(LostFound item, {File? fotoFile}) async {
    emit(state.copyWith(isSaving: true));
    try {
      final created = await (_createFn?.call(item, fotoFile: fotoFile) ??
          LostFoundService.create(item, fotoFile: fotoFile));
      String? localPath;
      if (fotoFile != null) {
        localPath = await _imageCache.cacheLocalFile(
          fotoFile,
          targetUrl: created.foto,
        );
      } else if (created.foto != null && created.foto!.isNotEmpty) {
        localPath = await _imageCache.cacheImageFromUrl(created.foto);
      }
      final saved =
          localPath != null ? created.copyWith(localFoto: localPath) : created;
      await db.saveLostFound(saved);
      if (isClosed) return true;
      emit(
        state.copyWith(
          items: [saved, ...state.items],
          message: 'Data berhasil dibuat',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Mengubah data Lost & Found (termasuk edit foto opsional).
  Future<bool> updateItem(int id, LostFound item, {File? fotoFile}) async {
    emit(state.copyWith(isSaving: true));
    try {
      final previous = await db.getLostFoundItem(id);
      final updated = await (_updateFn?.call(id, item, fotoFile: fotoFile) ??
          LostFoundService.update(id, item, fotoFile: fotoFile));
      String? localPath;
      if (fotoFile != null) {
        localPath = await _imageCache.cacheLocalFile(
          fotoFile,
          targetUrl: updated.foto,
        );
      } else if (updated.foto != null && updated.foto!.isNotEmpty) {
        final reusableLocal =
            previous?.foto == updated.foto ? previous?.localFoto : null;
        localPath = await _imageCache.cacheImageFromUrl(
          updated.foto,
          existingLocalPath: reusableLocal,
        );
      }
      final saved =
          localPath != null ? updated.copyWith(localFoto: localPath) : updated;
      await db.saveLostFound(saved);
      await _deleteIfUnused(
        previous?.localFoto,
        keepPath: saved.localFoto,
        exceptId: id,
      );
      if (isClosed) return true;
      emit(
        state.copyWith(
          items: _replaceItem(saved),
          message: 'Data berhasil diperbarui',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Menghapus data Lost & Found dari server dan cache SQLite.
  Future<bool> deleteItem(int id) async {
    emit(state.copyWith(isSaving: true));
    try {
      final existing = await db.getLostFoundItem(id);
      await (_deleteFn?.call(id) ?? LostFoundService.delete(id));
      await db.deleteLostFound(id);
      await _deleteIfUnused(existing?.localFoto, exceptId: id);
      if (isClosed) return true;
      emit(
        state.copyWith(
          items: state.items.where((i) => i.id != id).toList(),
          message: 'Data berhasil dihapus',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Menghapus cache Lost & Found & gambar lokal saat logout.
  Future<void> clear() async {
    final existing = await db.getLostFoundItems();
    final paths = <String?>{
      for (final i in existing) i.localFoto,
      for (final i in state.items) i.localFoto,
    };
    _localMarkedCandidates.clear();
    await db.clearLostFound();
    await db.deleteSetting(_syncKey);
    await _imageCache.deleteCachedImages(paths);
    if (!isClosed) {
      emit(const LostFoundState());
    }
  }

  Future<void> _deleteIfUnused(
    String? candidatePath, {
    String? keepPath,
    int? exceptId,
  }) async {
    if (candidatePath == null || candidatePath.isEmpty) return;
    if (candidatePath == keepPath) return;
    final usedElsewhere = state.items.any(
      (i) => i.id != exceptId && i.localFoto == candidatePath,
    );
    if (!usedElsewhere) {
      await _imageCache.deleteCachedImage(candidatePath);
    }
  }

  void _emitActionError(Object error) {
    final offline = error is ApiException && error.statusCode == 0;
    final msg = error.toString().replaceFirst('Exception: ', '');
    emit(
      state.copyWith(
        isOffline: offline ? true : null,
        message: offline
            ? 'Tidak ada koneksi. Aksi ini hanya dapat dilakukan saat online.'
            : msg,
        isError: true,
      ),
    );
  }

  List<LostFound> _replaceItem(LostFound updated) {
    final exists = state.items.any((i) => i.id == updated.id);
    if (!exists) return [updated, ...state.items];
    return state.items.map((i) => i.id == updated.id ? updated : i).toList();
  }
}
