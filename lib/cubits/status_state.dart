import '../models/gate.dart';
import '../models/traffic_update.dart';

/// State status Pintu Gerbang & Lalu Lintas dengan dukungan cache SQLite offline-first.
class StatusState {
  final List<Gate> gates;
  final Map<String, dynamic> gateSummary;
  final List<TrafficUpdate> trafficUpdates;
  final Map<String, dynamic> trafficSummary;
  final bool isLoading;
  final bool isSyncing;
  final bool isOffline;
  final DateTime? lastSync;
  final String? errorText;
  final String? message;
  final bool isError;

  const StatusState({
    this.gates = const [],
    this.gateSummary = const {},
    this.trafficUpdates = const [],
    this.trafficSummary = const {},
    this.isLoading = false,
    this.isSyncing = false,
    this.isOffline = false,
    this.lastSync,
    this.errorText,
    this.message,
    this.isError = false,
  });

  StatusState copyWith({
    List<Gate>? gates,
    Map<String, dynamic>? gateSummary,
    List<TrafficUpdate>? trafficUpdates,
    Map<String, dynamic>? trafficSummary,
    bool isLoading = false,
    bool isSyncing = false,
    bool? isOffline,
    DateTime? lastSync,
    String? errorText,
    String? message,
    bool isError = false,
  }) {
    return StatusState(
      gates: gates ?? this.gates,
      gateSummary: gateSummary ?? this.gateSummary,
      trafficUpdates: trafficUpdates ?? this.trafficUpdates,
      trafficSummary: trafficSummary ?? this.trafficSummary,
      isLoading: isLoading,
      isSyncing: isSyncing,
      isOffline: isOffline ?? this.isOffline,
      lastSync: lastSync ?? this.lastSync,
      errorText: errorText,
      message: message,
      isError: isError,
    );
  }
}
