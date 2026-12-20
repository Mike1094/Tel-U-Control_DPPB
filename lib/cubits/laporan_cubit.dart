import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/laporan.dart';
import '../services/api_service.dart';
import '../services/laporan_service.dart';
import '../services/local_db.dart';
import '../services/offline_image_cache.dart';
import 'laporan_state.dart';

/// Mengelola CRUD dan cache SQLite offline-first Laporan Kerusakan Fasilitas.
class LaporanCubit extends Cubit<LaporanState> {
  static const String _syncKey = 'reports_last_sync';

  final LocalDb db;
  final OfflineImageCacheService _imageCache;
  final Future<List<Laporan>> Function()? _getAllFn;
  final Future<Laporan> Function(int id)? _getByIdFn;
  final Future<Laporan> Function(Laporan laporan, {File? fotoFile})? _createFn;
  final Future<Laporan> Function(int id, Laporan laporan, {File? fotoFile})?
      _updateFn;
  final Future<void> Function(int id)? _deleteFn;

  LaporanCubit(
    this.db, {
    OfflineImageCacheService? imageCache,
    Future<List<Laporan>> Function()? getAllFn,
    Future<Laporan> Function(int id)? getByIdFn,
    Future<Laporan> Function(Laporan laporan, {File? fotoFile})? createFn,
    Future<Laporan> Function(int id, Laporan laporan, {File? fotoFile})?
        updateFn,
    Future<void> Function(int id)? deleteFn,
  })  : _imageCache = imageCache ?? OfflineImageCacheService.instance,
        _getAllFn = getAllFn,
        _getByIdFn = getByIdFn,
        _createFn = createFn,
        _updateFn = updateFn,
        _deleteFn = deleteFn,
        super(const LaporanState());

  /// Membaca cache SQLite lebih dulu agar data tampil saat offline, lalu sinkron dari server.
  Future<void> loadReports() async {
    if (state.reports.isEmpty) {
      final cached = await db.getReports();
      final lastSync = await db.getLastSync(_syncKey);
      emit(
        state.copyWith(
          reports: cached,
          lastSync: lastSync,
          isLoading: cached.isEmpty,
        ),
      );
    }
    await syncReports();
  }

