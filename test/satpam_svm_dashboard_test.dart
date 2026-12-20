import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telu_control/models/laporan.dart';
import 'package:telu_control/models/svm_ticket.dart';
import 'package:telu_control/models/user.dart';
import 'package:telu_control/screens/laporan/satpam_laporan_dashboard_view.dart';
import 'package:telu_control/services/svm_mock_classifier.dart';

void main() {
  group('SvmMockClassifier unit tests', () {
    test('classifyText classifies all 4 categories and 4 urgencies accurately',
        () {
      final criticalElectric = SvmMockClassifier.classifyText(
        'Korsleting Panel MCB',
        'Terjadi percikan api dan bau hangus di ruang server',
      );
      expect(criticalElectric.category, 'Kelistrikan');
      expect(criticalElectric.urgency, SvmUrgency.critical);
      expect(criticalElectric.urgency.slaHours, 4);
      expect(criticalElectric.inferenceMs, inInclusiveRange(58, 81));

      final highAc = SvmMockClassifier.classifyText(
        'AC Mati Total',
        'Pendingin ruang ujian padam sehingga suhu panas',
      );
      expect(highAc.category, 'AC & Pendingin Ruangan');
      expect(highAc.urgency, SvmUrgency.high);
      expect(highAc.urgency.slaHours, 24);

      final mediumSanitation = SvmMockClassifier.classifyText(
        'Keran Wastafel Menetes',
        'Air keran wastafel menetes terus menerus',
      );
      expect(mediumSanitation.category, 'Sanitasi & Perpipaan Air');
      expect(mediumSanitation.urgency, SvmUrgency.medium);
      expect(mediumSanitation.urgency.slaHours, 48);

      final lowCivil = SvmMockClassifier.classifyText(
        'Cat Dinding Mengelupas',
        'Permukaan cat mengelupas ringan pada koridor lantai 2',
      );
      expect(lowCivil.category, 'Sipil & Inventaris Ruangan');
      expect(lowCivil.urgency, SvmUrgency.low);
      expect(lowCivil.urgency.slaHours, 72);
    });

    test('buildHybridDataset merges live reports with 8 dummy seeds and sorts properly',
        () {
      final fixedNow = DateTime(2026, 12, 11, 14, 0);
      final liveReports = [
        Laporan(
          id: 42,
          judul: 'Kabel Listrik Percikan Api di Lab',
          lokasi: 'Gedung TULT Lt. 3',
          deskripsi: 'Kabel korsleting menimbulkan percikan api',
          status: 'pending',
          pelapor: 'Budi Dosen',
          createdAt: fixedNow.subtract(const Duration(minutes: 30)),
        ),
        Laporan(
          id: 43,
          judul: 'Kursi Kelas Retak Ringan',
          lokasi: 'GKU R. 201',
          deskripsi: 'Sandaran kursi agak retak ringan',
          status: 'completed',
          pelapor: 'Ani Mahasiswa',
          createdAt: fixedNow.subtract(const Duration(hours: 5)),
        ),
      ];

      final dataset =
          SvmMockClassifier.buildHybridDataset(liveReports, now: fixedNow);

      expect(dataset.liveCount, 2);
      expect(dataset.dummyCount, 8);
      expect(dataset.allTickets.length, 10);
      expect(dataset.statusCounts['total'], 10);
      expect(dataset.statusCounts['pending'], 4);
      expect(dataset.statusCounts['completed'], 2);
      expect(dataset.liveStatusCounts, {
        'total': 2,
        'pending': 1,
        'validated': 0,
        'in_progress': 0,
        'completed': 1,
        'rejected': 0,
      });

      // Live critical ticket should appear before dummy critical tickets
      expect(dataset.allTickets.first.ticketCode, 'TKT-DB-042');
      expect(dataset.allTickets.first.isLive, isTrue);
      expect(dataset.allTickets.first.urgency, SvmUrgency.critical);
      expect(dataset.allTickets.first.reporterName, 'Budi Dosen');

      // Priority tickets only include critical & high
      expect(
        dataset.priorityTickets.every(
          (t) =>
              t.urgency == SvmUrgency.critical || t.urgency == SvmUrgency.high,
        ),
        isTrue,
      );
    });

    test('User.isSatpam and User.isAdmin handle case-insensitive role matching',
        () {
      expect(
        User(id: 1, name: 'S', email: 's@telkom.id', role: 'satpam').isSatpam,
        isTrue,
      );
      expect(
        User(id: 2, name: 'S2', email: 's2@telkom.id', role: 'Satpam').isSatpam,
        isTrue,
      );
      expect(
        User(id: 3, name: 'C', email: 'c@telkom.id', role: 'civitas').isSatpam,
        isFalse,
      );
      expect(
        User(id: 4, name: 'A', email: 'a@telkom.id', role: 'admin').isAdmin,
        isTrue,
      );
      expect(
        User(id: 5, name: 'A2', email: 'a2@telkom.id', role: 'Admin').isAdmin,
        isTrue,
      );
      expect(
        User(id: 6, name: 'S', email: 's@telkom.id', role: 'satpam').isAdmin,
        isFalse,
      );
    });
  });

  group('SatpamLaporanDashboardView widget tests', () {
    Widget buildTestHarness({
      required ThemeMode themeMode,
      SvmDashboardRole roleMode = SvmDashboardRole.satpam,
      List<Laporan> liveReports = const [],
    }) {
      return MaterialApp(
        themeMode: themeMode,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFE4002B),
            primary: const Color(0xFFE4002B),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFE4002B),
            primary: const Color(0xFFE4002B),
            brightness: Brightness.dark,
            surface: const Color(0xFF1E1E1E),
          ),
          scaffoldBackgroundColor: const Color(0xFF121212),
          useMaterial3: true,
        ),
        home: Scaffold(
          appBar: AppBar(
            title: Text(
              roleMode == SvmDashboardRole.admin
                  ? 'Dashboard Kerusakan (Admin)'
                  : 'Dashboard Kerusakan (Satpam)',
            ),
            backgroundColor: const Color(0xFFE4002B),
            foregroundColor: Colors.white,
          ),
          body: SatpamLaporanDashboardView(
            roleMode: roleMode,
            liveReports: liveReports,
            isLoading: false,
            apiError: null,
            onRefresh: () async {},
            onOpenLaporanDetail: (_) async {},
          ),
        ),
      );
    }

    testWidgets(
      'renders cleanly in Light Mode, filters tickets, and opens bottom sheet',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(buildTestHarness(themeMode: ThemeMode.light));
        await tester.pumpAndSettle();

        expect(find.text('Mode Monitoring Satpam'), findsOneWidget);
        expect(find.text('Statistik Laporan Kerusakan'), findsOneWidget);
        expect(
          find.text('Data Aktual Database MySQL (Terpisah dari Simulasi SVM)'),
          findsOneWidget,
        );
        expect(find.text('0 Aktual'), findsOneWidget);
        expect(
          find.text('Analisis Machine Learning (Simulasi SVM & SLA)'),
          findsOneWidget,
        );
        expect(find.text('Peringatan Darurat SVM & SLA Lapangan'), findsOneWidget);
        expect(find.text('Distribusi Kategori Kerusakan (SVM)'), findsOneWidget);

        expect(find.text('Critical (Darurat)'), findsWidgets);
        expect(find.text('High (Tinggi)'), findsWidgets);
        expect(find.text('Medium (Sedang)'), findsOneWidget);
        expect(find.text('Low (Rendah)'), findsOneWidget);

        // Default priority filter shows Critical (TKT-SVM-101) and hides Low (TKT-SVM-107)
        expect(find.text('TKT-SVM-101'), findsOneWidget);
        expect(find.text('TKT-SVM-107'), findsNothing);

        // Tap "Semua (8)" filter chip to reveal Low ticket TKT-SVM-107
        final allChipFinder = find.text('Semua (8)');
        await tester.ensureVisible(allChipFinder);
        await tester.tap(allChipFinder);
        await tester.pumpAndSettle();

        expect(find.text('TKT-SVM-107'), findsOneWidget);

        // Tap dummy ticket card TKT-SVM-101 to open bottom sheet
        final ticketFinder = find.text('TKT-SVM-101');
        await tester.ensureVisible(ticketFinder);
        await tester.tap(ticketFinder);
        await tester.pumpAndSettle();

        expect(find.text('Panduan Pengamanan Lapangan'), findsOneWidget);
        expect(find.text('Kata Kunci TF-IDF Terdeteksi'), findsOneWidget);
      },
    );

    testWidgets('renders cleanly without overflow in Dark Mode',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildTestHarness(themeMode: ThemeMode.dark));
      await tester.pumpAndSettle();

      expect(find.text('Statistik Laporan Kerusakan'), findsOneWidget);
      expect(find.text('Peringatan Darurat SVM & SLA Lapangan'), findsOneWidget);
      expect(find.text('TKT-SVM-101'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Admin mode renders all tickets by default, filters priority, and opens bottom sheet in Light Mode',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          buildTestHarness(
            themeMode: ThemeMode.light,
            roleMode: SvmDashboardRole.admin,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mode Monitoring Admin'), findsOneWidget);
        expect(find.text('Statistik Laporan Kerusakan'), findsOneWidget);
        expect(
          find.text('Data Aktual Database MySQL (Terpisah dari Simulasi SVM)'),
          findsOneWidget,
        );
        expect(find.text('0 Aktual'), findsOneWidget);
        expect(
          find.text('Analisis Machine Learning (Simulasi SVM & SLA)'),
          findsOneWidget,
        );
        expect(
          find.text('Engine Klasifikasi SVM & Monitoring SLA'),
          findsOneWidget,
        );
        expect(
          find.text('Antrean Prioritas SVM & Monitoring SLA'),
          findsOneWidget,
        );

        // Admin defaults to 'Semua': shows both Critical TKT-SVM-101 and Low TKT-SVM-107
        expect(find.text('TKT-SVM-101'), findsOneWidget);
        expect(find.text('TKT-SVM-107'), findsOneWidget);

        // Tap 'Prioritas Darurat (4)' filter chip to filter out Low ticket TKT-SVM-107
        final priorityChipFinder = find.text('Prioritas Darurat (4)');
        await tester.ensureVisible(priorityChipFinder);
        await tester.tap(priorityChipFinder);
        await tester.pumpAndSettle();

        expect(find.text('TKT-SVM-101'), findsOneWidget);
        expect(find.text('TKT-SVM-107'), findsNothing);

        // Tap dummy ticket TKT-SVM-101 to open bottom sheet without overflow
        final ticketFinder = find.text('TKT-SVM-101');
        await tester.ensureVisible(ticketFinder);
        await tester.tap(ticketFinder);
        await tester.pumpAndSettle();

        expect(find.text('Panduan Pengamanan Lapangan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Admin mode renders cleanly without overflow in Dark Mode',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        buildTestHarness(
          themeMode: ThemeMode.dark,
          roleMode: SvmDashboardRole.admin,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mode Monitoring Admin'), findsOneWidget);
      expect(
        find.text('Engine Klasifikasi SVM & Monitoring SLA'),
        findsOneWidget,
      );
      expect(find.text('TKT-SVM-101'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'displays actual MySQL counts separately when live reports exist',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final liveReports = [
          Laporan(
            id: 1,
            judul: 'Kabel Korslet Ruang Lab',
            lokasi: 'Gedung TULT',
            deskripsi: 'Percikan api kabel listrik',
            status: 'pending',
            pelapor: 'Siti',
            createdAt: DateTime(2026, 12, 11, 10, 0),
          ),
          Laporan(
            id: 2,
            judul: 'Kursi Rusak Ringan',
            lokasi: 'Gedung GKU',
            deskripsi: 'Kursi patah sandaran',
            status: 'completed',
            pelapor: 'Budi',
            createdAt: DateTime(2026, 12, 11, 9, 0),
          ),
        ];

        await tester.pumpWidget(
          buildTestHarness(
            themeMode: ThemeMode.light,
            roleMode: SvmDashboardRole.admin,
            liveReports: liveReports,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 Aktual'), findsOneWidget);
        expect(
          find.text('Data Aktual: 2 Laporan · Simulasi SVM: 8 Tiket'),
          findsOneWidget,
        );
        expect(find.text('TKT-DB-001'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
