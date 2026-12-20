import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telu_control/config/api_config.dart';
import 'package:telu_control/config/app_theme.dart';
import 'package:telu_control/cubits/auth_cubit.dart';
import 'package:telu_control/cubits/connectivity_cubit.dart';
import 'package:telu_control/cubits/laporan_cubit.dart';
import 'package:telu_control/cubits/lost_found_cubit.dart';
import 'package:telu_control/cubits/navigation_cubit.dart';
import 'package:telu_control/cubits/settings_cubit.dart';
import 'package:telu_control/cubits/status_cubit.dart';
import 'package:telu_control/cubits/theme_cubit.dart';
import 'package:telu_control/models/laporan.dart';
import 'package:telu_control/models/lost_found.dart';
import 'package:telu_control/screens/auth/login_screen.dart';
import 'package:telu_control/screens/laporan/laporan_detail_screen.dart';
import 'package:telu_control/screens/laporan/laporan_form_screen.dart';
import 'package:telu_control/screens/lost_found/lost_found_detail_screen.dart';
import 'package:telu_control/screens/lost_found/lost_found_form_screen.dart';
import 'package:telu_control/screens/settings/settings_screen.dart';
import 'package:telu_control/services/local_db.dart';
import 'package:telu_control/widgets/api_settings_dialog.dart';
import 'package:telu_control/widgets/image_picker_field.dart';
import 'package:telu_control/widgets/image_zoom_viewer.dart';

