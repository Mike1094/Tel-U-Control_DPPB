import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/lost_found.dart';
import '../services/api_service.dart';
import '../services/local_db.dart';
import '../services/lost_found_service.dart';
import 'lost_found_state.dart';

/// Mengelola CRUD dan cache SQLite offline-first modul Lost & Found.
class LostFoundCubit extends Cubit<LostFoundState> {
  static const String _syncKey = 'lost_found_last_sync';

  final LocalDb db;
  final Future<List<LostFound>> Function()? _getAllFn;
  final Future<LostFound> Function(int id)? _getByIdFn;
  final Future<LostFound> Function(LostFound item, {File? fotoFile})? _createFn;
  final Future<LostFound> Function(int id, LostFound item, {File? fotoFile})?
      _updateFn;
  final Future<void> Function(int id)? _deleteFn;

  LostFoundCubit(
    this.db, {
    Future<List<LostFound>> Function()? getAllFn,
    Future<LostFound> Function(int id)? getByIdFn,
    Future<LostFound> Function(LostFound item, {File? fotoFile})? createFn,
    Future<LostFound> Function(int id, LostFound item, {File? fotoFile})?
        updateFn,
    Future<void> Function(int id)? deleteFn,
  })  : _getAllFn = getAllFn,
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

  /// Menyinkronkan daftar Lost & Found terbaru dari server ke SQLite.
  Future<void> syncItems({bool notify = false}) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, isLoading: state.isLoading));

    try {
      final items = await (_getAllFn?.call() ?? LostFoundService.getAll());
      final now = DateTime.now();

      await db.replaceLostFound(items);
      await db.saveLastSync(now, _syncKey);

      emit(
        state.copyWith(
          items: items,
          isOffline: false,
          lastSync: now,
          message: notify ? 'Data Lost & Found berhasil disinkronkan' : null,
        ),
      );
    } catch (e) {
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
      final item = await (_getByIdFn?.call(id) ?? LostFoundService.getById(id));
      await db.saveLostFound(item);
      emit(state.copyWith(items: _replaceItem(item), isOffline: false));
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        final cached = await db.getLostFoundItem(id);
        emit(
          state.copyWith(
            items: cached == null ? state.items : _replaceItem(cached),
            isOffline: true,
          ),
        );
        return;
      }
      if (e.statusCode == 404) {
        await db.deleteLostFound(id);
      }
      emit(state.copyWith(message: e.message, isError: true));
    } catch (_) {
      final cached = await db.getLostFoundItem(id);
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
      await db.saveLostFound(created);
      emit(
        state.copyWith(
          items: [created, ...state.items],
          message: 'Data berhasil dibuat',
        ),
      );
      return true;
    } catch (e) {
      _emitActionError(e);
      return false;
    }
  }

  /// Mengubah data Lost & Found (termasuk edit foto opsional).
  Future<bool> updateItem(int id, LostFound item, {File? fotoFile}) async {
    emit(state.copyWith(isSaving: true));
    try {
      final updated = await (_updateFn?.call(id, item, fotoFile: fotoFile) ??
          LostFoundService.update(id, item, fotoFile: fotoFile));
      await db.saveLostFound(updated);
      emit(
        state.copyWith(
          items: _replaceItem(updated),
          message: 'Data berhasil diperbarui',
        ),
      );
      return true;
    } catch (e) {
      _emitActionError(e);
      return false;
    }
  }

  /// Menghapus data Lost & Found dari server dan cache SQLite.
  Future<bool> deleteItem(int id) async {
    emit(state.copyWith(isSaving: true));
    try {
      await (_deleteFn?.call(id) ?? LostFoundService.delete(id));
      await db.deleteLostFound(id);
      emit(
        state.copyWith(
          items: state.items.where((i) => i.id != id).toList(),
          message: 'Data berhasil dihapus',
        ),
      );
      return true;
    } catch (e) {
      _emitActionError(e);
      return false;
    }
  }

  /// Menghapus cache Lost & Found saat logout.
  Future<void> clear() async {
    await db.clearLostFound();
    await db.deleteSetting(_syncKey);
    emit(const LostFoundState());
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
