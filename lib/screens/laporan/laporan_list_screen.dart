import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../cubits/auth_cubit.dart';
import '../../cubits/auth_state.dart';
import '../../cubits/laporan_cubit.dart';
import '../../cubits/laporan_state.dart';
import '../../cubits/theme_cubit.dart';
import '../../models/laporan.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/info_view.dart';
import '../../widgets/status_theme_bar.dart';
import 'laporan_detail_screen.dart';
import 'laporan_form_screen.dart';
import 'satpam_laporan_dashboard_view.dart';

class LaporanListScreen extends StatefulWidget {
  const LaporanListScreen({super.key});

  @override
  State<LaporanListScreen> createState() => _LaporanListScreenState();
}

class _LaporanListScreenState extends State<LaporanListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cubit = context.read<LaporanCubit>();
      final st = cubit.state;
      if (st.reports.isEmpty && !st.isLoading && !st.isSyncing && st.lastSync == null) {
        cubit.loadReports();
      }
    });
  }

  Future<void> _openCreateForm(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const LaporanFormScreen()),
    );
  }

  Future<void> _deleteLaporan(BuildContext context, Laporan laporan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.delete_forever_rounded,
          color: AppColors.danger,
          size: 48,
        ),
        title: const Text('Hapus Laporan?'),
        content: Text(
          '"${laporan.judul}" akan dihapus permanen.',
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

    if (confirmed == true && laporan.id != null && context.mounted) {
      await context.read<LaporanCubit>().deleteReport(laporan.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeCubit? themeCubit;
    try {
      themeCubit = context.watch<ThemeCubit>();
    } catch (_) {
      themeCubit = null;
    }

    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        final user = authState.user;
        final isSatpam = user?.isSatpam == true;
        final isAdmin = user?.isAdmin == true;
        final showSvmDashboard = isSatpam || isAdmin;

        return BlocBuilder<LaporanCubit, LaporanState>(
          builder: (context, laporanState) {
            final laporanCubit = context.read<LaporanCubit>();
            final reports = laporanState.reports;
            final isDark = Theme.of(context).brightness == Brightness.dark;

            if (showSvmDashboard) {
              return Scaffold(
                appBar: AppBar(
                  title: Text(
                    isAdmin
                        ? 'Dashboard Kerusakan (Admin)'
                        : 'Dashboard Kerusakan (Satpam)',
                  ),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  flexibleSpace: Container(
                    decoration: const BoxDecoration(
                      gradient: AppColors.mainGradient,
                    ),
                  ),
                  actions: [
                    if (themeCubit != null)
                      IconButton(
                        tooltip: isDark ? 'Mode terang' : 'Mode gelap',
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                        ),
                        onPressed: themeCubit.toggleTheme,
                      ),
                    IconButton(
                      icon: const Icon(Icons.sync_rounded),
                      tooltip: 'Muat Ulang',
                      onPressed: () => laporanCubit.syncReports(notify: true),
                    ),
                  ],
                ),
                body: SatpamLaporanDashboardView(
                  roleMode: isAdmin
                      ? SvmDashboardRole.admin
                      : SvmDashboardRole.satpam,
                  liveReports: reports,
                  isLoading: laporanState.isLoading,
                  apiError: laporanState.errorText ??
                      (laporanState.isOffline
                          ? 'Mode offline — menampilkan data cache tersimpan.'
                          : null),
                  onRefresh: () => laporanCubit.syncReports(notify: true),
                  onOpenLaporanDetail: (laporan) async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => LaporanDetailScreen(laporan: laporan),
                      ),
                    );
                  },
                ),
                floatingActionButton: isAdmin
                    ? FloatingActionButton.extended(
                        onPressed: () => _openCreateForm(context),
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Buat Laporan'),
                      )
                    : null,
              );
            }

            final activeCount = reports.where((l) {
              final st = l.status?.toLowerCase();
              return st == 'pending' ||
                  st == 'validated' ||
                  st == 'in_progress';
            }).length;

            return Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () => _openCreateForm(context),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Buat Laporan'),
              ),
              body: Column(
                children: [
                  CurvedGradientHeader(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (Navigator.canPop(context)) ...[
                              HeaderCircleButton(
                                icon: Icons.arrow_back_rounded,
                                onTap: () => Navigator.pop(context),
                              ),
                              const SizedBox(width: 10),
                            ],
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Laporan Kerusakan',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Pantau & laporkan fasilitas kampus',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            HeaderCircleButton(
                              icon: Icons.refresh_rounded,
                              tooltip: 'Muat Ulang',
                              onTap: () =>
                                  laporanCubit.syncReports(notify: true),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: HeaderStatBox(
                                icon: Icons.build_circle_rounded,
                                value: '${reports.length}',
                                label: 'Total Laporan',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: HeaderStatBox(
                                icon: Icons.pending_actions_rounded,
                                value: '$activeCount',
                                label: 'Dalam Proses',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  StatusThemeBar(
                    isOffline: laporanState.isOffline,
                    isSyncing: laporanState.isSyncing,
                    lastSync: laporanState.lastSync,
                    onSync: () => laporanCubit.syncReports(notify: true),
                  ),
                  Expanded(
                    child: laporanState.isLoading && reports.isEmpty
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : laporanState.errorText != null && reports.isEmpty
                            ? InfoView(
                                icon: Icons.cloud_off_rounded,
                                title: 'Oops, gagal terhubung',
                                subtitle: laporanState.errorText!,
                                buttonText: 'Coba Lagi',
                                onPressed: laporanCubit.loadReports,
                              )
                            : reports.isEmpty
                                ? RefreshIndicator(
                                    color: AppColors.primary,
                                    onRefresh: laporanCubit.loadReports,
                                    child: ListView(
                                      children: const [
                                        SizedBox(height: 40),
                                        InfoView(
                                          icon: Icons.inbox_rounded,
                                          title: 'Belum ada laporan',
                                          subtitle:
                                              'Tekan tombol Buat Laporan di kanan bawah untuk melapor kerusakan fasilitas.',
                                        ),
                                      ],
                                    ),
                                  )
                                : RefreshIndicator(
                                    color: AppColors.primary,
                                    onRefresh: () =>
                                        laporanCubit.syncReports(notify: true),
                                    child: ListView.builder(
                                      padding: const EdgeInsets.fromLTRB(
                                        20,
                                        16,
                                        20,
                                        100,
                                      ),
                                      itemCount: reports.length + 1,
                                      itemBuilder: (context, index) {
                                        if (index == 0) {
                                          return const Padding(
                                            padding:
                                                EdgeInsets.only(bottom: 14),
                                            child: Text(
                                              'Daftar Laporan',
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          );
                                        }
                                        final laporan = reports[index - 1];
                                        return _buildLaporanCard(
                                          context,
                                          laporan,
                                          isDark,
                                          index - 1,
                                        );
                                      },
                                    ),
                                  ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLaporanCard(
    BuildContext context,
    Laporan laporan,
    bool isDark,
    int index,
  ) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    final accentColor = AppColors.cardColors[
        (laporan.id ?? index) % AppColors.cardColors.length];
    final initial =
        laporan.judul.isEmpty ? '?' : laporan.judul[0].toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => LaporanDetailScreen(laporan: laporan),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              laporan.judul,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            iconSize: 20,
                            onSelected: (value) async {
                              if (value == 'edit') {
                                await Navigator.push<void>(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        LaporanFormScreen(laporan: laporan),
                                  ),
                                );
                              } else if (value == 'delete') {
                                _deleteLaporan(context, laporan);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_rounded, size: 18),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_rounded,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Hapus',
                                      style: TextStyle(color: AppColors.danger),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.textGrey,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              laporan.lokasi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (laporan.deskripsi.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          laporan.deskripsi,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.4,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: AppColors.textGrey,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              laporan.createdAt != null
                                  ? dateFormat.format(laporan.createdAt!)
                                  : '-',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ),
                          if (laporan.foto != null &&
                              laporan.foto!.isNotEmpty) ...[
                            const Icon(
                              Icons.image_rounded,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (laporan.status != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(laporan.status!)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                laporan.status!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _getStatusColor(laporan.status!),
                                  fontWeight: FontWeight.bold,
                                ),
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
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
      case 'menunggu':
        return AppColors.warning;
      case 'validated':
      case 'tervalidasi':
        return AppColors.info;
      case 'in_progress':
      case 'proses':
      case 'diproses':
        return const Color(0xFF6366F1);
      case 'completed':
      case 'selesai':
      case 'done':
        return AppColors.success;
      case 'ditolak':
      case 'rejected':
        return AppColors.danger;
      default:
        return AppColors.textGrey;
    }
  }
}
