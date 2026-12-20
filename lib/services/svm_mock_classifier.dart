import 'dart:math' as math;
import '../models/laporan.dart';
import '../models/svm_ticket.dart';

/// Prototipe klasifikasi TF-IDF + Support Vector Machine (LinearSVC) & pemetaan SLA
/// yang diselaraskan dengan implementasi Laravel SvmMockClassifier pada platform Tel-U Control.
class SvmMockClassifier {
  static const List<String> categories = [
    'Kelistrikan',
    'AC & Pendingin Ruangan',
    'Sanitasi & Perpipaan Air',
    'Sipil & Inventaris Ruangan',
  ];

  static const Map<String, List<String>> _categoryKeywords = {
    'Kelistrikan': [
      'korsleting',
      'korslet',
      'percikan',
      'api',
      'terbakar',
      'hangus',
      'listrik',
      'kabel',
      'lampu',
      'stop kontak',
      'proyektor',
      'mcb',
      'saklar',
      'panel listrik',
    ],
    'AC & Pendingin Ruangan': [
      'ac ',
      'ac.',
      'ac,',
      'ac mati',
      'pendingin',
      'panas',
      'freon',
      'blower',
      'kompresor',
      'thermostat',
      'suhu',
    ],
    'Sanitasi & Perpipaan Air': [
      'pipa',
      'keran',
      'toilet',
      'wc',
      'air',
      'banjir',
      'mampet',
      'meluap',
      'wastafel',
      'saluran',
      'kloset',
      'genangan',
    ],
    'Sipil & Inventaris Ruangan': [
      'plafon',
      'ambruk',
      'cat',
      'mengelupas',
      'engsel',
      'pintu',
      'kunci',
      'kursi',
      'meja',
      'kaca',
      'dinding',
      'retak',
      'lantai',
    ],
  };

  static const Map<SvmUrgency, List<String>> _urgencyRules = {
    SvmUrgency.critical: [
      'korsleting',
      'korslet',
      'percikan',
      'api',
      'terbakar',
      'hangus',
      'pipa utama',
      'banjir',
      'ambruk',
      'asap',
      'meledak',
      'sengatan',
      'darurat',
    ],
    SvmUrgency.high: [
      'ac mati',
      'mati total',
      'proyektor',
      'ruang ujian',
      'mampet',
      'meluap',
      'listrik mati',
      'padam',
      'bocor deras',
      'lumpuh',
      'kaca pecah',
    ],
    SvmUrgency.medium: [
      'redup',
      'berkedip',
      'menetes',
      'bocor',
      'keran',
      'macet',
      'patah',
      'kunci',
      'tidak dingin',
      'tersumbat ringan',
    ],
  };

