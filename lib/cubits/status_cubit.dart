import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/gate.dart';
import '../models/traffic_update.dart';
import '../services/api_service.dart';
import '../services/gate_service.dart';
import '../services/local_db.dart';
import '../services/offline_image_cache.dart';
import '../services/traffic_service.dart';
import 'status_state.dart';

/// Mengelola data Pintu Gerbang & Info Lalu Lintas secara offline-first dengan SQLite.
class StatusCubit extends Cubit<StatusState> {
  static const String _syncKey = 'status_last_sync';

  final LocalDb db;
  final OfflineImageCacheService _imageCache;
  final Future<Map<String, dynamic>> Function()? _getGateSummaryFn;
  final Future<Map<String, dynamic>> Function()? _getTrafficSummaryFn;

  StatusCubit(
    this.db, {
    OfflineImageCacheService? imageCache,
    Future<Map<String, dynamic>> Function()? getGateSummaryFn,
    Future<Map<String, dynamic>> Function()? getTrafficSummaryFn,
  })  : _imageCache = imageCache ?? OfflineImageCacheService.instance,
        _getGateSummaryFn = getGateSummaryFn,
        _getTrafficSummaryFn = getTrafficSummaryFn,
        super(const StatusState());

  /// Membaca cache gerbang & lalu lintas dari SQLite lebih dulu, lalu menyinkronkan ke server.
  Future<void> loadStatus() async {
    if (state.gates.isEmpty && state.trafficUpdates.isEmpty) {
      final cachedGates = await db.getGates();
      final cachedGateSummary = await db.getGateSummary();
      final cachedTraffic = await db.getTrafficUpdates();
      final cachedTrafficSummary = await db.getTrafficSummary();
      final lastSync = await db.getLastSync(_syncKey);

      emit(
        state.copyWith(
          gates: cachedGates,
          gateSummary: cachedGateSummary,
          trafficUpdates: cachedTraffic,
          trafficSummary: cachedTrafficSummary,
          lastSync: lastSync,
          isLoading: cachedGates.isEmpty && cachedTraffic.isEmpty,
        ),
      );
    }
    await syncStatus();
  }

  /// Menyinkronkan status gerbang dan lalu lintas terbaru dari server ke SQLite & cache gambar.
  Future<void> syncStatus({bool notify = false}) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, isLoading: state.isLoading));

    try {
      final previousTraffic = await db.getTrafficUpdates();
      final prevById = {
        for (final u in previousTraffic)
          if (u.id != null) u.id!: u,
      };

      final results = await Future.wait([
        _getGateSummaryFn?.call() ?? GateService.getSummary(),
        _getTrafficSummaryFn?.call() ?? TrafficService.getLatestSummary(),
      ]);

      final gateRes = results[0];
      final trafficRes = results[1];

      final gates = List<Gate>.from(gateRes['gates'] ?? []);
      final gateSummary = Map<String, dynamic>.from(gateRes['summary'] ?? {});
      final updates = List<TrafficUpdate>.from(trafficRes['latest'] ?? []);
      final trafficSummary =
          Map<String, dynamic>.from(trafficRes['summary'] ?? {});

      final initialUpdates = <TrafficUpdate>[];
      for (final update in updates) {
        final prev = update.id != null ? prevById[update.id!] : null;
        final reusablePath =
            prev?.image == update.image ? prev?.localImage : null;
        final existingPath = await _imageCache.resolveExistingCachedPath(
          update.image,
          existingLocalPath: reusablePath,
        );
        initialUpdates.add(
          existingPath != null
              ? update.copyWith(localImage: existingPath)
              : update,
        );
      }

      final now = DateTime.now();
      await db.replaceGates(gates, gateSummary);
      await db.replaceTrafficUpdates(initialUpdates, trafficSummary);
      await db.saveLastSync(now, _syncKey);

      if (isClosed) return;
      emit(
        state.copyWith(
          gates: gates,
          gateSummary: gateSummary,
          trafficUpdates: initialUpdates,
          trafficSummary: trafficSummary,
          isOffline: false,
          lastSync: now,
          message: notify ? 'Status gerbang & lalu lintas diperbarui' : null,
        ),
      );

      final pendingImages = initialUpdates.where(
        (u) =>
            u.image != null &&
            u.image!.isNotEmpty &&
            (u.localImage == null || u.localImage!.isEmpty),
      );

      await _imageCache.runBounded<TrafficUpdate>(
        pendingImages,
        (update) async {
          final localPath = await _imageCache.cacheImageFromUrl(update.image);
          if (localPath == null || isClosed) return;

          final idx = state.trafficUpdates.indexWhere(
            (u) =>
                (update.id != null && u.id == update.id) ||
                (update.id == null &&
                    u.image == update.image &&
                    u.location == update.location),
          );
          if (idx == -1) return;
          final current = state.trafficUpdates[idx];
          if (current.image != update.image) return;

          final updated = current.copyWith(localImage: localPath);
          await db.saveTrafficUpdate(updated);
          if (isClosed) return;

          final nextList = List<TrafficUpdate>.from(state.trafficUpdates);
          nextList[idx] = updated;
          emit(
            state.copyWith(
              trafficUpdates: nextList,
              isLoading: state.isLoading,
              isSyncing: state.isSyncing,
              isOffline: state.isOffline,
              errorText: state.errorText,
            ),
          );
        },
        concurrency: 4,
      );

      final activePaths = state.trafficUpdates
          .map((u) => u.localImage)
          .whereType<String>()
          .toSet();
      final obsoletePaths = previousTraffic
          .map((u) => u.localImage)
          .whereType<String>()
          .where((path) => path.isNotEmpty && !activePaths.contains(path));
      await _imageCache.deleteCachedImages(obsoletePaths);
    } catch (e) {
      if (isClosed) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      final isNetworkErr = e is! ApiException || e.statusCode == 0;
      final hasCache =
          state.gates.isNotEmpty || state.trafficUpdates.isNotEmpty;
      emit(
        state.copyWith(
          isOffline: isNetworkErr ? true : null,
          errorText: !hasCache ? msg : null,
        ),
      );
    }
  }
}
