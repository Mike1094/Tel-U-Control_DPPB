import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/gate.dart';
import '../models/traffic_update.dart';
import '../services/api_service.dart';
import '../services/gate_service.dart';
import '../services/local_db.dart';
import '../services/traffic_service.dart';
import 'status_state.dart';

/// Mengelola data Pintu Gerbang & Info Lalu Lintas secara offline-first dengan SQLite.
class StatusCubit extends Cubit<StatusState> {
  static const String _syncKey = 'status_last_sync';

  final LocalDb db;
  final Future<Map<String, dynamic>> Function()? _getGateSummaryFn;
  final Future<Map<String, dynamic>> Function()? _getTrafficSummaryFn;

  StatusCubit(
    this.db, {
    Future<Map<String, dynamic>> Function()? getGateSummaryFn,
    Future<Map<String, dynamic>> Function()? getTrafficSummaryFn,
  })  : _getGateSummaryFn = getGateSummaryFn,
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

  /// Menyinkronkan status gerbang dan lalu lintas terbaru dari server ke SQLite.
  Future<void> syncStatus({bool notify = false}) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, isLoading: state.isLoading));

    try {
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
      final now = DateTime.now();

      await db.replaceGates(gates, gateSummary);
      await db.replaceTrafficUpdates(updates, trafficSummary);
      await db.saveLastSync(now, _syncKey);

      emit(
        state.copyWith(
          gates: gates,
          gateSummary: gateSummary,
          trafficUpdates: updates,
          trafficSummary: trafficSummary,
          isOffline: false,
          lastSync: now,
          message: notify ? 'Status gerbang & lalu lintas diperbarui' : null,
        ),
      );
    } catch (e) {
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