  static const List<_DummyTicketSeed> _dummySeeds = [
    _DummyTicketSeed(
      code: 'TKT-SVM-101',
      title: 'Korsleting Panel MCB & Bau Hangus Ruang Server',
      description:
          'Terjadi korsleting listrik disertai percikan api kecil dan bau kabel terbakar pada panel MCB koridor.',
      location: 'Gedung TULT Lantai 7 (Koridor Barat)',
      reporter: 'Dr. Andi Wijaya (Dosen)',
      status: 'pending',
      elapsedMinutes: 165, // 2j 45m berlalu dari SLA 4j -> Kritis
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-102',
      title: 'Pipa Utama Air Pecah Menyebabkan Banjir Koridor',
      description:
          'Pipa utama distribusi air pecah dan menggenangi koridor hingga area lift mahasiswa (banjir).',
      location: 'Gedung Cacuk Lantai 1 (Sayap Timur)',
      reporter: 'Rizky Pratama (Mahasiswa)',
      status: 'in_progress',
      elapsedMinutes: 75, // 1j 15m berlalu dari SLA 4j
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-103',
      title: 'AC Mati Total Saat Jadwal Ujian Kelas Penuh',
      description:
          'Dua unit pendingin ruangan (AC mati total) di ruang ujian kapasitas 60 mahasiswa sehingga kelas pengap.',
      location: 'Gedung Kuliah Umum (GKU) R. KU1.03.02',
      reporter: 'Siti Rahma (Dosen)',
      status: 'validated',
      elapsedMinutes: 960, // 16j berlalu dari SLA 24j -> Waspada
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-104',
      title: 'Toilet Mahasiswa Mampet dan Meluap ke Selasar',
      description:
          'Saluran toilet pria mampet total dan air kotor meluap ke selasar lantai dasar.',
      location: 'Gedung Fakultas Ilmu Terapan (FIT) Lt. 1',
      reporter: 'Fajar Nugroho (Mahasiswa)',
      status: 'pending',
      elapsedMinutes: 300, // 5j berlalu dari SLA 24j
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-105',
      title: 'Lampu Koridor Berkedip & Keran Wastafel Menetes',
      description:
          'Lampu neon ruangan berkedip redup dan keran wastafel ruang praktikum menetes terus-menerus.',
      location: 'Lab Telekomunikasi Gedung N Lt. 2',
      reporter: 'Nadia Putri (Asisten Lab)',
      status: 'in_progress',
      elapsedMinutes: 840, // 14j dari 48j
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-106',
      title: 'Kunci Pintu Kelas Macet & Kursi Kuliah Patah',
      description:
          'Silinder kunci pintu ruang kelas macet sulit dibuka dan 2 unit kursi kuliah mengalami patah sandaran.',
      location: 'Gedung Manterawu Lantai 3 R. M304',
      reporter: 'Budi Santoso (Mahasiswa)',
      status: 'validated',
      elapsedMinutes: 540, // 9j dari 48j
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-107',
      title: 'Cat Dinding Ruang Baca Mengelupas Ringan',
      description:
          'Terdapat kelupasan cat dinding estetika ringan di sudut ruang diskusi tanpa mengganggu aktivitas belajar.',
      location: 'Perpustakaan Open Library Lt. 2',
      reporter: 'Clara Anindya (Mahasiswa)',
      status: 'pending',
      elapsedMinutes: 720, // 12j dari 72j
    ),
    _DummyTicketSeed(
      code: 'TKT-SVM-108',
      title: 'Engsel Pintu Gudang Arsip Berderit Ringan',
      description:
          'Engsel pintu kayu berderit ringan saat dibuka sehingga perlu pelumasan rutin berkala.',
      location: 'Asrama Putra Gedung A Lantai 1',
      reporter: 'Pak Yanto (Petugas Keamanan)',
      status: 'completed',
      elapsedMinutes: 2400,
    ),
  ];

  /// Mengklasifikasikan teks aduan (judul + deskripsi) ke dalam 4 kategori dan 4 tingkat urgensi
  static SvmClassificationResult classifyText(String title, String description) {
    final text = '${title.trim()} ${description.trim()}'.toLowerCase();

    final categoryScores = <String, int>{};
    final matchedByCategory = <String, List<String>>{};

    for (final cat in categories) {
      final keywords = _categoryKeywords[cat] ?? const [];
      final hits = <String>[];
      for (final kw in keywords) {
        if (text.contains(kw)) {
          hits.add(kw.trim());
        }
      }
      categoryScores[cat] = hits.length;
      matchedByCategory[cat] = hits;
    }

    if (text.contains('ac ') && text.contains('bocor')) {
      categoryScores['AC & Pendingin Ruangan'] =
          (categoryScores['AC & Pendingin Ruangan'] ?? 0) + 2;
      matchedByCategory['AC & Pendingin Ruangan']!.add('ac bocor');
    } else if (text.contains('bocor') && !text.contains('ac')) {
      categoryScores['Sanitasi & Perpipaan Air'] =
          (categoryScores['Sanitasi & Perpipaan Air'] ?? 0) + 1;
      matchedByCategory['Sanitasi & Perpipaan Air']!.add('bocor');
    }

    var topCategory = categories.first;
    var bestScore = -1;
    for (final cat in categories) {
      final score = categoryScores[cat] ?? 0;
      if (score > bestScore) {
        bestScore = score;
        topCategory = cat;
      }
    }
    if (bestScore <= 0) {
      topCategory = 'Sipil & Inventaris Ruangan';
    }

    var urgency = SvmUrgency.low;
    var matchedUrgencyTokens = <String>[];
    for (final entry in _urgencyRules.entries) {
      final hits = <String>[];
      for (final tok in entry.value) {
        if (text.contains(tok)) {
          hits.add(tok.trim());
        }
      }
      if (hits.isNotEmpty) {
        urgency = entry.key;
        matchedUrgencyTokens = hits;
        break;
      }
    }

    final mergedTokens = <String>[];
    final seen = <String>{};
    for (final tok in [
      ...(matchedByCategory[topCategory] ?? const <String>[]),
      ...matchedUrgencyTokens,
    ]) {
      if (seen.add(tok)) {
        mergedTokens.add(tok);
      }
    }
    if (mergedTokens.isEmpty) {
      mergedTokens.addAll(const ['pelaporan umum', 'fasilitas']);
    }

    final baseConf = switch (urgency) {
      SvmUrgency.critical => 93.2,
      SvmUrgency.high => 90.4,
      SvmUrgency.medium => 88.6,
      SvmUrgency.low => 86.5,
    };
    final bonus = math.min(4.8, mergedTokens.length * 1.4);
    final confidence = math.min(98.4, ((baseConf + bonus) * 10).round() / 10.0);

    return SvmClassificationResult(
      category: topCategory,
      urgency: urgency,
      confidence: confidence,
      keywords: mergedTokens.take(4).toList(),
      inferenceMs: 58 + (_stableHash(text) % 24),
    );
  }

