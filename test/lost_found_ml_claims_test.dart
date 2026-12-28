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
import 'package:telu_control/cubits/theme_cubit.dart';
import 'package:telu_control/models/lost_found.dart';
import 'package:telu_control/models/lost_found_claim.dart';
import 'package:telu_control/models/user.dart';
import 'package:telu_control/screens/lost_found/lost_found_detail_screen.dart';
import 'package:telu_control/screens/lost_found/lost_found_list_screen.dart';
import 'package:telu_control/services/api_service.dart';
import 'package:telu_control/services/local_db.dart';
import 'package:telu_control/services/lost_found_matching_service.dart';
import 'package:telu_control/services/lost_found_service.dart';

void main() {
  final sampleLost = LostFound(
    id: 10,
    jenis: 'hilang',
    namaBarang: 'Dompet Kulit Coklat Eiger',
    lokasi: 'Kantin Gedung TULT',
    deskripsi: 'Dompet kulit warna coklat merk eiger berisi KTM dan ATM BCA.',
    status: 'open',
    userId: 100,
    reporterName: 'Mahasiswa Telkom',
    createdAt: DateTime(2026, 12, 27, 9, 0),
  );

  final sampleFoundMatch = LostFound(
    id: 11,
    jenis: 'ditemukan',
    namaBarang: 'Dompet Coklat Eiger',
    lokasi: 'Meja Kantin TULT',
    deskripsi: 'Ditemukan dompet kulit eiger berwarna cokelat beserta KTM di kantin.',
    status: 'open',
    userId: 200,
    reporterName: 'Dosen Telkom',
    createdAt: DateTime(2026, 12, 27, 10, 0),
  );

  final sampleFoundUnrelated = LostFound(
    id: 12,
    jenis: 'ditemukan',
    namaBarang: 'Payung Lipat Biru',
    lokasi: 'Parkiran Motor Belakang',
    deskripsi: 'Payung biru gagang kayu ditemukan di rak helm.',
    status: 'open',
    userId: 200,
    createdAt: DateTime(2026, 12, 27, 10, 30),
  );

  group('LostFoundMatchingService (TF-IDF + Cosine Similarity)', () {
    test('preprocess membersihkan stopword, tanda baca, dan sinonim dengan fallback aman', () {
      final prep = LostFoundMatchingService.preprocess(sampleLost);
      expect(prep.isEmpty, isFalse);
      expect(prep.tokens, containsAll(['dompet', 'kulit', 'cokelat', 'eiger', 'tult', 'ktm']));
      expect(prep.tokens, isNot(contains('hilang')));
      expect(prep.tokens, isNot(contains('warna')));

      final emptyPrep = LostFoundMatchingService.preprocess(
        LostFound(
          id: 99,
          jenis: 'hilang',
          namaBarang: 'Barang Hilang',
          lokasi: 'Di sekitar',
          deskripsi: 'Mohon info barang yang tertinggal.',
        ),
      );
      expect(emptyPrep.isEmpty, isTrue);
      expect(emptyPrep.tokens, isEmpty);
      expect(emptyPrep.warning, isNotNull);
    });

    test('computeLocalMatches memberi skor tertinggi pada kandidat mirip dengan topMatchedTerms', () {
      final res = LostFoundMatchingService.computeLocalMatches(
        sampleLost,
        [sampleLost, sampleFoundMatch, sampleFoundUnrelated],
      );

      expect(res.status, 'ok');
      expect(res.recommendations.length, 1);
      expect(res.recommendations.first.candidateItem.id, 11);
      expect(res.recommendations.first.similarityScore, greaterThan(0.25));
      expect(res.recommendations.first.similarityScore, lessThanOrEqualTo(1.0));
      expect(res.recommendations.first.topMatchedTerms, isNotEmpty);

      final matchedTerms = res.recommendations.first.topMatchedTerms.map((t) => t.term).toList();
      expect(matchedTerms, contains('eiger'));
      expect(matchedTerms, contains('dompet'));
    });
  });

  group('LostFoundCubit Klaim, Verifikasi, dan ML Matching', () {
    test('submitClaim, verifyClaim (approve), confirmReturn, dan markCandidate memperbarui state', () async {
      final db = LocalDb.inMemory();
      final pendingClaim = LostFoundClaim(
        id: 50,
        lostFoundItemId: 11,
        userId: 300,
        claimantName: 'Warga',
        keteranganKlaim: 'Ada kartu KTM atas nama Warga di dalam dompet.',
        kontakPengklaim: '08123456789',
        status: 'pending',
      );

      final cubit = LostFoundCubit(
        db,
        getAllFn: () async => [sampleLost, sampleFoundMatch],
        getDetailFn: (id) async => LostFoundDetailPayload(
          item: sampleFoundMatch,
          claims: [pendingClaim],
        ),
        submitClaimFn: (itemId, {required keteranganKlaim, required kontakPengklaim, fotoBukti}) async {
          return pendingClaim;
        },
        verifyClaimFn: (claimId, {required action, catatanVerifikasi}) async {
          return LostFoundClaim(
            id: claimId,
            lostFoundItemId: 11,
            userId: 300,
            claimantName: 'Warga',
            keteranganKlaim: pendingClaim.keteranganKlaim,
            kontakPengklaim: pendingClaim.kontakPengklaim,
            status: action == 'approve' ? 'approved' : 'rejected',
            catatanVerifikasi: catatanVerifikasi,
            verifiedAt: DateTime(2026, 12, 28),
          );
        },
        confirmReturnFn: (id) async => sampleFoundMatch.copyWith(status: 'resolved'),
        markCandidateFn: (srcId, candId, {required action}) async => {'candidate_status': 'marked'},
      );

      await cubit.loadItems();
      await cubit.loadItemDetail(11);

      expect(cubit.state.claimsByItemId[11]?.length, 1);
      expect(cubit.state.matchesByItemId[11]?.recommendations.first.candidateItem.id, 10);

      final verifiedOk = await cubit.verifyClaim(11, 50, action: 'approve', catatanVerifikasi: 'Cocok');
      expect(verifiedOk, isTrue);
      expect(cubit.state.claimsByItemId[11]?.first.isApproved, isTrue);
      expect(cubit.state.items.firstWhere((i) => i.id == 11).status, 'claimed');

      final markOk = await cubit.markCandidate(11, 10, marked: true);
      expect(markOk, isTrue);
      expect(cubit.state.matchesByItemId[11]?.recommendations.first.isMarked, isTrue);

      final resolvedOk = await cubit.confirmReturn(11);
      expect(resolvedOk, isTrue);
      expect(cubit.state.items.firstWhere((i) => i.id == 11).status, 'resolved');

      await cubit.close();
    });
  });

  group('Widget Tests: Privasi Klaim, Form Klaim, & Panel ML TF-IDF', () {
    Future<void> pumpDetailWithRole(
      WidgetTester tester, {
      required User activeUser,
      required LostFound targetItem,
      List<LostFoundClaim> serverClaims = const [],
    }) async {
      SharedPreferences.setMockInitialValues({'auto_login': true});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = LocalDb.inMemory();
      await db.saveSession('token-xyz', activeUser);
      await db.replaceLostFound([sampleLost, sampleFoundMatch, sampleFoundUnrelated]);

      final authCubit = AuthCubit(
        db,
        getAutoLoginFn: () async => true,
        getMeFn: () async => throw const ApiException('Offline', 0),
        allowPrefsFallback: false,
      );
      await authCubit.checkLogin();

      final lfCubit = LostFoundCubit(
        db,
        getAllFn: () async => [sampleLost, sampleFoundMatch, sampleFoundUnrelated],
        getDetailFn: (id) async => LostFoundDetailPayload(
          item: targetItem,
          claims: serverClaims,
        ),
      );
      await lfCubit.loadItems();
      await lfCubit.loadItemDetail(targetItem.id!);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => ThemeCubit(db, ThemeMode.light)),
            BlocProvider(create: (_) => ConnectivityCubit()),
            BlocProvider(create: (_) => SettingsCubit(db)),
            BlocProvider(create: (_) => NavigationCubit()),
            BlocProvider.value(value: authCubit),
            BlocProvider(create: (_) => LaporanCubit(db)),
            BlocProvider.value(value: lfCubit),
            BlocProvider(create: (_) => StatusCubit(db)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: LostFoundDetailScreen(item: targetItem),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Pengguna non-pelapor melihat form klaim, panel ML, dan pesan privasi klaim', (tester) async {
      final warga = User(id: 300, name: 'Warga', email: 'warga@email.com', role: 'warga');
      await pumpDetailWithRole(tester, activeUser: warga, targetItem: sampleFoundMatch);

      final listScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Rekomendasi Kecocokan (TF-IDF + Cosine Similarity)'),
        250,
        scrollable: listScrollable,
      );
      expect(find.text('Rekomendasi Kecocokan (TF-IDF + Cosine Similarity)'), findsOneWidget);
      expect(find.text('Dompet Kulit Coklat Eiger'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('Daftar pengajuan klaim bersifat privat'),
        250,
        scrollable: listScrollable,
      );
      expect(
        find.textContaining('Daftar pengajuan klaim bersifat privat'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('Kirim Pengajuan Klaim'),
        250,
        scrollable: listScrollable,
      );
      expect(find.text('Ajukan Klaim Barang'), findsOneWidget);
      expect(find.text('Kirim Pengajuan Klaim'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Satpam melihat riwayat klaim privat, tombol verifikasi, dan Detail Perhitungan ML', (tester) async {
      final satpam = User(id: 2, name: 'Satpam', email: 'satpam@telkom.id', role: 'satpam');
      final pendingClaim = LostFoundClaim(
        id: 77,
        lostFoundItemId: 11,
        userId: 300,
        claimantName: 'Warga Pengklaim',
        keteranganKlaim: 'Terdapat stiker merah dan KTM atas nama Warga.',
        kontakPengklaim: '081234567890',
        status: 'pending',
      );

      await pumpDetailWithRole(
        tester,
        activeUser: satpam,
        targetItem: sampleFoundMatch,
        serverClaims: [pendingClaim],
      );

      expect(find.text('Konfirmasi Selesai (Resolved)'), findsOneWidget);

      final listScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Detail Perhitungan ML'),
        150,
        scrollable: listScrollable,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Detail Perhitungan ML')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detail Perhitungan ML'));
      await tester.pumpAndSettle();
      expect(find.text('Parameter & Breakdown TF-IDF'), findsOneWidget);
      expect(find.text('Tutup Detail ML'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Riwayat Pengajuan Klaim (1)'),
        250,
        scrollable: listScrollable,
      );
      expect(find.text('Riwayat Pengajuan Klaim (1)'), findsOneWidget);
      expect(find.text('Warga Pengklaim'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Setujui Klaim'),
        200,
        scrollable: listScrollable,
      );
      expect(find.text('Setujui Klaim'), findsOneWidget);
      expect(find.text('Tolak Klaim'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LostFoundListScreen menampilkan search bar dan filter status tanpa overflow', (tester) async {
      SharedPreferences.setMockInitialValues({'auto_login': true});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = LocalDb.inMemory();
      final user = User(id: 100, name: 'Mahasiswa', email: 'm@telkom.id', role: 'civitas');
      await db.saveSession('tok', user);
      await db.replaceLostFound([sampleLost, sampleFoundMatch]);

      final authCubit = AuthCubit(
        db,
        getAutoLoginFn: () async => true,
        getMeFn: () async => throw const ApiException('Offline', 0),
        allowPrefsFallback: false,
      );
      await authCubit.checkLogin();
      final lfCubit = LostFoundCubit(
        db,
        getAllFn: () async => [sampleLost, sampleFoundMatch],
      );
      await lfCubit.loadItems();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => ThemeCubit(db, ThemeMode.light)),
            BlocProvider(create: (_) => ConnectivityCubit()),
            BlocProvider(create: (_) => SettingsCubit(db)),
            BlocProvider(create: (_) => NavigationCubit()),
            BlocProvider.value(value: authCubit),
            BlocProvider(create: (_) => LaporanCubit(db)),
            BlocProvider.value(value: lfCubit),
            BlocProvider(create: (_) => StatusCubit(db)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const LostFoundListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Status Aktif'), findsOneWidget);
      expect(find.text('Detail & Klaim'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