  /// Menyinkronkan daftar laporan terbaru dari server ke SQLite & cache gambar lokal.
  Future<void> syncReports({bool notify = false}) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, isLoading: state.isLoading));

    try {
      final previousReports = await db.getReports();
      final prevById = {
        for (final r in previousReports)
          if (r.id != null) r.id!: r,
      };

      final fetched = await (_getAllFn?.call() ?? LaporanService.getAll());
      final initialReports = <Laporan>[];
      for (final report in fetched) {
        final prev = report.id != null ? prevById[report.id!] : null;
        final reusablePath =
            prev?.foto == report.foto ? prev?.localFoto : null;
        final existingPath = await _imageCache.resolveExistingCachedPath(
          report.foto,
          existingLocalPath: reusablePath,
        );
        initialReports.add(
          existingPath != null
              ? report.copyWith(localFoto: existingPath)
              : report,
        );
      }

      final now = DateTime.now();
      await db.replaceReports(initialReports);
      await db.saveLastSync(now, _syncKey);

      if (isClosed) return;
      emit(
        state.copyWith(
          reports: initialReports,
          isOffline: false,
          lastSync: now,
          message: notify ? 'Data laporan berhasil disinkronkan' : null,
        ),
      );

      final pendingImages = initialReports.where(
        (r) =>
            r.foto != null &&
            r.foto!.isNotEmpty &&
            (r.localFoto == null || r.localFoto!.isEmpty),
      );

      await _imageCache.runBounded<Laporan>(
        pendingImages,
        (report) async {
          final localPath = await _imageCache.cacheImageFromUrl(report.foto);
          if (localPath == null || isClosed) return;

          final idx = state.reports.indexWhere(
            (r) =>
                (report.id != null && r.id == report.id) ||
                (report.id == null &&
                    r.foto == report.foto &&
                    r.judul == report.judul),
          );
          if (idx == -1) return;
          final current = state.reports[idx];
          if (current.foto != report.foto) return;

          final updated = current.copyWith(localFoto: localPath);
          await db.saveReport(updated);
          if (isClosed) return;

          emit(
            state.copyWith(
              reports: _replaceReport(updated),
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

      final activePaths = state.reports
          .map((r) => r.localFoto)
          .whereType<String>()
          .toSet();
      final obsoletePaths = previousReports
          .map((r) => r.localFoto)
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
          errorText: state.reports.isEmpty ? msg : null,
        ),
      );
    }
  }

  /// Memuat detail laporan terbaru dari server atau fallback ke cache SQLite saat offline.
  Future<void> loadReportDetail(int id) async {
    try {
      final existing = await db.getReport(id);
      final oldLocalPath = existing?.localFoto;
      final report = await (_getByIdFn?.call(id) ?? LaporanService.getById(id));
      final localPath = await _imageCache.cacheImageFromUrl(
        report.foto,
        existingLocalPath: existing?.foto == report.foto ? oldLocalPath : null,
      );
      final resolved =
          localPath != null ? report.copyWith(localFoto: localPath) : report;
      await db.saveReport(resolved);
      await _deleteIfUnused(
        oldLocalPath,
        keepPath: resolved.localFoto,
        exceptId: id,
      );
      if (isClosed) return;
      emit(state.copyWith(reports: _replaceReport(resolved), isOffline: false));
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        final cached = await db.getReport(id);
        if (isClosed) return;
        emit(
          state.copyWith(
            reports: cached == null ? state.reports : _replaceReport(cached),
            isOffline: true,
          ),
        );
        return;
      }
      if (e.statusCode == 404) {
        final existing = await db.getReport(id);
        await db.deleteReport(id);
        await _deleteIfUnused(existing?.localFoto, exceptId: id);
      }
      if (isClosed) return;
      emit(state.copyWith(message: e.message, isError: true));
    } catch (_) {
      final cached = await db.getReport(id);
      if (isClosed) return;
      emit(
        state.copyWith(
          reports: cached == null ? state.reports : _replaceReport(cached),
          isOffline: true,
        ),
      );
    }
  }

  /// Membuat laporan baru (termasuk upload foto opsional) dan menyimpannya ke SQLite.
  Future<bool> createReport(Laporan laporan, {File? fotoFile}) async {
    emit(state.copyWith(isSaving: true));
    try {
      final created = await (_createFn?.call(laporan, fotoFile: fotoFile) ??
          LaporanService.create(laporan, fotoFile: fotoFile));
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
      await db.saveReport(saved);
      if (isClosed) return true;
      emit(
        state.copyWith(
          reports: [saved, ...state.reports],
          message: 'Laporan berhasil dibuat',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Memperbarui laporan (termasuk edit foto opsional) dan menyimpannya ke SQLite.
  Future<bool> updateReport(int id, Laporan laporan, {File? fotoFile}) async {
    emit(state.copyWith(isSaving: true));
    try {
      final previous = await db.getReport(id);
      final updated = await (_updateFn?.call(id, laporan, fotoFile: fotoFile) ??
          LaporanService.update(id, laporan, fotoFile: fotoFile));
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
      await db.saveReport(saved);
      await _deleteIfUnused(
        previous?.localFoto,
        keepPath: saved.localFoto,
        exceptId: id,
      );
      if (isClosed) return true;
      emit(
        state.copyWith(
          reports: _replaceReport(saved),
          message: 'Laporan berhasil diperbarui',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Menghapus laporan dari server dan cache SQLite.
  Future<bool> deleteReport(int id) async {
    emit(state.copyWith(isSaving: true));
    try {
      final existing = await db.getReport(id);
      await (_deleteFn?.call(id) ?? LaporanService.delete(id));
      await db.deleteReport(id);
      await _deleteIfUnused(existing?.localFoto, exceptId: id);
      if (isClosed) return true;
      emit(
        state.copyWith(
          reports: state.reports.where((r) => r.id != id).toList(),
          message: 'Laporan berhasil dihapus',
        ),
      );
      return true;
    } catch (e) {
      if (!isClosed) _emitActionError(e);
      return false;
    }
  }

  /// Menghapus cache laporan & gambar lokal saat logout.
  Future<void> clear() async {
    final existing = await db.getReports();
    final paths = <String?>{
      for (final r in existing) r.localFoto,
      for (final r in state.reports) r.localFoto,
    };
    await db.clearReports();
    await db.deleteSetting(_syncKey);
    await _imageCache.deleteCachedImages(paths);
    if (!isClosed) {
      emit(const LaporanState());
    }
  }

  Future<void> _deleteIfUnused(
    String? candidatePath, {
    String? keepPath,
    int? exceptId,
  }) async {
    if (candidatePath == null || candidatePath.isEmpty) return;
    if (candidatePath == keepPath) return;
    final usedElsewhere = state.reports.any(
      (r) => r.id != exceptId && r.localFoto == candidatePath,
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
            ? 'Tidak ada koneksi. Tambah, ubah, dan hapus laporan hanya bisa dilakukan saat online.'
            : msg,
        isError: true,
      ),
    );
  }

  List<Laporan> _replaceReport(Laporan updated) {
    final exists = state.reports.any((r) => r.id == updated.id);
    if (!exists) return [updated, ...state.reports];
    return state.reports.map((r) => r.id == updated.id ? updated : r).toList();
  }
}
