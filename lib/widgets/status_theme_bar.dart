import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../services/theme_provider.dart';

/// Baris status koneksi server + tombol sinkronisasi & alih tema ala SyncStatusBar mobile13.
class StatusThemeBar extends StatelessWidget {
  final bool isOffline;
  final bool isSyncing;
  final String statusText;
  final VoidCallback? onSync;

  const StatusThemeBar({
    super.key,
    this.isOffline = false,
    this.isSyncing = false,
    required this.statusText,
    this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    ThemeProvider? themeProvider;
    try {
      themeProvider = Provider.of<ThemeProvider>(context);
    } on ProviderNotFoundException {
      themeProvider = null;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isOffline ? AppColors.danger : AppColors.success;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
      child: Row(
        children: [
          Icon(
            isOffline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statusText,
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
          if (themeProvider != null)
            IconButton(
              tooltip: isDark ? 'Mode terang' : 'Mode gelap',
              icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              ),
              onPressed: themeProvider.toggleDarkMode,
            ),
        ],
      ),
    );
  }
}
