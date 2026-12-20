import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telu_control/config/app_theme.dart';
import 'package:telu_control/cubits/auth_cubit.dart';
import 'package:telu_control/cubits/connectivity_cubit.dart';
import 'package:telu_control/cubits/laporan_cubit.dart';
import 'package:telu_control/cubits/lost_found_cubit.dart';
import 'package:telu_control/cubits/navigation_cubit.dart';
import 'package:telu_control/cubits/settings_cubit.dart';
import 'package:telu_control/cubits/status_cubit.dart';
import 'package:telu_control/cubits/svm_filter_cubit.dart';
import 'package:telu_control/cubits/theme_cubit.dart';
import 'package:telu_control/main.dart';
import 'package:telu_control/models/gate.dart';
import 'package:telu_control/models/laporan.dart';
import 'package:telu_control/models/lost_found.dart';
import 'package:telu_control/models/traffic_update.dart';
import 'package:telu_control/models/user.dart';
import 'package:telu_control/screens/auth/login_screen.dart';
import 'package:telu_control/screens/home/home_screen.dart';
import 'package:telu_control/screens/laporan/laporan_detail_screen.dart';
import 'package:telu_control/screens/laporan/laporan_form_screen.dart';
import 'package:telu_control/screens/laporan/satpam_laporan_dashboard_view.dart';
import 'package:telu_control/screens/settings/settings_screen.dart';
import 'package:telu_control/services/api_service.dart';
import 'package:telu_control/services/local_db.dart';
import 'package:telu_control/services/offline_image_cache.dart';
import 'package:telu_control/widgets/image_zoom_viewer.dart';

