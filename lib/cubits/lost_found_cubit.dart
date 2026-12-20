import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/lost_found.dart';
import '../services/api_service.dart';
import '../services/local_db.dart';
import '../services/lost_found_service.dart';
import '../services/offline_image_cache.dart';
import 'lost_found_state.dart';

/// Mengelola CRUD dan cache SQLite offline-first modul Lost & Found.
class LostFoundCubit extends Cubit<LostFoundState> {
  static const String _syncKey = 'lost_found_last_sync';

  final LocalDb db;
  final OfflineImageCacheService _imageCache;
  final Future<List<LostFound>> Function()? _getAllFn;
  final Future<LostFound> Function(int id)? _getByIdFn;
  final Future<LostFound> Function(LostFound item, {File? fotoFile})? _createFn;
  final Future<LostFound> Function(int id, LostFound item, {File? fotoFile})?
      _updateFn;
  final Future<void> Function(int id)? _deleteFn;

  LostFoundCubit(
    this.db, {
    OfflineImageCacheService? imageCache,
    Future<List<LostFound>> Function()? getAllFn,
    Future<LostFound> Function(int id)? getByIdFn,
    Future<LostFound> Function(LostFound item, {File? fotoFile})? createFn,
    Future<LostFound> Function(int id, LostFound item, {File? fotoFile})?
        updateFn,
    Future<void> Function(int id)? deleteFn,
  })  : _imageCache = imageCache ?? OfflineImageCacheService.instance,
        _getAllFn = getAllFn,
        _getByIdFn = getByIdFn,
        _createFn = createFn,
        _updateFn = updateFn,
        _deleteFn = deleteFn,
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

  /// Memuat detail item Lost & Found dari server atau cache SQLite saat offline.
  Future<void> loadItemDetail(int id) async {
    try {
      final existing = await db.getLostFoundItem(id);
      final oldLocalPath = existing?.localFoto;
      final item = await (_getByIdFn?.call(id) ?? LostFoundService.getById(id));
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
      if (isClosed) return;
      emit(state.copyWith(items: _replaceItem(resolved), isOffline: false));
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        final cached = await db.getLostFoundItem(id);
        if (isClosed) return;
        emit(
          state.copyWith(
            items: cached == null ? state.items : _replaceItem(cached),
            isOffline: true,
          ),
        );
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
      final cached = await db.getLostFoundItem(id);
      if (isClosed) return;
      emit(
        state.copyWith(
          items: cached == null ? state.items : _replaceItem(cached),
          isOffline: true,
        ),
      );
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
            ? 'Tidak ada koneksi. Tambah, ubah, dan hapus data hanya bisa dilakukan saat online.'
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
