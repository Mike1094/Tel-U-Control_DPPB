import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../config/app_theme.dart';
import '../../services/settings_service.dart';
import '../../services/theme_provider.dart';
import '../../widgets/api_settings_dialog.dart';
import '../../widgets/curved_gradient_header.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _autoLogin = true;
  String _currentUrl = ApiConfig.baseUrl;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final autoLogin = await SettingsService.getAutoLogin();
    final url = await ApiConfig.getBaseUrl();
    if (mounted) {
      setState(() {
        _autoLogin = autoLogin;
        _currentUrl = url;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleAutoLogin(bool value) async {
    await SettingsService.setAutoLogin(value);
    if (mounted) {
      setState(() => _autoLogin = value);
    }
  }

  Future<void> _openApiSettings() async {
    final result = await ApiSettingsDialog.show(context);
    if (result == true && mounted) {
      await _loadSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeProvider? themeProvider;
    try {
      themeProvider = Provider.of<ThemeProvider>(context);
    } on ProviderNotFoundException {
      themeProvider = null;
    }

    final topPadding = MediaQuery.of(context).padding.top;
    final isDark =
        themeProvider?.isDarkMode ?? (Theme.of(context).brightness == Brightness.dark);

    return Scaffold(
      body: Column(
        children: [
          CurvedGradientHeader(
            padding: EdgeInsets.fromLTRB(16, topPadding + 12, 20, 26),
            child: Row(
              children: [
                if (Navigator.canPop(context)) ...[
                  HeaderCircleButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengaturan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Tampilan, sesi login & server API',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const _SectionTitle('Tampilan'),
                      const SizedBox(height: 10),
                      _SettingCard(
                        isDark: isDark,
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          secondary: const _SettingIconBox(
                            icon: Icons.dark_mode_rounded,
                            color: AppColors.primary,
                          ),
                          title: const Text(
                            'Mode Gelap',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Tema gelap nyaman di mata saat malam hari',
                            style: TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 12.5,
                            ),
                          ),
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.primary,
                          value: isDark,
                          onChanged: themeProvider == null
                              ? null
                              : (val) => themeProvider!.setDarkMode(val),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('Keamanan & Sesi'),
                      const SizedBox(height: 10),
                      _SettingCard(
                        isDark: isDark,
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          secondary: const _SettingIconBox(
                            icon: Icons.login_rounded,
                            color: AppColors.success,
                          ),
                          title: const Text(
                            'Login Otomatis',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Masuk otomatis menggunakan sesi tersimpan',
                            style: TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 12.5,
                            ),
                          ),
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.primary,
                          value: _autoLogin,
                          onChanged: _toggleAutoLogin,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('Server & Jaringan'),
                      const SizedBox(height: 10),
                      _SettingCard(
                        isDark: isDark,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          leading: const _SettingIconBox(
                            icon: Icons.dns_rounded,
                            color: AppColors.info,
                          ),
                          title: const Text(
                            'Pengaturan Server API',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            _currentUrl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 12,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textGrey,
                          ),
                          onTap: _openApiSettings,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Gunakan Pengaturan Server API untuk beralih antara server lokal LAN dan server produksi Tel-U Control.',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: AppColors.textGrey,
      ),
    );
  }
}

class _SettingCard extends StatelessWidget {
  final bool isDark;
  final Widget child;

  const _SettingCard({required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: child),
    );
  }
}

class _SettingIconBox extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _SettingIconBox({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
