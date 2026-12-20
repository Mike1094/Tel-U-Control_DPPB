import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../config/api_config.dart';
import '../../config/app_theme.dart';
import '../../cubits/auth_cubit.dart';
import '../../cubits/auth_state.dart';
import '../../cubits/laporan_cubit.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/navigation_cubit.dart';
import '../../cubits/theme_cubit.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/info_view.dart';
import '../auth/login_screen.dart';
import '../settings/settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.logout_rounded,
          color: AppColors.danger,
          size: 46,
        ),
        title: const Text('Keluar Akun?'),
        content: const Text(
          'Anda perlu login kembali untuk mengakses Tel-U Control.',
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
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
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

    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        final authCubit = context.read<AuthCubit>();
        final user = state.user;
        final avatarUrl = ApiConfig.getImageUrl(user?.foto);

        return Scaffold(
          body: Column(
            children: [
              CurvedGradientHeader(
                padding: EdgeInsets.fromLTRB(20, topPadding + 14, 20, 28),
                child: Column(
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
                          child: Text(
                            'Profil Saya',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (themeCubit != null) ...[
                          HeaderCircleButton(
                            icon: isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                            onTap: themeCubit.toggleTheme,
                          ),
                          const SizedBox(width: 8),
                        ],
                        HeaderCircleButton(
                          icon: Icons.settings_rounded,
                          tooltip: 'Pengaturan',
                          onTap: () {
                            Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: 86,
                      height: 86,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.2),
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: ClipOval(
                        child: avatarUrl != null
                            ? Image.network(
                                avatarUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _InitialAvatar(name: user?.name ?? 'T'),
                              )
                            : _InitialAvatar(name: user?.name ?? 'T'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user?.name ?? 'Pengguna Tel-U Control',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user?.email ?? '-',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                      ),
                    ),
                    if (user != null) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          HeaderPillBadge(
                            icon: Icons.verified_user_rounded,
                            text: (user.role ?? 'civitas').toUpperCase(),
                          ),
                          if (user.subRole != null && user.subRole!.isNotEmpty)
                            HeaderPillBadge(text: user.subRole!),
                          if (state.isOfflineSession)
                            const HeaderPillBadge(
                              icon: Icons.cloud_off_rounded,
                              text: 'MODE OFFLINE',
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: state.isLoading && user == null
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    : user == null
                        ? InfoView(
                            icon: Icons.person_off_rounded,
                            title: 'Gagal Memuat Profil',
                            subtitle: state.message ??
                                'Silakan muat ulang atau login ulang.',
                            buttonText: 'Coba Lagi',
                            onPressed: authCubit.refreshProfile,
                          )
                        : RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: authCubit.refreshProfile,
                            child: ListView(
                              padding: const EdgeInsets.all(20),
                              children: [
                                _buildSectionCard(
                                  context,
                                  isDark: isDark,
                                  title: 'Informasi Akun',
                                  children: [
                                    _ProfileInfoRow(
                                      icon: Icons.email_outlined,
                                      color: AppColors.primary,
                                      label: 'Email',
                                      value: user.email,
                                    ),
                                    const Divider(height: 22),
                                    _ProfileInfoRow(
                                      icon: Icons.badge_outlined,
                                      color: AppColors.info,
                                      label: 'NIM / NIP',
                                      value: user.nimNip ?? '-',
                                    ),
                                    const Divider(height: 22),
                                    _ProfileInfoRow(
                                      icon: Icons.phone_outlined,
                                      color: AppColors.success,
                                      label: 'Nomor Telepon',
                                      value: user.phone ?? '-',
                                    ),
                                    if (user.createdAt != null) ...[
                                      const Divider(height: 22),
                                      _ProfileInfoRow(
                                        icon: Icons.calendar_today_rounded,
                                        color: AppColors.warning,
                                        label: 'Bergabung Sejak',
                                        value: DateFormat(
                                          'dd MMMM yyyy',
                                        ).format(user.createdAt!),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 16),
                                _buildSectionCard(
                                  context,
                                  isDark: isDark,
                                  title: 'Preferensi & Sistem',
                                  children: [
                                    Material(
                                      color: Colors.transparent,
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: const Icon(
                                            Icons.tune_rounded,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        title: const Text(
                                          'Pengaturan Aplikasi',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Tema, login otomatis, & Server API',
                                          style: TextStyle(
                                            color: AppColors.textGrey,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        trailing: const Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.textGrey,
                                        ),
                                        onTap: () {
                                          Navigator.push<void>(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  const SettingsScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  height: 52,
                                  child: OutlinedButton.icon(
                                    onPressed: state.isLoading
                                        ? null
                                        : () => _logout(context),
                                    icon: const Icon(Icons.logout_rounded),
                                    label: const Text('Keluar / Logout'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.danger,
                                      side: const BorderSide(
                                        color: AppColors.danger,
                                        width: 1.5,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                ),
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

  Widget _buildSectionCard(
    BuildContext context, {
    required bool isDark,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  final String name;

  const _InitialAvatar({required this.name});

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'T';
    return Center(
      child: Text(
        letter,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 34,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _ProfileInfoRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textGrey,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