Future<void> _pumpRedesignedScreen(
  WidgetTester tester, {
  required Widget child,
  bool isDark = false,
}) async {
  SharedPreferences.setMockInitialValues({'dark_mode': isDark, 'auto_login': true});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final db = LocalDb.inMemory();
  await db.saveSetting('theme_mode', isDark ? 'dark' : 'light');

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => ThemeCubit(db, isDark ? ThemeMode.dark : ThemeMode.light),
        ),
        BlocProvider(create: (_) => ConnectivityCubit()),
        BlocProvider(create: (_) => SettingsCubit(db)..loadSettings()),
        BlocProvider(create: (_) => NavigationCubit()),
        BlocProvider(create: (_) => AuthCubit(db)),
        BlocProvider(create: (_) => LaporanCubit(db)),
        BlocProvider(create: (_) => LostFoundCubit(db)),
        BlocProvider(create: (_) => StatusCubit(db)),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) {
          return MaterialApp(
            key: ValueKey('${child.runtimeType}-${identityHashCode(child)}-$isDark'),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            home: child,
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final sampleLaporan = Laporan(
    id: 12,
    judul: 'AC Ruang 301 Tidak Dingin',
    lokasi: 'Gedung TULT Lantai 3',
    deskripsi: 'Unit indoor menyala tetapi tidak mengeluarkan udara dingin.',
    status: 'Pending',
    pelapor: 'Michael Situmorang',
    feedback: 'Menunggu pengecekan teknisi kampus.',
    createdAt: DateTime(2026, 12, 18, 9, 30),
    updatedAt: DateTime(2026, 12, 18, 10, 0),
  );

  final sampleLostFound = LostFound(
    id: 7,
    jenis: 'hilang',
    namaBarang: 'Dompet Kulit Hitam',
    lokasi: 'Kantin Teknik Tel-U',
    deskripsi: 'Berisi KTM dan kartu akses parkir warna biru.',
    status: 'open',
    createdAt: DateTime(2026, 12, 18, 11, 15),
    updatedAt: DateTime(2026, 12, 18, 11, 30),
  );

  for (final isDark in [false, true]) {
    final modeLabel = isDark ? 'Dark Mode' : 'Light Mode';

    testWidgets('LoginScreen merender UI mobile13 tanpa overflow ($modeLabel)', (
      tester,
    ) async {
      await _pumpRedesignedScreen(
        tester,
        isDark: isDark,
        child: const LoginScreen(),
      );

      expect(find.text('Selamat Datang!'), findsOneWidget);
      expect(
        find.text('Masuk untuk mengakses layanan Tel-U Control'),
        findsOneWidget,
      );
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Pengaturan API'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'LaporanFormScreen mode tambah & edit tampil rapi ($modeLabel)',
      (tester) async {
        await _pumpRedesignedScreen(
          tester,
          isDark: isDark,
          child: const LaporanFormScreen(),
        );
        expect(find.text('Laporan Baru'), findsOneWidget);
        expect(find.text('Kirim Laporan'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await _pumpRedesignedScreen(
          tester,
          isDark: isDark,
          child: LaporanFormScreen(laporan: sampleLaporan),
        );
        expect(find.text('Edit Laporan'), findsOneWidget);
        expect(find.text('Simpan Perubahan'), findsOneWidget);
        expect(find.text('AC Ruang 301 Tidak Dingin'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('LaporanDetailScreen merender header melengkung & kartu ($modeLabel)', (
      tester,
    ) async {
      await _pumpRedesignedScreen(
        tester,
        isDark: isDark,
        child: LaporanDetailScreen(laporan: sampleLaporan),
      );

      expect(find.text('Laporan #12'), findsOneWidget);
      expect(find.text('AC Ruang 301 Tidak Dingin'), findsOneWidget);
      expect(find.text('Deskripsi Kerusakan'), findsOneWidget);
      expect(find.text('Informasi Laporan'), findsOneWidget);
      expect(find.text('Michael Situmorang'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LostFoundFormScreen & LostFoundDetailScreen tampil rapi ($modeLabel)', (
      tester,
    ) async {
      await _pumpRedesignedScreen(
        tester,
        isDark: isDark,
        child: const LostFoundFormScreen(),
      );

      expect(find.text('Tambah Lost & Found'), findsOneWidget);
      expect(find.text('Barang Hilang'), findsOneWidget);
      expect(find.text('Barang Temuan'), findsOneWidget);
      expect(find.text('Kirim Data'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _pumpRedesignedScreen(
        tester,
        isDark: isDark,
        child: LostFoundDetailScreen(item: sampleLostFound),
      );

      expect(find.text('BARANG HILANG'), findsOneWidget);
      expect(find.text('Dompet Kulit Hitam'), findsOneWidget);
      expect(find.text('Deskripsi Barang'), findsOneWidget);
      expect(find.text('Informasi Barang'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen menampilkan opsi tema, auto login & API ($modeLabel)', (
      tester,
    ) async {
      await _pumpRedesignedScreen(
        tester,
        isDark: isDark,
        child: const SettingsScreen(),
      );

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Mode Gelap'), findsOneWidget);
      expect(find.text('Login Otomatis'), findsOneWidget);
      expect(find.text('Pengaturan Server API'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'ApiSettingsDialog & ApiConfig menggunakan domain telucontrol.sikc.my.id untuk Production Server',
    (tester) async {
      expect(
        ApiConfig.defaultProductionUrl,
        'https://telucontrol.sikc.my.id/api/v1',
      );

      SharedPreferences.setMockInitialValues({});
      await ApiConfig.setBaseUrl(ApiConfig.defaultProductionUrl);
      expect(ApiConfig.isProductionServer(), isTrue);

      await _pumpRedesignedScreen(
        tester,
        child: const Scaffold(body: ApiSettingsDialog()),
      );

      expect(find.text('Production Server'), findsOneWidget);
      expect(find.text('Domain telucontrol.sikc.my.id'), findsOneWidget);
      expect(find.text('Server Dosen (Online)'), findsNothing);

      await tester.tap(find.text('Domain telucontrol.sikc.my.id'));
      await tester.pump();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(
        textField.controller?.text,
        'https://telucontrol.sikc.my.id/api/v1',
      );
      expect(tester.takeException(), isNull);
    },
  );

  test('ApiConfig.getImageUrl menormalisasi path relatif & URL lengkap', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl('https://telucontrol.sikc.my.id/api/v1');

    expect(
      ApiConfig.getImageUrl('reports/ac.jpg'),
      'https://telucontrol.sikc.my.id/storage/reports/ac.jpg',
    );
    expect(
      ApiConfig.getImageUrl('/storage/reports/ac.jpg'),
      'https://telucontrol.sikc.my.id/storage/reports/ac.jpg',
    );
    expect(
      ApiConfig.getImageUrl('storage/lost-found-images/item.png'),
      'https://telucontrol.sikc.my.id/storage/lost-found-images/item.png',
    );
    expect(
      ApiConfig.getImageUrl('https://cdn.example.com/foto.png'),
      'https://cdn.example.com/foto.png',
    );
    expect(ApiConfig.getImageUrl(''), isNull);
    expect(ApiConfig.getImageUrl(null), isNull);
  });

  for (final isDark in [false, true]) {
    final modeLabel = isDark ? 'Dark Mode' : 'Light Mode';

    testWidgets(
      'Form Laporan & LostFound menampilkan ImagePickerField pada tambah & edit ($modeLabel)',
      (tester) async {
        await _pumpRedesignedScreen(
          tester,
          isDark: isDark,
          child: const LaporanFormScreen(),
        );
        expect(find.byType(ImagePickerField), findsOneWidget);
        expect(find.text('Kamera'), findsOneWidget);
        expect(find.text('Galeri'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await _pumpRedesignedScreen(
          tester,
          isDark: isDark,
          child: LaporanFormScreen(
            laporan: sampleLaporan.copyWith(foto: 'reports/ac.jpg'),
          ),
        );
        expect(find.byType(ImagePickerField), findsOneWidget);
        expect(find.text('Foto Tersimpan'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await _pumpRedesignedScreen(
          tester,
          isDark: isDark,
          child: LostFoundFormScreen(
            item: sampleLostFound.copyWith(foto: 'lost-found-images/dompet.jpg'),
          ),
        );
        expect(find.byType(ImagePickerField), findsOneWidget);
        expect(find.text('Foto Tersimpan'), findsOneWidget);
        expect(find.text('Kamera'), findsOneWidget);
        expect(find.text('Galeri'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Mengetuk ZoomableImagePreview pada detail Laporan & LostFound membuka ImageZoomViewer',
    (tester) async {
      await _pumpRedesignedScreen(
        tester,
        child: LaporanDetailScreen(
          laporan: sampleLaporan.copyWith(foto: 'reports/ac.jpg'),
        ),
      );

      final laporanPreview = find.byType(ZoomableImagePreview);
      expect(laporanPreview, findsOneWidget);
      await tester.ensureVisible(laporanPreview);
      await tester.pumpAndSettle();
      await tester.tap(laporanPreview);
      await tester.pumpAndSettle();

      expect(find.byType(ImageZoomViewer), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(
        find.text('Cubit atau ketuk 2x untuk memperbesar'),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(ImageZoomViewer), findsNothing);
      expect(tester.takeException(), isNull);

      await _pumpRedesignedScreen(
        tester,
        child: LostFoundDetailScreen(
          item: sampleLostFound.copyWith(foto: 'lost-found-images/dompet.jpg'),
        ),
      );

      final lostFoundPreview = find.byType(ZoomableImagePreview);
      expect(lostFoundPreview, findsOneWidget);
      await tester.ensureVisible(lostFoundPreview);
      await tester.pumpAndSettle();
      await tester.tap(lostFoundPreview);
      await tester.pumpAndSettle();

      expect(find.byType(ImageZoomViewer), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(ImageZoomViewer), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
