import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/laporan.dart';
import '../services/api_service.dart';
import '../services/laporan_service.dart';
import '../services/local_db.dart';
import 'laporan_state.dart';

/// Mengelola CRUD dan cache SQLite offline-first Laporan Kerusakan Fasilitas.
class LaporanCubit extends Cubit<LaporanState> {
  static const String _syncKey = 'reports_last_sync';

  final LocalDb db;
  final Future<List<Laporan>> Function()? _getAllFn;
  final Future<Laporan> Function(int id)? _getByIdFn;
  final Future<Laporan> Function(Laporan laporan, {File? fotoFile})? _createFn;
  final Future<Laporan> Function(int id, Laporan laporan, {File? fotoFile})?
      _updateFn;
  final Future<void> Function(int id)? _deleteFn;

  LaporanCubit(
    this.db, {
    Future<List<Laporan>> Function()? getAllFn,
    Future<Laporan> Function(int id)? getByIdFn,
    Future<Laporan> Function(Laporan laporan, {File? fotoFile})? createFn,
    Future<Laporan> Function(int id, Laporan laporan, {File? fotoFile})?
        updateFn,
    Future<void> Function(int id)? deleteFn,
  })  : _getAllFn = getAllFn,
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

  /// Menyinkronkan daftar laporan terbaru dari server ke SQLite.
  Future<void> syncReports({bool notify = false}) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, isLoading: state.isLoading));

    try {
      final reports = await (_getAllFn?.call() ?? LaporanService.getAll());
      final now = DateTime.now();

      await db.replaceReports(reports);
      await db.saveLastSync(now, _syncKey);

      emit(
        state.copyWith(
          reports: reports,
          isOffline: false,
          lastSync: now,
          message: notify ? 'Data laporan berhasil disinkronkan' : null,
        ),
      );
    } catch (e) {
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
      final report = await (_getByIdFn?.call(id) ?? LaporanService.getById(id));
      await db.saveReport(report);
      emit(state.copyWith(reports: _replaceReport(report), isOffline: false));
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        final cached = await db.getReport(id);
        emit(
          state.copyWith(
            reports: cached == null ? state.reports : _replaceReport(cached),
            isOffline: true,
          ),
        );
        return;
      }
      if (e.statusCode == 404) {
        await db.deleteReport(id);
      }
      emit(state.copyWith(message: e.message, isError: true));
    } catch (_) {
      final cached = await db.getReport(id);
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
      await db.saveReport(created);
      emit(
        state.copyWith(
          reports: [created, ...state.reports],
          message: 'Laporan berhasil dibuat',
        ),
      );
      return true;
    } catch (e) {
      _emitActionError(e);
      return false;
    }
  }

  /// Memperbarui laporan (termasuk edit foto opsional) dan menyimpannya ke SQLite.
  Future<bool> updateReport(int id, Laporan laporan, {File? fotoFile}) async {
    emit(state.copyWith(isSaving: true));
    try {
      final updated = await (_updateFn?.call(id, laporan, fotoFile: fotoFile) ??
          LaporanService.update(id, laporan, fotoFile: fotoFile));
      await db.saveReport(updated);
      emit(
        state.copyWith(
          reports: _replaceReport(updated),
          message: 'Laporan berhasil diperbarui',
        ),
      );
      return true;
    } catch (e) {
      _emitActionError(e);
      return false;
    }
  }

  /// Menghapus laporan dari server dan cache SQLite.
  Future<bool> deleteReport(int id) async {
    emit(state.copyWith(isSaving: true));
    try {
      await (_deleteFn?.call(id) ?? LaporanService.delete(id));
      await db.deleteReport(id);
      emit(
        state.copyWith(
          reports: state.reports.where((r) => r.id != id).toList(),
          message: 'Laporan berhasil dihapus',
        ),
      );
      return true;
    } catch (e) {
      _emitActionError(e);
      return false;
    }
  }

  /// Menghapus cache laporan saat logout.
  Future<void> clear() async {
    await db.clearReports();
    await db.deleteSetting(_syncKey);
    emit(const LaporanState());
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
