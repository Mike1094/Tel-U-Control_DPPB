import 'laporan.dart';

/// Tingkat urgensi hasil klasifikasi model Support Vector Machine (LinearSVC)
enum SvmUrgency {
  critical(
    key: 'critical',
    label: 'Critical (Darurat)',
    shortBadge: 'Siaga 1',
    slaHours: 4,
    slaLabel: 'Maksimal 4 Jam',
    shortSlaLabel: 'SLA <= 4 Jam',
    autoAssign: 'Prioritas Puncak · Teknisi Siaga & Satpam',
    fieldInstruction:
        'Segera amankan perimeter, putus MCB/katup terkait, dan kawal teknisi siaga.',
    priorityRank: 1,
  ),
  high(
    key: 'high',
    label: 'High (Tinggi)',
    shortBadge: 'Siaga 2',
    slaHours: 24,
    slaLabel: 'Maksimal 24 Jam (1 Hari)',
    shortSlaLabel: 'SLA <= 24 Jam',
    autoAssign: 'Prioritas Tinggi · Antrian Utama Direktorat Aset',
    fieldInstruction:
        'Verifikasi kondisi ruangan dan beri tanda peringatan sementara hingga teknisi tiba.',
    priorityRank: 2,
  ),
  medium(
    key: 'medium',
    label: 'Medium (Sedang)',
    shortBadge: 'Normal',
    slaHours: 48,
    slaLabel: 'Maksimal 48 Jam (2 Hari)',
    shortSlaLabel: 'SLA <= 48 Jam',
    autoAssign: 'Prioritas Normal · Giliran Kerja Harian Teknisi',
    fieldInstruction:
        'Catat dalam log patroli harian untuk verifikasi berkala bersama unit terkait.',
    priorityRank: 3,
  ),
  low(
    key: 'low',
    label: 'Low (Rendah)',
    shortBadge: 'Rutin',
    slaHours: 72,
    slaLabel: 'Maksimal 72 Jam (3 Hari)',
    shortSlaLabel: 'SLA <= 72 Jam',
    autoAssign: 'Prioritas Rendah · Jadwal Pemeliharaan Berkala',
    fieldInstruction:
        'Tidak membahayakan aktivitas; pantau sesuai jadwal pemeliharaan rutin.',
    priorityRank: 4,
  );

  const SvmUrgency({
    required this.key,
    required this.label,
    required this.shortBadge,
    required this.slaHours,
    required this.slaLabel,
    required this.shortSlaLabel,
    required this.autoAssign,
    required this.fieldInstruction,
    required this.priorityRank,
  });

  final String key;
  final String label;
  final String shortBadge;
  final int slaHours;
  final String slaLabel;
  final String shortSlaLabel;
  final String autoAssign;
  final String fieldInstruction;
  final int priorityRank;
}

/// Output hasil inferensi teks oleh prototipe TF-IDF + LinearSVC
class SvmClassificationResult {
  final String category;
  final SvmUrgency urgency;
  final double confidence;
  final List<String> keywords;
  final int inferenceMs;

  const SvmClassificationResult({
    required this.category,
    required this.urgency,
    required this.confidence,
    required this.keywords,
    required this.inferenceMs,
  });
}

/// Tiket laporan kerusakan beserta hasil klasifikasi SVM dan perhitungan SLA dinamis
class SvmTicket {
  final String ticketCode;
  final bool isLive;
  final String sourceLabel;
  final String title;
  final String description;
  final String location;
  final String reporterName;
  final String status;
  final String category;
  final SvmUrgency urgency;
  final DateTime slaDeadline;
  final String slaRemainingLabel;
  final int slaProgressPct;
  final String slaState;
  final double confidence;
  final List<String> keywords;
  final String autoAssign;
  final String fieldInstruction;
  final DateTime createdAt;
  final Laporan? sourceLaporan;

  const SvmTicket({
    required this.ticketCode,
    required this.isLive,
    required this.sourceLabel,
    required this.title,
    required this.description,
    required this.location,
    required this.reporterName,
    required this.status,
    required this.category,
    required this.urgency,
    required this.slaDeadline,
    required this.slaRemainingLabel,
    required this.slaProgressPct,
    required this.slaState,
    required this.confidence,
    required this.keywords,
    required this.autoAssign,
    required this.fieldInstruction,
    required this.createdAt,
    this.sourceLaporan,
  });
}

/// Ringkasan metrik performa model SVM dan pemenuhan SLA
class SvmSlaSummary {
  final double fulfillmentRate;
  final int activeCritical;
  final int nearBreach;
  final int avgInferenceMs;
  final double modelAccuracy;
  final double modelPrecision;
  final double modelRecall;
  final double modelF1;

  const SvmSlaSummary({
    required this.fulfillmentRate,
    required this.activeCritical,
    required this.nearBreach,
    required this.avgInferenceMs,
    required this.modelAccuracy,
    required this.modelPrecision,
    required this.modelRecall,
    required this.modelF1,
  });
}

/// Dataset gabungan laporan aktual + tiket simulasi SVM untuk dasbor Satpam
class SvmDashboardDataset {
  final List<SvmTicket> allTickets;
  final List<SvmTicket> priorityTickets;
  final Map<SvmUrgency, int> urgencyCounts;
  final Map<String, int> categoryCounts;
  final Map<String, int> statusCounts;
  final Map<String, int> liveStatusCounts;
  final int liveCount;
  final int dummyCount;
  final SvmSlaSummary slaSummary;

  const SvmDashboardDataset({
    required this.allTickets,
    required this.priorityTickets,
    required this.urgencyCounts,
    required this.categoryCounts,
    required this.statusCounts,
    required this.liveStatusCounts,
    required this.liveCount,
    required this.dummyCount,
    required this.slaSummary,
  });
}
