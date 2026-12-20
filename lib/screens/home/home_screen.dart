import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../cubits/auth_cubit.dart';
import '../../cubits/auth_state.dart';
import '../../cubits/connectivity_cubit.dart';
import '../../cubits/laporan_cubit.dart';
import '../../cubits/laporan_state.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/lost_found_state.dart';
import '../../cubits/navigation_cubit.dart';
import '../../models/laporan.dart';
import '../../models/user.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/status_theme_bar.dart';
import '../auth/login_screen.dart';
import '../laporan/laporan_detail_screen.dart';
import '../laporan/laporan_list_screen.dart';
import '../lost_found/lost_found_list_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../status/status_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navigationCubit = context.read<NavigationCubit>();

    final screens = [
      DashboardTab(onSelectTab: navigationCubit.setIndex),
      const LaporanListScreen(),
      const LostFoundListScreen(),
      const ProfileScreen(),
    ];

    return BlocBuilder<NavigationCubit, int>(
      builder: (context, currentIndex) {
        final safeIndex = currentIndex.clamp(0, screens.length - 1);
        return Scaffold(
          body: screens[safeIndex],
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: safeIndex,
              onTap: navigationCubit.setIndex,
              type: BottomNavigationBarType.fixed,
              backgroundColor: Theme.of(context).cardColor,
              elevation: 0,
              selectedItemColor: AppColors.primary,
              unselectedItemColor: AppColors.textGrey,
              selectedFontSize: 12,
              unselectedFontSize: 12,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.build_circle_outlined),
                  activeIcon: Icon(Icons.build_circle_rounded),
                  label: 'Kerusakan',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.inventory_2_outlined),
                  activeIcon: Icon(Icons.inventory_2_rounded),
                  label: 'Lost & Found',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline_rounded),
                  activeIcon: Icon(Icons.person_rounded),
                  label: 'Profil',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class DashboardTab extends StatelessWidget {
  final ValueChanged<int>? onSelectTab;

  const DashboardTab({super.key, this.onSelectTab});

  Future<void> _syncAll(BuildContext context) async {
    final authCubit = context.read<AuthCubit>();
    final laporanCubit = context.read<LaporanCubit>();
    final lostFoundCubit = context.read<LostFoundCubit>();

    await Future.wait([
      authCubit.refreshProfile(),
      laporanCubit.syncReports(notify: true),
      lostFoundCubit.syncItems(),
    ]);
  }

  String _roleLabel(String? role) {
    switch (role?.toLowerCase()) {
      case 'admin':
        return 'Administrator Kampus';
      case 'satpam':
        return 'Petugas Keamanan (Satpam)';
      case 'warga':
        return 'Warga Sekitar Kampus';
      case 'civitas':
        return 'Civitas Akademika';
      default:
        return 'Smart Campus Telkom University';
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.logout_rounded,
          color: AppColors.danger,
          size: 44,
        ),
        title: const Text('Konfirmasi Logout'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari sesi Tel-U Control?',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final laporanCubit = context.read<LaporanCubit>();
      final lostFoundCubit = context.read<LostFoundCubit>();
      final authCubit = context.read<AuthCubit>();
      final navigationCubit = context.read<NavigationCubit>();

      await laporanCubit.clear();
      await lostFoundCubit.clear();
      await authCubit.logout();
      navigationCubit.reset();

      if (!context.mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showProfileSheet(BuildContext context, User? user) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: AppColors.mainGradient,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  user?.name.isNotEmpty == true
                      ? user!.name[0].toUpperCase()
                      : 'T',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                user?.name ?? 'Pengguna Tel-U Control',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user?.email ?? _roleLabel(user?.role),
                style: const TextStyle(color: AppColors.textGrey),
              ),
              if (user?.role != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _roleLabel(user?.role),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.settings_rounded),
                        label: const Text('Pengaturan'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _confirmLogout(context);
                        },
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Logout'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        return BlocBuilder<LaporanCubit, LaporanState>(
          builder: (context, laporanState) {
            return BlocBuilder<LostFoundCubit, LostFoundState>(
              builder: (context, lostFoundState) {
                final isOnline = context.watch<ConnectivityCubit>().state;
                final user = authState.user;
                final isSyncing =
                    laporanState.isSyncing || lostFoundState.isSyncing;
                final isOffline = !isOnline ||
                    authState.isOfflineSession ||
                    laporanState.isOffline ||
                    lostFoundState.isOffline;
                final lastSync =
                    laporanState.lastSync ?? lostFoundState.lastSync;

                return Column(
                  children: [
                    CurvedGradientHeader(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Image.asset(
                                  'assets/LogoTU.png',
                                  width: 34,
                                  height: 34,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user == null
                                          ? 'Halo, Civitas'
                                          : 'Halo, ${user.name}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _roleLabel(user?.role),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () => _showProfileSheet(context, user),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: CircleAvatar(
                                    radius: 20,
                                    backgroundColor:
                                        AppColors.primary.withValues(alpha: 0.14),
                                    child: Text(
                                      user?.name.isNotEmpty == true
                                          ? user!.name[0].toUpperCase()
                                          : 'T',
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: HeaderStatBox(
                                  icon: Icons.build_circle_rounded,
                                  value: '${laporanState.reports.length}',
                                  label: 'Laporan Kerusakan',
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: HeaderStatBox(
                                  icon: Icons.inventory_2_rounded,
                                  value: '${lostFoundState.items.length}',
                                  label: 'Lost & Found',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    StatusThemeBar(
                      isOffline: isOffline,
                      isSyncing: isSyncing,
                      lastSync: lastSync,
                      onSync: () => _syncAll(context),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        color: AppColors.primary,
                        onRefresh: () => _syncAll(context),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                          children: [
                            const Text(
                              'Menu Layanan',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 14),
                            GridView.count(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 1.08,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              children: [
                                _buildMenuCard(
                                  context,
                                  isDark: isDark,
                                  icon: Icons.build_circle_rounded,
                                  title: 'Laporan Kerusakan',
                                  subtitle: 'Aduan fasilitas & SLA',
                                  color: AppColors.primary,
                                  onTap: () {
                                    if (onSelectTab != null) {
                                      onSelectTab!(1);
                                    } else {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const LaporanListScreen(),
                                        ),
                                      );
                                    }
                                  },
                                ),
                                _buildMenuCard(
                                  context,
                                  isDark: isDark,
                                  icon: Icons.search_off_rounded,
                                  title: 'Barang Hilang',
                                  subtitle: 'Laporkan barang hilang',
                                  color: AppColors.warning,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => const LostFoundListScreen(
                                        initialFilter: 'hilang',
                                      ),
                                    ),
                                  ),
                                ),
                                _buildMenuCard(
                                  context,
                                  isDark: isDark,
                                  icon: Icons.inventory_2_rounded,
                                  title: 'Barang Temuan',
                                  subtitle: 'Catat barang temuan',
                                  color: AppColors.success,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => const LostFoundListScreen(
                                        initialFilter: 'ditemukan',
                                      ),
                                    ),
                                  ),
                                ),
                                _buildMenuCard(
                                  context,
                                  isDark: isDark,
                                  icon: Icons.list_alt_rounded,
                                  title: 'Semua Lost & Found',
                                  subtitle: 'Pantau barang kampus',
                                  color: AppColors.info,
                                  onTap: () {
                                    if (onSelectTab != null) {
                                      onSelectTab!(2);
                                    } else {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const LostFoundListScreen(),
                                        ),
                                      );
                                    }
                                  },
                                ),
                                _buildMenuCard(
                                  context,
                                  isDark: isDark,
                                  icon: Icons.door_front_door_rounded,
                                  title: 'Status Gate',
                                  subtitle: 'Kondisi gerbang kampus',
                                  color: const Color(0xFF8E44AD),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const StatusScreen(initialTab: 0),
                                    ),
                                  ),
                                ),
                                _buildMenuCard(
                                  context,
                                  isDark: isDark,
                                  icon: Icons.traffic_rounded,
                                  title: 'Info Kemacetan',
                                  subtitle: 'Pantau lalu lintas',
                                  color: const Color(0xFFE84393),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const StatusScreen(initialTab: 1),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (laporanState.reports.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Laporan Terbaru',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () {
                                      if (onSelectTab != null) {
                                        onSelectTab!(1);
                                      } else {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const LaporanListScreen(),
                                          ),
                                        );
                                      }
                                    },
                                    child: const Text(
                                      'Lihat Semua',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              for (var i = 0;
                                  i < laporanState.reports.take(3).length;
                                  i++)
                                _buildRecentLaporanCard(
                                  context,
                                  laporanState.reports[i],
                                  isDark,
                                  i,
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMenuCard(
    BuildContext context, {
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 28, color: color),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentLaporanCard(
    BuildContext context,
    Laporan laporan,
    bool isDark,
    int index,
  ) {
    final color = AppColors.cardColors[
        (laporan.id ?? index) % AppColors.cardColors.length];
    final initial =
        laporan.judul.isEmpty ? '?' : laporan.judul[0].toUpperCase();
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(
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
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: color,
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
                      Text(
                        laporan.judul,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        laporan.lokasi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textGrey,
                        ),
                      ),
                      const SizedBox(height: 8),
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
                                  ? dateFmt.format(laporan.createdAt!)
                                  : 'Baru saja',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ),
                          if (laporan.status != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                gradient: AppColors.mainGradient,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                laporan.status!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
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
}
