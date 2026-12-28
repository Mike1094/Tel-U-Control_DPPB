import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../cubits/auth_cubit.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/lost_found_state.dart';
import '../../models/lost_found.dart';
import '../../models/lost_found_claim.dart';
import '../../models/lost_found_match.dart';
import '../../models/user.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/image_picker_field.dart';
import '../../widgets/image_zoom_viewer.dart';
import 'lost_found_form_screen.dart';

class LostFoundDetailScreen extends StatefulWidget {
  final LostFound item;

  const LostFoundDetailScreen({super.key, required this.item});

  @override
  State<LostFoundDetailScreen> createState() => _LostFoundDetailScreenState();
}

class _LostFoundDetailScreenState extends State<LostFoundDetailScreen> {
  final _claimFormKey = GlobalKey<FormState>();
  final _keteranganKlaimController = TextEditingController();
  final _kontakPengklaimController = TextEditingController();
  final Map<int, TextEditingController> _catatanControllers = {};
  final ImagePicker _picker = ImagePicker();
  File? _selectedClaimProof;
  bool _showMlDetails = false;
  final Set<int> _expandedCompareIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthCubit>().state.user;
      if (_kontakPengklaimController.text.isEmpty &&
          user?.phone != null &&
          user!.phone!.isNotEmpty) {
        _kontakPengklaimController.text = user.phone!;
      }
      final id = widget.item.id;
      final state = context.read<LostFoundCubit>().state;
      // Muat detail server hanya jika tidak dalam kondisi offline yang disetel eksplisit
      // dan item belum memiliki cache ML di state saat test sinkron.
      if (id != null && !state.isOffline && user != null) {
        context.read<LostFoundCubit>().loadItemDetail(id);
      }
    });
  }

  @override
  void dispose() {
    _keteranganKlaimController.dispose();
    _kontakPengklaimController.dispose();
    for (final c in _catatanControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _noteControllerFor(int claimId) {
    return _catatanControllers.putIfAbsent(
      claimId,
      () => TextEditingController(),
    );
  }

  Future<void> _pickProofImage(ImageSource source) async {
    final file = await ImagePickerField.pickImage(
      context,
      source: source,
      picker: _picker,
    );
    if (file != null && mounted) {
      setState(() => _selectedClaimProof = file);
    }
  }

  Future<void> _deleteItem(BuildContext context, LostFound current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.delete_forever_rounded,
          color: AppColors.danger,
          size: 48,
        ),
        title: const Text('Hapus Data?'),
        content: Text(
          '"${current.namaBarang}" akan dihapus permanen.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && current.id != null && context.mounted) {
      final success = await context.read<LostFoundCubit>().deleteItem(
        current.id!,
      );
      if (success && context.mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  Future<void> _submitClaim(LostFound current) async {
    if (current.id == null) return;
    if (!_claimFormKey.currentState!.validate()) return;

    final cubit = context.read<LostFoundCubit>();
    final ok = await cubit.submitClaim(
      current.id!,
      keteranganKlaim: _keteranganKlaimController.text.trim(),
      kontakPengklaim: _kontakPengklaimController.text.trim(),
      fotoBukti: _selectedClaimProof,
    );

    if (!mounted) return;
    final st = cubit.state;
    if (ok) {
      _keteranganKlaimController.clear();
      setState(() => _selectedClaimProof = null);
    }
    if (st.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(st.message!),
          backgroundColor: st.isError ? AppColors.danger : AppColors.success,
        ),
      );
    }
  }

  Future<void> _verifyClaim(
    LostFound current,
    LostFoundClaim claim,
    String action,
  ) async {
    if (current.id == null) return;
    final cubit = context.read<LostFoundCubit>();
    final note = _noteControllerFor(claim.id).text.trim();
    await cubit.verifyClaim(
      current.id!,
      claim.id,
      action: action,
      catatanVerifikasi: note.isEmpty ? null : note,
    );
    if (!mounted) return;
    final st = cubit.state;
    if (st.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(st.message!),
          backgroundColor: st.isError ? AppColors.danger : AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFormat = DateFormat('dd MMMM yyyy, HH:mm');
    final User? currentUser = context.watch<AuthCubit>().state.user;

    return BlocBuilder<LostFoundCubit, LostFoundState>(
      builder: (context, state) {
        final cubit = context.read<LostFoundCubit>();
        final current = state.items.firstWhere(
          (i) => i.id != null && i.id == widget.item.id,
          orElse: () => widget.item,
        );

        final bool isOwner = currentUser != null &&
            current.userId != null &&
            currentUser.id == current.userId;
        final bool isAdmin = currentUser?.isAdmin ?? false;
        final bool isSatpam = currentUser?.isSatpam ?? false;

        // Privasi klaim: hanya Pelapor, Admin, dan Satpam
        final bool canViewClaims =
            currentUser != null && (isOwner || isAdmin || isSatpam);
        final bool canResolve =
            current.status != 'resolved' && canViewClaims;
        final bool canModify = currentUser == null || isOwner || isAdmin;
        final bool canMarkCandidate =
            currentUser == null || isOwner || isAdmin || isSatpam;
        final bool canViewMlDrawer =
            currentUser == null || isOwner || isAdmin || isSatpam;

        final claims = current.id != null
            ? (state.claimsByItemId[current.id!] ??
                current.claims ??
                const <LostFoundClaim>[])
            : const <LostFoundClaim>[];
        final matchResult = cubit.ensureMatchesForItem(current);
        final isLoadingMatches =
            current.id != null && state.loadingMatchesItemIds.contains(current.id!);

        return Scaffold(
          body: Column(
            children: [
              CurvedGradientHeader(
                padding: EdgeInsets.fromLTRB(12, topPadding + 8, 12, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        HeaderCircleButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.pop(context),
                        ),
                        const Spacer(),
                        if (canModify) ...[
                          HeaderCircleButton(
                            icon: Icons.edit_rounded,
                            tooltip: 'Edit Data',
                            onTap: () => Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    LostFoundFormScreen(item: current),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          HeaderCircleButton(
                            icon: Icons.delete_rounded,
                            tooltip: 'Hapus Data',
                            onTap: () => _deleteItem(context, current),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              HeaderPillBadge(
                                icon: current.isLost
                                    ? Icons.search_off_rounded
                                    : Icons.volunteer_activism_rounded,
                                text: current.isLost
                                    ? 'BARANG HILANG'
                                    : 'BARANG TEMUAN',
                              ),
                              if (current.id != null)
                                HeaderPillBadge(text: 'ID #${current.id}'),
                              if (current.status != null &&
                                  current.status!.isNotEmpty)
                                HeaderPillBadge(
                                  icon: Icons.flag_rounded,
                                  text: current.status!,
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            current.namaBarang,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 15,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  current.lokasi,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 14,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  current.createdAt != null
                                      ? dateFormat.format(current.createdAt!)
                                      : '-',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (state.isSaving)
                const LinearProgressIndicator(color: AppColors.primary),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => current.id != null
                      ? cubit.loadItemDetail(current.id!)
                      : Future<void>.value(),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (current.isLost &&
                          (current.status ?? 'open') == 'open' &&
                          currentUser != null &&
                          !isOwner &&
                          current.id != null) ...[
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.success,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Saya Menemukan Barang Ini'),
                          onPressed: () => Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => LostFoundFormScreen(
                                initialJenis: 'ditemukan',
                                initialLinkedLostId: current.id,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (canResolve && current.id != null) ...[
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.verified_rounded),
                          label: const Text('Konfirmasi Selesai (Resolved)'),
                          onPressed: state.isSaving
                              ? null
                              : () async {
                                  final ok =
                                      await cubit.confirmReturn(current.id!);
                                  if (context.mounted &&
                                      cubit.state.message != null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(cubit.state.message!),
                                        backgroundColor: ok
                                            ? AppColors.success
                                            : AppColors.danger,
                                      ),
                                    );
                                  }
                                },
                        ),
                        const SizedBox(height: 16),
                      ],
                      _buildSectionCard(
                        context,
                        isDark: isDark,
                        icon: Icons.notes_rounded,
                        title: 'Deskripsi Barang',
                        child: Text(
                          current.deskripsi,
                          style: const TextStyle(fontSize: 15.5, height: 1.7),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildSectionCard(
                        context,
                        isDark: isDark,
                        icon: Icons.info_outline_rounded,
                        title: 'Informasi Barang',
                        child: Column(
                          children: [
                            _infoRow(
                              'Kategori',
                              current.isLost ? 'Barang Hilang' : 'Barang Temuan',
                            ),
                            const SizedBox(height: 10),
                            _infoRow('Lokasi', current.lokasi),
                            if (current.reporterName != null &&
                                current.reporterName!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              _infoRow('Pelapor', current.reporterName!),
                            ],
                            if ((current.reporterPhone ??
                                    current.reporterEmail) !=
                                null) ...[
                              const SizedBox(height: 10),
                              _infoRow(
                                'Kontak Pelapor',
                                current.reporterPhone ?? current.reporterEmail!,
                              ),
                            ],
                            if (current.status != null &&
                                current.status!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              _infoRow('Status', current.status!),
                            ],
                            if (current.linkedLostItem != null) ...[
                              const SizedBox(height: 10),
                              _infoRow(
                                'Terkait Hilang',
                                '${current.linkedLostItem!.namaBarang} (#${current.linkedLostItem!.id})',
                              ),
                            ] else if (current.linkedLostId != null) ...[
                              const SizedBox(height: 10),
                              _infoRow(
                                'ID Laporan Terkait',
                                '#${current.linkedLostId}',
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (current.hasFoto) ...[
                        const SizedBox(height: 16),
                        _buildSectionCard(
                          context,
                          isDark: isDark,
                          icon: Icons.photo_rounded,
                          title: 'Foto Barang',
                          child: ZoomableImagePreview(
                            imageUrl: current.foto,
                            localImagePath: current.localFoto,
                            title: current.namaBarang,
                            heroTag:
                                'lost-found-foto-${current.id ?? current.hashCode}',
                          ),
                        ),
                      ],

                      // PANEL REKOMENDASI KECOCOKAN ML (TF-IDF + COSINE SIMILARITY)
                      const SizedBox(height: 16),
                      _buildMlRecommendationsSection(
                        context,
                        isDark: isDark,
                        current: current,
                        matchResult: matchResult,
                        isLoading: isLoadingMatches,
                        canMarkCandidate: canMarkCandidate,
                        canViewMlDrawer: canViewMlDrawer,
                        cubit: cubit,
                      ),

                      // PANEL RIWAYAT PENGAJUAN KLAIM (PRIVAT)
                      const SizedBox(height: 16),
                      _buildClaimsHistorySection(
                        context,
                        isDark: isDark,
                        current: current,
                        claims: claims,
                        canViewClaims: canViewClaims,
                        isSaving: state.isSaving,
                        dateFormat: dateFormat,
                      ),

                      // PANEL AJUKAN KLAIM BARANG
                      const SizedBox(height: 16),
                      _buildClaimFormSection(
                        context,
                        isDark: isDark,
                        current: current,
                        currentUser: currentUser,
                        isOwner: isOwner,
                        claims: claims,
                        isSaving: state.isSaving,
                      ),

                      if (current.updatedAt != null) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: Text(
                            'Terakhir diperbarui: ${dateFormat.format(current.updatedAt!)}',
                            style: const TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMlRecommendationsSection(
    BuildContext context, {
    required bool isDark,
    required LostFound current,
    required LostFoundMatchResult matchResult,
    required bool isLoading,
    required bool canMarkCandidate,
    required bool canViewMlDrawer,
    required LostFoundCubit cubit,
  }) {
    final recs = matchResult.recommendations;
    final params = matchResult.mlParameters;
    final targetLabel =
        matchResult.targetJenis == 'ditemukan' ? 'Barang Temuan' : 'Barang Hilang';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Rekomendasi Kecocokan (TF-IDF + Cosine Similarity)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _badgeChip(
                '${recs.length} Kandidat ≥ ${params.thresholdPercent.toStringAsFixed(0)}%',
                AppColors.info,
              ),
              if (matchResult.fromCache)
                _badgeChip('Tersimpan', AppColors.textGrey)
              else if (matchResult.computedLocally)
                _badgeChip('Analisis Lokal', AppColors.warning),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Membandingkan kemiripan teks terhadap laporan $targetLabel aktif.',
            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canViewMlDrawer)
                OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _showMlDetails = !_showMlDetails),
                  icon: const Icon(Icons.analytics_outlined, size: 17),
                  label: Text(
                    _showMlDetails ? 'Tutup Detail ML' : 'Detail Perhitungan ML',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: isLoading || current.id == null
                    ? null
                    : () => cubit.recalculateMatches(current),
                icon: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 17),
                label: Text(
                  isLoading ? 'Menghitung...' : 'Hitung Ulang Kecocokan',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          if (canViewMlDrawer && _showMlDetails) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.grey.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Parameter & Breakdown TF-IDF',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _metricBox('Dokumen (N)', '${params.documentCount}'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _metricBox(
                          'Vocab (|V|)',
                          '${params.vocabularySize}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _metricBox(
                          'Threshold',
                          '${params.thresholdPercent.toStringAsFixed(0)}%',
                        ),
                      ),
                    ],
                  ),
                  if (params.sourceTokens.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Token Hasil Preprocessing:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: params.sourceTokens
                          .map(
                            (t) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.grey.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                t,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (params.allCandidateScores.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Breakdown Skor Seluruh Kandidat:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...params.allCandidateScores.map(
                      (row) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '#${row.candidateId} ${row.namaBarang}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${row.similarityScore.toStringAsFixed(3)} (${row.similarityPercent.toStringAsFixed(1)}%)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: row.meetsThreshold
                                    ? AppColors.success
                                    : AppColors.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const Divider(height: 24),
          if (matchResult.status == 'insufficient_text')
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                matchResult.message ??
                    'Teks laporan terlalu singkat untuk dianalisis.',
                style: const TextStyle(fontSize: 12.5),
              ),
            )
          else if (recs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.03)
                    : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.grey.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    size: 30,
                    color: AppColors.textGrey,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Belum ada kandidat kecocokan di atas ${params.thresholdPercent.toStringAsFixed(0)}%',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (matchResult.message != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      matchResult.message!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ],
              ),
            )
          else
            Column(
              children: recs
                  .map(
                    (rec) => _buildMatchCard(
                      context,
                      isDark: isDark,
                      current: current,
                      rec: rec,
                      canMarkCandidate: canMarkCandidate,
                      cubit: cubit,
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildMatchCard(
    BuildContext context, {
    required bool isDark,
    required LostFound current,
    required LostFoundMatchRecommendation rec,
    required bool canMarkCandidate,
    required LostFoundCubit cubit,
  }) {
    final cand = rec.candidateItem;
    final candId = cand.id ?? cand.hashCode;
    final isComparing = _expandedCompareIds.contains(candId);
    final levelColor = switch (rec.matchLevelKey) {
      'sangat_mirip' => AppColors.success,
      'cukup_mirip' => AppColors.warning,
      _ => AppColors.textGrey,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: rec.isMarked
            ? AppColors.success.withValues(alpha: 0.06)
            : Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: rec.isMarked
              ? AppColors.success
              : Colors.grey.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _badgeChip(
                cand.isLost ? 'HILANG' : 'DITEMUKAN',
                cand.isLost ? AppColors.danger : AppColors.info,
              ),
              if (rec.isMarked)
                _badgeChip('Ditandai Kandidat', AppColors.success),
              _badgeChip(rec.matchLevel, levelColor),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${rec.similarityPercent.toStringAsFixed(1)}% (${rec.similarityScore.toStringAsFixed(3)})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            cand.namaBarang,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 2),
          Text(
            'Lokasi: ${cand.lokasi}${cand.reporterName != null ? ' • Pelapor: ${cand.reporterName}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (rec.similarityScore).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: Colors.grey.withValues(alpha: 0.25),
              valueColor: AlwaysStoppedAnimation<Color>(levelColor),
            ),
          ),
          if (cand.deskripsi.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              cand.deskripsi,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ],
          if (rec.topMatchedTerms.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: rec.topMatchedTerms
                  .map(
                    (t) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        '#${t.term} ${t.sharePercent.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    if (isComparing) {
                      _expandedCompareIds.remove(candId);
                    } else {
                      _expandedCompareIds.add(candId);
                    }
                  });
                },
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  isComparing ? 'Tutup Bandingkan' : 'Bandingkan',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (canMarkCandidate &&
                  current.id != null &&
                  cand.id != null)
                OutlinedButton(
                  onPressed: () => cubit.markCandidate(
                    current.id!,
                    cand.id!,
                    marked: !rec.isMarked,
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor:
                        rec.isMarked ? AppColors.success : null,
                  ),
                  child: Text(
                    rec.isMarked ? 'Batalkan Tanda' : 'Tandai Kandidat',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ElevatedButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => LostFoundDetailScreen(item: cand),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  cand.isFound ? 'Detail & Klaim' : 'Detail & Verifikasi',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (isComparing) ...[
            const Divider(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.grey.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _compareBlock(
                    title: 'Laporan Ini (${current.jenis.toUpperCase()})',
                    item: current,
                    accentColor: AppColors.primary,
                  ),
                  const Divider(height: 16),
                  _compareBlock(
                    title:
                        'Kandidat (${cand.jenis.toUpperCase()}) • ${rec.similarityPercent.toStringAsFixed(1)}%',
                    item: cand,
                    accentColor: AppColors.info,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _compareBlock({
    required String title,
    required LostFound item,
    required Color accentColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: accentColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          item.namaBarang,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
        ),
        Text(
          'Lokasi: ${item.lokasi}',
          style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
        const SizedBox(height: 2),
        Text(
          item.deskripsi,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildClaimsHistorySection(
    BuildContext context, {
    required bool isDark,
    required LostFound current,
    required List<LostFoundClaim> claims,
    required bool canViewClaims,
    required bool isSaving,
    required DateFormat dateFormat,
  }) {
    if (!canViewClaims) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppColors.softShadow(isDark),
        ),
        child: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: AppColors.textGrey),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Daftar pengajuan klaim bersifat privat dan hanya dapat dilihat oleh pelapor barang, Admin, dan Satpam.',
                style: TextStyle(fontSize: 13, color: AppColors.textGrey),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_turned_in_rounded,
                  color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Riwayat Pengajuan Klaim (${claims.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _badgeChip('Privat: Pelapor, Admin & Satpam', AppColors.textGrey),
          const Divider(height: 24),
          if (claims.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'Belum ada pengajuan klaim untuk barang ini.',
                  style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                ),
              ),
            )
          else
            Column(
              children: claims.map((claim) {
                final statusColor = claim.isApproved
                    ? AppColors.success
                    : claim.isRejected
                        ? AppColors.danger
                        : AppColors.warning;
                final statusLabel = claim.isApproved
                    ? 'Klaim Disetujui'
                    : claim.isRejected
                        ? 'Klaim Ditolak'
                        : 'Menunggu Verifikasi';

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  claim.claimantName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  'Kontak: ${claim.kontakPengklaim}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _badgeChip(statusLabel, statusColor),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        claim.keteranganKlaim,
                        style: const TextStyle(fontSize: 13.5, height: 1.4),
                      ),
                      if (claim.hasFotoBukti) ...[
                        const SizedBox(height: 10),
                        ZoomableImagePreview(
                          imageUrl: claim.fotoBuktiUrl,
                          title: 'Bukti Klaim #${claim.id}',
                          heroTag: 'claim-bukti-${claim.id}',
                        ),
                      ],
                      if (claim.verifiedAt != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Diverifikasi oleh ${claim.verifierName ?? '-'} • ${dateFormat.format(claim.verifiedAt!)}${claim.catatanVerifikasi != null && claim.catatanVerifikasi!.isNotEmpty ? '\nCatatan: ${claim.catatanVerifikasi}' : ''}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                      if (claim.isPending) ...[
                        const Divider(height: 20),
                        TextField(
                          controller: _noteControllerFor(claim.id),
                          decoration: InputDecoration(
                            hintText: 'Catatan verifikasi (opsional)',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.success,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: isSaving
                                    ? null
                                    : () => _verifyClaim(
                                          current,
                                          claim,
                                          'approve',
                                        ),
                                child: const Text('Setujui Klaim'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.danger,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: isSaving
                                    ? null
                                    : () => _verifyClaim(
                                          current,
                                          claim,
                                          'reject',
                                        ),
                                child: const Text('Tolak Klaim'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildClaimFormSection(
    BuildContext context, {
    required bool isDark,
    required LostFound current,
    required User? currentUser,
    required bool isOwner,
    required List<LostFoundClaim> claims,
    required bool isSaving,
  }) {
    final myClaims = currentUser == null
        ? const <LostFoundClaim>[]
        : claims.where((c) => c.userId == currentUser.id).toList();
    final hasPendingClaim = myClaims.any((c) => c.isPending);
    final wasRejected = !hasPendingClaim && myClaims.any((c) => c.isRejected);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.how_to_reg_rounded, color: AppColors.primary),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ajukan Klaim Barang',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          if (current.status == 'resolved')
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Kasus barang ini telah diselesaikan (Resolved). Pengajuan klaim sudah ditutup.',
                style: TextStyle(fontSize: 13),
              ),
            )
          else if (isOwner)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Anda adalah pelapor barang ini. Anda dapat memverifikasi klaim masuk melalui daftar riwayat di atas.',
                style: TextStyle(fontSize: 13),
              ),
            )
          else if (hasPendingClaim)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Pengajuan klaim Anda sedang menunggu proses verifikasi oleh Satuan Keamanan / Admin / Pelapor.',
                style: TextStyle(fontSize: 13),
              ),
            )
          else if (currentUser == null)
            const Text(
              'Masuk sebagai pengguna terautentikasi untuk mengajukan klaim kepemilikan barang.',
              style: TextStyle(fontSize: 13, color: AppColors.textGrey),
            )
          else
            Form(
              key: _claimFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wasRejected) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Pengajuan klaim Anda sebelumnya ditolak. Anda dapat mengajukan ulang dengan bukti yang lebih jelas.',
                        style: TextStyle(fontSize: 12, color: AppColors.danger),
                      ),
                    ),
                  ],
                  Text(
                    current.isFound
                        ? 'Merasa barang temuan ini milik Anda? Cantumkan ciri kepemilikan spesifik untuk verifikasi.'
                        : 'Mengetahui atau menemukan barang hilang ini? Kirimkan informasi verifikasi dan kontak Anda.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textGrey,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _keteranganKlaimController,
                    label: 'Keterangan / Bukti Kepemilikan',
                    hintText: 'Jelaskan ciri khusus (stiker, isi, nomor seri)...',
                    icon: Icons.description_outlined,
                    maxLines: 3,
                    validator: (val) {
                      if (val == null || val.trim().length < 5) {
                        return 'Keterangan klaim minimal 5 karakter';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _kontakPengklaimController,
                    label: 'Kontak yang Dapat Dihubungi',
                    hintText: 'No. WhatsApp / Telepon aktif',
                    icon: Icons.phone_outlined,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Kontak pengklaim wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  ImagePickerField(
                    selectedFile: _selectedClaimProof,
                    label: 'Foto Bukti Pendukung (Opsional)',
                    helperText: 'Mis. nota pembelian, KTM, atau foto barang (maks. 2 MB).',
                    previewTitle: 'Foto Bukti Klaim',
                    enabled: !isSaving,
                    onPickCamera: () => _pickProofImage(ImageSource.camera),
                    onPickGallery: () => _pickProofImage(ImageSource.gallery),
                    onClearSelected: () =>
                        setState(() => _selectedClaimProof = null),
                  ),
                  const SizedBox(height: 16),
                  GradientButton(
                    text: 'Kirim Pengajuan Klaim',
                    icon: Icons.send_rounded,
                    isLoading: isSaving,
                    onPressed: () => _submitClaim(current),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required bool isDark,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textGrey, fontSize: 13.5),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _badgeChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _metricBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: AppColors.textGrey),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
