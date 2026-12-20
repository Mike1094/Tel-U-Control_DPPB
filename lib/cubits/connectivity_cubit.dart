import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Memantau status jaringan (true = terhubung ke jaringan, false = offline).
class ConnectivityCubit extends Cubit<bool> {
  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  ConnectivityCubit({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity(),
        super(true);

  /// Mulai memantau perubahan konektivitas perangkat.
  Future<void> startMonitoring() async {
    try {
      _update(await _connectivity.checkConnectivity());
      _subscription = _connectivity.onConnectivityChanged.listen(_update);
    } catch (_) {
      // Abaikan jika plugin connectivity tidak tersedia (misal pada test headless).
    }
  }

  void _update(List<ConnectivityResult> results) {
    final isOnline = results.any((r) => r != ConnectivityResult.none);
    emit(isOnline);
  }

  /// Mengubah status konektivitas secara eksplisit (berguna untuk pengujian).
  void updateStatus(bool isOnline) => emit(isOnline);

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