void main() {
  final sampleUser = User(
    id: 21,
    name: 'Michael Situmorang',
    email: 'michael@student.telkomuniversity.ac.id',
    role: 'civitas',
  );

  final sampleReports = [
    Laporan(
      id: 101,
      judul: 'Panel Listrik Lantai 2 Berasap',
      lokasi: 'Gedung TULT',
      deskripsi: 'Segera cek panel MCB dekat tangga timur.',
      status: 'pending',
      createdAt: DateTime(2026, 12, 20, 8, 30),
    ),
    Laporan(
      id: 102,
      judul: 'Proyektor Ruang 305 Redup',
      lokasi: 'GKU Lantai 3',
      deskripsi: 'Lampu proyektor mulai berkedip.',
      status: 'validated',
      createdAt: DateTime(2026, 12, 20, 9, 0),
    ),
  ];

  final sampleLostFound = [
    LostFound(
      id: 11,
      jenis: 'hilang',
      namaBarang: 'KTM Telkom University',
      lokasi: 'Parkiran Motor TULT',
      deskripsi: 'KTM atas nama Budi Santoso.',
      status: 'open',
      createdAt: DateTime(2026, 12, 20, 7, 45),
    ),
  ];

  group('ThemeCubit & SettingsCubit & NavigationCubit & SvmFilterCubit', () {
    test('ThemeCubit menyimpan & memulihkan Light/Dark Mode lewat LocalDb', () async {
      SharedPreferences.setMockInitialValues({});
      final db = LocalDb.inMemory();

      expect(await ThemeCubit.loadSavedTheme(db), ThemeMode.light);

      final cubit = ThemeCubit(db, ThemeMode.light);
      expect(cubit.isDark, isFalse);

      await cubit.toggleTheme();
      expect(cubit.state, ThemeMode.dark);
      expect(cubit.isDark, isTrue);
      expect(await ThemeCubit.loadSavedTheme(db), ThemeMode.dark);

      await cubit.setDarkMode(false);
      expect(cubit.state, ThemeMode.light);
      expect(await ThemeCubit.loadSavedTheme(db), ThemeMode.light);
      await cubit.close();
    });

    test('SettingsCubit mengelola autoLogin & apiBaseUrl persisten', () async {
      SharedPreferences.setMockInitialValues({});
      final db = LocalDb.inMemory();
      final cubit = SettingsCubit(db);

      await cubit.loadSettings();
      expect(cubit.state.autoLogin, isTrue);

      await cubit.setAutoLogin(false);
      expect(cubit.state.autoLogin, isFalse);
      expect(await db.getSetting('auto_login'), 'false');

      final ok = await cubit.setApiBaseUrl('https://telucontrol.sikc.my.id/api/v1');
      expect(ok, isTrue);
      expect(cubit.state.apiBaseUrl, 'https://telucontrol.sikc.my.id/api/v1');
      expect(cubit.state.message, contains('telucontrol.sikc.my.id'));
      await cubit.close();
    });

    test('NavigationCubit & SvmFilterCubit mengelola tab & filter dashboard', () async {
      final navCubit = NavigationCubit();
      expect(navCubit.state, 0);
      navCubit.setIndex(2);
      expect(navCubit.state, 2);
      navCubit.reset();
      expect(navCubit.state, 0);
      await navCubit.close();

      final svmCubit = SvmFilterCubit(SatpamTicketFilter.priority);
      expect(svmCubit.state, SatpamTicketFilter.priority);
      svmCubit.selectFilter(SatpamTicketFilter.critical);
      expect(svmCubit.state, SatpamTicketFilter.critical);
      svmCubit.resetForRole(SatpamTicketFilter.all);
      expect(svmCubit.state, SatpamTicketFilter.all);
      await svmCubit.close();
    });
  });

  group('AuthCubit Offline Session Restoration', () {
    test('Tetap login offline menggunakan token & session tersimpan di SQLite', () async {
      final db = LocalDb.inMemory();
      await db.saveSession('token-123', sampleUser);

      final cubit = AuthCubit(
        db,
        getAutoLoginFn: () async => true,
        getMeFn: () async => throw const ApiException('Server offline', 0),
        allowPrefsFallback: false,
      );

      await cubit.checkLogin();
      expect(cubit.state.isLoggedIn, isTrue);
      expect(cubit.state.isOfflineSession, isTrue);
      expect(cubit.state.user?.name, 'Michael Situmorang');
      expect(cubit.state.user?.role, 'civitas');
      await cubit.close();
    });

    test('Menghapus sesi lokal saat server mengembalikan 401 Unauthenticated', () async {
      final db = LocalDb.inMemory();
      await db.saveSession('expired-token', sampleUser);

      final cubit = AuthCubit(
        db,
        getAutoLoginFn: () async => true,
        getMeFn: () async =>
            throw const ApiException('Sesi telah berakhir, silakan login ulang', 401),
        allowPrefsFallback: false,
      );

      await cubit.checkLogin();
      expect(cubit.state.isLoggedIn, isFalse);
      expect(cubit.state.isError, isTrue);
      expect(await db.getToken(), isNull);
      await cubit.close();
    });
  });

  group('LaporanCubit, LostFoundCubit & StatusCubit Offline-First Cache', () {
    test('LaporanCubit membaca cache SQLite saat offline dan menolak CRUD saat offline', () async {
      final db = LocalDb.inMemory();

      final onlineCubit = LaporanCubit(
        db,
        getAllFn: () async => sampleReports,
      );
      await onlineCubit.loadReports();
      expect(onlineCubit.state.reports.length, 2);
      expect(onlineCubit.state.isOffline, isFalse);
      await onlineCubit.close();

      // Simulasi app dibuka ulang tanpa internet
      final offlineCubit = LaporanCubit(
        db,
        getAllFn: () async => throw const ApiException('Tidak dapat terhubung', 0),
        createFn: (_, {fotoFile}) async =>
            throw const ApiException('Tidak dapat terhubung', 0),
      );
      await offlineCubit.loadReports();
      expect(offlineCubit.state.reports.length, 2);
      expect(offlineCubit.state.isOffline, isTrue);
      expect(offlineCubit.state.errorText, isNull);

      final createdOk = await offlineCubit.createReport(sampleReports.first);
      expect(createdOk, isFalse);
      expect(offlineCubit.state.isError, isTrue);
      expect(offlineCubit.state.message, contains('hanya bisa dilakukan saat online'));
      await offlineCubit.close();
    });

    test('LostFoundCubit mempertahankan cache SQLite saat offline', () async {
      final db = LocalDb.inMemory();
      await db.replaceLostFound(sampleLostFound);

      final offlineCubit = LostFoundCubit(
        db,
        getAllFn: () async => throw const ApiException('Timeout', 0),
      );
      await offlineCubit.loadItems();
      expect(offlineCubit.state.items.length, 1);
      expect(offlineCubit.state.items.first.namaBarang, 'KTM Telkom University');
      expect(offlineCubit.state.isOffline, isTrue);
      expect(offlineCubit.state.errorText, isNull);
      await offlineCubit.close();
    });

    test('StatusCubit menyimpan cache Gate & Traffic saat offline', () async {
      final db = LocalDb.inMemory();
      final gates = [
        Gate(id: 1, namaGerbang: 'Gerbang Utama', status: 'open', trafficStatus: 'lancar'),
      ];
      final updates = [
        TrafficUpdate(id: 1, location: 'Jl. Telekomunikasi', status: 'padat'),
      ];

      final onlineCubit = StatusCubit(
        db,
        getGateSummaryFn: () async => {
          'gates': gates,
          'summary': {'lancar': 1, 'padat': 0, 'macet': 0, 'tutup': 0},
        },
        getTrafficSummaryFn: () async => {
          'latest': updates,
          'summary': {'lancar': 0, 'padat': 1, 'macet': 0},
        },
      );
      await onlineCubit.loadStatus();
      expect(onlineCubit.state.gates.length, 1);
      expect(onlineCubit.state.trafficUpdates.length, 1);
      await onlineCubit.close();

      final offlineCubit = StatusCubit(
        db,
        getGateSummaryFn: () async => throw const ApiException('Offline', 0),
        getTrafficSummaryFn: () async => throw const ApiException('Offline', 0),
      );
      await offlineCubit.loadStatus();
      expect(offlineCubit.state.gates.length, 1);
      expect(offlineCubit.state.trafficUpdates.length, 1);
      expect(offlineCubit.state.isOffline, isTrue);
      expect(offlineCubit.state.errorText, isNull);
      await offlineCubit.close();
    });
  });

  group('Widget Integration with Cubit Across Pages', () {
    testWidgets('HomeScreen menampilkan data session & laporan offline dari Cubit/SQLite', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'auto_login': true});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = LocalDb.inMemory();
      await db.saveSession('offline-token', sampleUser);
      await db.replaceReports(sampleReports);
      await db.replaceLostFound(sampleLostFound);

      final authCubit = AuthCubit(
        db,
        getAutoLoginFn: () async => true,
        getMeFn: () async => throw const ApiException('Offline', 0),
        allowPrefsFallback: false,
      );
      final laporanCubit = LaporanCubit(
        db,
        getAllFn: () async => throw const ApiException('Offline', 0),
      );
      final lostFoundCubit = LostFoundCubit(
        db,
        getAllFn: () async => throw const ApiException('Offline', 0),
      );

      await authCubit.checkLogin();
      await laporanCubit.loadReports();
      await lostFoundCubit.loadItems();

      final connectivityCubit = ConnectivityCubit()..updateStatus(false);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => ThemeCubit(db, ThemeMode.light)),
            BlocProvider.value(value: connectivityCubit),
            BlocProvider(create: (_) => SettingsCubit(db)),
            BlocProvider(create: (_) => NavigationCubit()),
            BlocProvider.value(value: authCubit),
            BlocProvider.value(value: laporanCubit),
            BlocProvider.value(value: lostFoundCubit),
            BlocProvider(create: (_) => StatusCubit(db)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Halo, Michael Situmorang'), findsOneWidget);
      expect(find.textContaining('Offline'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await tester.pumpAndSettle();

      expect(find.text('Laporan Terbaru'), findsOneWidget);
      expect(find.text('Panel Listrik Lantai 2 Berasap'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Toggle Mode Gelap di SettingsScreen langsung mengubah ThemeCubit seluruh aplikasi', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = LocalDb.inMemory();
      final themeCubit = ThemeCubit(db, ThemeMode.light);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: themeCubit),
            BlocProvider(create: (_) => SettingsCubit(db)..loadSettings()),
          ],
          child: BlocBuilder<ThemeCubit, ThemeMode>(
            builder: (context, mode) {
              return MaterialApp(
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: mode,
                home: const SettingsScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(themeCubit.state, ThemeMode.light);
      await tester.tap(find.text('Mode Gelap'));
      await tester.pumpAndSettle();
      expect(themeCubit.state, ThemeMode.dark);
      expect(await ThemeCubit.loadSavedTheme(db), ThemeMode.dark);
      expect(tester.takeException(), isNull);
    });
  });

  group('Offline Image Persistence & Startup Behaviour', () {
    final valid1x1PngBytes = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);

    test(
      'OfflineImageCacheService mengunduh, memakai cache ulang, menyalin upload, dan menghapus cache',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('telu_cache_test_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final cacheDir = Directory('${tempDir.path}/cache');
        final externalDir = Directory('${tempDir.path}/external')..createSync();
        var downloadCalls = 0;

        final cache = OfflineImageCacheService(
          overrideDir: cacheDir,
          downloader: (url) async {
            downloadCalls++;
            return valid1x1PngBytes;
          },
        );

        const url = 'https://telucontrol.sikc.my.id/storage/reports/test.png';
        final path1 = await cache.cacheImageFromUrl(url);
        expect(path1, isNotNull);
        expect(File(path1!).existsSync(), isTrue);
        expect(downloadCalls, 1);

        final path2 = await cache.cacheImageFromUrl(
          url,
          existingLocalPath: path1,
        );
        expect(path2, path1);
        expect(downloadCalls, 1);

        final uploadSource = File('${externalDir.path}/camera.png')
          ..writeAsBytesSync(valid1x1PngBytes);
        const uploadedUrl =
            'https://telucontrol.sikc.my.id/storage/reports/uploaded.png';
        final cachedUploadPath = await cache.cacheLocalFile(
          uploadSource,
          targetUrl: uploadedUrl,
        );
        expect(cachedUploadPath, isNotNull);
        expect(File(cachedUploadPath!).existsSync(), isTrue);

        await cache.deleteCachedImage(cachedUploadPath);
        expect(File(cachedUploadPath).existsSync(), isFalse);
        await cache.deleteCachedImage(uploadSource.path);
        expect(uploadSource.existsSync(), isTrue);
      },
    );

    test(
      'LaporanCubit, LostFoundCubit & StatusCubit menyimpan path foto lokal saat sinkron/upload dan mempertahankannya offline',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('telu_cubit_img_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final cacheDir = Directory('${tempDir.path}/cache');
        final uploadFile = File('${tempDir.path}/picked.png')
          ..writeAsBytesSync(valid1x1PngBytes);

        final db = LocalDb.inMemory();
        final cache = OfflineImageCacheService(
          overrideDir: cacheDir,
          downloader: (_) async => valid1x1PngBytes,
        );

        final remoteReport = Laporan(
          id: 501,
          judul: 'Lampu Koridor Mati',
          lokasi: 'TULT Lantai 1',
          deskripsi: 'Lampu depan lift padam.',
          foto: 'https://telucontrol.sikc.my.id/storage/reports/lampu.png',
          status: 'pending',
          createdAt: DateTime(2026, 12, 20, 10, 0),
        );

        final laporanCubit = LaporanCubit(
          db,
          imageCache: cache,
          getAllFn: () async => [remoteReport],
          createFn: (input, {fotoFile}) async => input.copyWith(
            id: 502,
            foto: 'https://telucontrol.sikc.my.id/storage/reports/baru.png',
            status: 'pending',
          ),
        );
        await laporanCubit.loadReports();
        expect(laporanCubit.state.reports.first.localFoto, isNotNull);
        expect(
          File(laporanCubit.state.reports.first.localFoto!).existsSync(),
          isTrue,
        );

        final createdOk = await laporanCubit.createReport(
          Laporan(
            judul: 'Kursi Rusak',
            lokasi: 'GKU R.102',
            deskripsi: 'Kaki kursi patah.',
          ),
          fotoFile: uploadFile,
        );
        expect(createdOk, isTrue);
        final createdFromDb = await db.getReport(502);
        expect(createdFromDb?.localFoto, isNotNull);
        expect(File(createdFromDb!.localFoto!).existsSync(), isTrue);
        await laporanCubit.close();

        final offlineLaporanCubit = LaporanCubit(
          db,
          imageCache: cache,
          getAllFn: () async => throw const ApiException('Offline', 0),
        );
        await offlineLaporanCubit.loadReports();
        expect(offlineLaporanCubit.state.isOffline, isTrue);
        expect(offlineLaporanCubit.state.reports.length, 2);
        expect(
          offlineLaporanCubit.state.reports
              .every((r) => r.localFoto != null && File(r.localFoto!).existsSync()),
          isTrue,
        );
        await offlineLaporanCubit.close();

        final remoteLf = LostFound(
          id: 601,
          jenis: 'temuan',
          namaBarang: 'Jam Tangan',
          lokasi: 'Masjid Syamsul Ulum',
          deskripsi: 'Tali kulit coklat.',
          foto:
              'https://telucontrol.sikc.my.id/storage/lost-found-images/jam.png',
          createdAt: DateTime(2026, 12, 20, 11, 0),
        );
        final lfCubit = LostFoundCubit(
          db,
          imageCache: cache,
          getAllFn: () async => [remoteLf],
        );
        await lfCubit.loadItems();
        expect(lfCubit.state.items.first.localFoto, isNotNull);
        await lfCubit.close();

        final offlineLfCubit = LostFoundCubit(
          db,
          imageCache: cache,
          getAllFn: () async => throw const ApiException('Offline', 0),
        );
        await offlineLfCubit.loadItems();
        expect(offlineLfCubit.state.isOffline, isTrue);
        expect(
          File(offlineLfCubit.state.items.first.localFoto!).existsSync(),
          isTrue,
        );
        await offlineLfCubit.close();

        final traffic = TrafficUpdate(
          id: 701,
          location: 'Gerbang Depan',
          status: 'padat',
          image:
              'https://telucontrol.sikc.my.id/storage/traffic-images/gerbang.png',
          createdAt: DateTime(2026, 12, 20, 12, 0),
        );
        final statusCubit = StatusCubit(
          db,
          imageCache: cache,
          getGateSummaryFn: () async => {
            'gates': <Gate>[],
            'summary': {'lancar': 0, 'padat': 0, 'macet': 0, 'tutup': 0},
          },
          getTrafficSummaryFn: () async => {
            'latest': [traffic],
            'summary': {'lancar': 0, 'padat': 1, 'macet': 0},
          },
        );
        await statusCubit.loadStatus();
        expect(statusCubit.state.trafficUpdates.first.localImage, isNotNull);
        await statusCubit.close();

        final offlineStatusCubit = StatusCubit(
          db,
          imageCache: cache,
          getGateSummaryFn: () async => throw const ApiException('Offline', 0),
          getTrafficSummaryFn: () async =>
              throw const ApiException('Offline', 0),
        );
        await offlineStatusCubit.loadStatus();
        expect(offlineStatusCubit.state.isOffline, isTrue);
        expect(
          File(offlineStatusCubit.state.trafficUpdates.first.localImage!)
              .existsSync(),
          isTrue,
        );
        await offlineStatusCubit.close();
      },
    );

    testWidgets(
      'LaporanDetailScreen & ImageZoomViewer merender file gambar lokal saat offline',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('telu_zoom_local_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });
        final cachedFile = File('${tempDir.path}/offline_report.png')
          ..writeAsBytesSync(valid1x1PngBytes);

        final offlineReport = Laporan(
          id: 88,
          judul: 'Pipa Bocor Gedung A',
          lokasi: 'Gedung A Lantai 1',
          deskripsi: 'Air menetes di koridor.',
          foto: 'https://offline.invalid/storage/reports/offline.png',
          localFoto: cachedFile.path,
          status: 'pending',
          createdAt: DateTime(2026, 12, 20, 9, 0),
        );

        final db = LocalDb.inMemory();
        await db.saveReport(offlineReport);

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          BlocProvider(
            create: (_) => LaporanCubit(db),
            child: MaterialApp(
              theme: AppTheme.light,
              home: LaporanDetailScreen(laporan: offlineReport),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final previewFinder = find.byType(ZoomableImagePreview);
        expect(previewFinder, findsOneWidget);
        final renderedImages = tester.widgetList<Image>(find.byType(Image));
        expect(renderedImages.any((img) => img.image is FileImage), isTrue);

        await tester.ensureVisible(previewFinder);
        await tester.pumpAndSettle();
        await tester.tap(previewFinder);
        await tester.pumpAndSettle();

        expect(find.byType(ImageZoomViewer), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsOneWidget);
        final zoomedImages = tester.widgetList<Image>(find.byType(Image));
        expect(zoomedImages.any((img) => img.image is FileImage), isTrue);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(ImageZoomViewer), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          BlocProvider(
            create: (_) => LaporanCubit(db),
            child: MaterialApp(
              theme: AppTheme.light,
              home: LaporanFormScreen(laporan: offlineReport),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Foto Tersimpan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MyApp tidak menampilkan SnackBar "Anda sedang offline, menampilkan data tersimpan" saat offline',
      (tester) async {
        SharedPreferences.setMockInitialValues({'auto_login': true});
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = LocalDb.inMemory();
        await tester.pumpWidget(
          MyApp(db: db, enableConnectivityMonitoring: false),
        );
        await tester.pump();

        final splashContext = tester.element(find.byType(SplashScreen));
        splashContext.read<ConnectivityCubit>().updateStatus(false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.text('Anda sedang offline, menampilkan data tersimpan'),
          findsNothing,
        );
        expect(find.byType(SnackBar), findsNothing);

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(
          find.text('Anda sedang offline, menampilkan data tersimpan'),
          findsNothing,
        );
        expect(find.byType(SnackBar), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