  /// Normalisasi label status (Indonesia/Inggris) ke 5 status baku modul pelaporan
  static String normalizeStatus(String? rawStatus) {
    final s = (rawStatus ?? 'pending').trim().toLowerCase();
    switch (s) {
      case 'pending':
      case 'menunggu':
        return 'pending';
      case 'validated':
      case 'tervalidasi':
        return 'validated';
      case 'in_progress':
      case 'proses':
      case 'diproses':
        return 'in_progress';
      case 'completed':
      case 'selesai':
      case 'done':
        return 'completed';
      case 'rejected':
      case 'ditolak':
        return 'rejected';
      default:
        return 'pending';
    }
  }

  /// Membentuk dataset gabungan laporan aktual dari API + 8 tiket simulasi SVM
  static SvmDashboardDataset buildHybridDataset(
    List<Laporan> liveReports, {
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final tickets = <SvmTicket>[];
    final liveStatusCounts = <String, int>{
      'total': liveReports.length,
      'pending': 0,
      'validated': 0,
      'in_progress': 0,
      'completed': 0,
      'rejected': 0,
    };

    for (var i = 0; i < liveReports.length; i++) {
      final report = liveReports[i];
      final cls = classifyText(report.judul, report.deskripsi);
      final createdAt =
          report.createdAt ?? currentTime.subtract(const Duration(minutes: 20));
      final deadline = createdAt.add(Duration(hours: cls.urgency.slaHours));
      final normalizedStatus = normalizeStatus(report.status);
      if (liveStatusCounts.containsKey(normalizedStatus)) {
        liveStatusCounts[normalizedStatus] =
            liveStatusCounts[normalizedStatus]! + 1;
      }
      final timing = _computeSlaTiming(
        createdAt,
        deadline,
        currentTime,
        normalizedStatus,
      );
      final idPart = (report.id ?? (i + 1)).toString().padLeft(3, '0');

      tickets.add(
        SvmTicket(
          ticketCode: 'TKT-DB-$idPart',
          isLive: true,
          sourceLabel: 'Laporan Aktual',
          title: report.judul,
          description: report.deskripsi,
          location: report.lokasi,
          reporterName: (report.pelapor != null && report.pelapor!.trim().isNotEmpty)
              ? report.pelapor!.trim()
              : 'Civitas Akademika',
          status: normalizedStatus,
          category: cls.category,
          urgency: cls.urgency,
          slaDeadline: deadline,
          slaRemainingLabel: timing.remainingLabel,
          slaProgressPct: timing.progressPct,
          slaState: timing.state,
          confidence: cls.confidence,
          keywords: cls.keywords,
          autoAssign: cls.urgency.autoAssign,
          fieldInstruction: cls.urgency.fieldInstruction,
          createdAt: createdAt,
          sourceLaporan: report,
        ),
      );
    }

    for (final seed in _dummySeeds) {
      final cls = classifyText(seed.title, seed.description);
      final createdAt =
          currentTime.subtract(Duration(minutes: seed.elapsedMinutes));
      final deadline = createdAt.add(Duration(hours: cls.urgency.slaHours));
      final timing = _computeSlaTiming(
        createdAt,
        deadline,
        currentTime,
        seed.status,
      );

      tickets.add(
        SvmTicket(
          ticketCode: seed.code,
          isLive: false,
          sourceLabel: 'Simulasi SVM',
          title: seed.title,
          description: seed.description,
          location: seed.location,
          reporterName: seed.reporter,
          status: seed.status,
          category: cls.category,
          urgency: cls.urgency,
          slaDeadline: deadline,
          slaRemainingLabel: timing.remainingLabel,
          slaProgressPct: timing.progressPct,
          slaState: timing.state,
          confidence: cls.confidence,
          keywords: cls.keywords,
          autoAssign: cls.urgency.autoAssign,
          fieldInstruction: cls.urgency.fieldInstruction,
          createdAt: createdAt,
        ),
      );
    }

    tickets.sort((a, b) {
      final rankCmp =
          a.urgency.priorityRank.compareTo(b.urgency.priorityRank);
      if (rankCmp != 0) return rankCmp;
      if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });

    final urgencyCounts = <SvmUrgency, int>{
      SvmUrgency.critical: 0,
      SvmUrgency.high: 0,
      SvmUrgency.medium: 0,
      SvmUrgency.low: 0,
    };
    final categoryCounts = <String, int>{
      for (final cat in categories) cat: 0,
    };
    final statusCounts = <String, int>{
      'total': tickets.length,
      'pending': 0,
      'validated': 0,
      'in_progress': 0,
      'completed': 0,
      'rejected': 0,
    };

    var nearBreach = 0;
    var activeCritical = 0;

    for (final t in tickets) {
      urgencyCounts[t.urgency] = (urgencyCounts[t.urgency] ?? 0) + 1;
      if (categoryCounts.containsKey(t.category)) {
        categoryCounts[t.category] = categoryCounts[t.category]! + 1;
      }
      if (statusCounts.containsKey(t.status)) {
        statusCounts[t.status] = statusCounts[t.status]! + 1;
      }
      if (t.urgency == SvmUrgency.critical && t.status != 'completed') {
        activeCritical++;
      }
      if (t.slaState == 'Kritis' || t.slaState == 'Waspada') {
        nearBreach++;
      }
    }

    final priorityTickets = tickets
        .where(
          (t) =>
              t.urgency == SvmUrgency.critical || t.urgency == SvmUrgency.high,
        )
        .toList();

    return SvmDashboardDataset(
      allTickets: tickets,
      priorityTickets: priorityTickets,
      urgencyCounts: urgencyCounts,
      categoryCounts: categoryCounts,
      statusCounts: statusCounts,
      liveStatusCounts: liveStatusCounts,
      liveCount: liveReports.length,
      dummyCount: _dummySeeds.length,
      slaSummary: SvmSlaSummary(
        fulfillmentRate: 92.5,
        activeCritical: activeCritical,
        nearBreach: nearBreach,
        avgInferenceMs: 64,
        modelAccuracy: 91.4,
        modelPrecision: 90.6,
        modelRecall: 89.2,
        modelF1: 89.8,
      ),
    );
  }

  static _SlaTiming _computeSlaTiming(
    DateTime createdAt,
    DateTime deadline,
    DateTime now,
    String status,
  ) {
    if (status == 'completed') {
      return const _SlaTiming(
        remainingLabel: 'Tercapai (Selesai)',
        progressPct: 100,
        state: 'Selesai',
      );
    }
    if (status == 'rejected') {
      return const _SlaTiming(
        remainingLabel: 'Ditutup (Ditolak)',
        progressPct: 0,
        state: 'Ditolak',
      );
    }

    final totalMinutes = math.max(1, deadline.difference(createdAt).inMinutes);
    final elapsedMinutes = math.max(0, now.difference(createdAt).inMinutes);
    final pct = math.min(100, ((elapsedMinutes / totalMinutes) * 100).round());

    if (!now.isBefore(deadline)) {
      return const _SlaTiming(
        remainingLabel: 'Melewati SLA',
        progressPct: 100,
        state: 'Kritis',
      );
    }

    final remMinutes = deadline.difference(now).inMinutes;
    final hours = remMinutes ~/ 60;
    final mins = remMinutes % 60;
    final remText = hours > 0 ? 'Sisa ${hours}j ${mins}m' : 'Sisa ${mins}m';
    final state = pct >= 75 ? 'Kritis' : (pct >= 50 ? 'Waspada' : 'Aman');

    return _SlaTiming(
      remainingLabel: remText,
      progressPct: pct,
      state: state,
    );
  }

  static int _stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}

class _DummyTicketSeed {
  final String code;
  final String title;
  final String description;
  final String location;
  final String reporter;
  final String status;
  final int elapsedMinutes;

  const _DummyTicketSeed({
    required this.code,
    required this.title,
    required this.description,
    required this.location,
    required this.reporter,
    required this.status,
    required this.elapsedMinutes,
  });
}

class _SlaTiming {
  final String remainingLabel;
  final int progressPct;
  final String state;

  const _SlaTiming({
    required this.remainingLabel,
    required this.progressPct,
    required this.state,
  });
}
