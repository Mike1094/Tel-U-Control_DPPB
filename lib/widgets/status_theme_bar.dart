import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../config/app_theme.dart';
import '../cubits/connectivity_cubit.dart';
import '../cubits/theme_cubit.dart';
import '../utils/helpers.dart';

/// Baris status koneksi/sinkronisasi + tombol refresh & toggle Light/Dark via Cubit.
class StatusThemeBar extends StatelessWidget {
  final bool isOffline;
  final bool isSyncing;
  final DateTime? lastSync;
  final String? statusText;
  final VoidCallback? onSync;

  const StatusThemeBar({
    super.key,
    this.isOffline = false,
    this.isSyncing = false,
    this.lastSync,
    this.statusText,
    this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    ThemeCubit? themeCubit;
    try {
      themeCubit = context.watch<ThemeCubit>();
    } catch (_) {
      themeCubit = null;
    }

    ConnectivityCubit? connectivityCubit;
    try {
      connectivityCubit = context.watch<ConnectivityCubit>();
    } catch (_) {
      connectivityCubit = null;
    }

    final isDark =
        themeCubit?.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final effectiveOffline =
        (connectivityCubit != null && !connectivityCubit.state) || isOffline;
    final color = effectiveOffline ? AppColors.danger : AppColors.success;

    final String effectiveText;
    if (statusText != null) {
      effectiveText = statusText!;
    } else if (isSyncing) {
      effectiveText = 'Menyinkronkan data...';
    } else if (effectiveOffline) {
      effectiveText = 'Offline • data terakhir ${formatTanggal(lastSync)}';
    } else {
      effectiveText = 'Online • sinkron ${formatTanggal(lastSync)}';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
      child: Row(
        children: [
          Icon(
            effectiveOffline
                ? Icons.cloud_off_rounded
                : Icons.cloud_done_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              effectiveText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onSync != null)
            isSyncing
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  )
                : IconButton(
                    tooltip: 'Muat ulang data',
                    icon: const Icon(Icons.sync_rounded),
                    onPressed: onSync,
                  ),
          if (themeCubit != null)
            IconButton(
              tooltip: isDark ? 'Mode terang' : 'Mode gelap',
              icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              ),
              onPressed: themeCubit.toggleTheme,
            ),
        ],
      ),
    );
  }
}
