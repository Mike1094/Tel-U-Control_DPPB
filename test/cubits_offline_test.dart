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
import 'package:telu_control/models/gate.dart';
import 'package:telu_control/models/laporan.dart';
import 'package:telu_control/models/lost_found.dart';
import 'package:telu_control/models/traffic_update.dart';
import 'package:telu_control/models/user.dart';
import 'package:telu_control/screens/home/home_screen.dart';
import 'package:telu_control/screens/laporan/satpam_laporan_dashboard_view.dart';
import 'package:telu_control/screens/settings/settings_screen.dart';
import 'package:telu_control/services/api_service.dart';
import 'package:telu_control/services/local_db.dart';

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
}
