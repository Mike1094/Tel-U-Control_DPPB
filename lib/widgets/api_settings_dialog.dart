import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../cubits/settings_cubit.dart';

/// Dialog widget untuk mengubah pengaturan API URL
class ApiSettingsDialog extends StatefulWidget {
  const ApiSettingsDialog({super.key});

  /// Show the API settings dialog
  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const ApiSettingsDialog(),
    );
  }

  @override
  State<ApiSettingsDialog> createState() => _ApiSettingsDialogState();
}

class _ApiSettingsDialogState extends State<ApiSettingsDialog> {
  final _urlController = TextEditingController();
  bool _isLoading = false;
  String? _selectedPreset;

  final List<Map<String, String>> _presets = [
    {
      'name': 'Production Server',
      'url': ApiConfig.defaultProductionUrl,
      'description': 'Domain telucontrol.sikc.my.id',
    },
    {
      'name': 'Local Development',
      'url': ApiConfig.defaultLocalUrl,
      'description': 'Localhost (LAN)',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadCurrentUrl();
  }

  Future<void> _loadCurrentUrl() async {
    final currentUrl = await ApiConfig.getBaseUrl();
    _urlController.text = currentUrl;

    for (final preset in _presets) {
      if (preset['url'] == currentUrl && mounted) {
        setState(() => _selectedPreset = preset['name']);
        break;
      }
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveAndContinue() async {
    final url = _urlController.text.trim();

    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('URL tidak boleh kosong'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('URL harus dimulai dengan http:// atau https://'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      SettingsCubit? settingsCubit;
      try {
        settingsCubit = context.read<SettingsCubit>();
      } catch (_) {
        settingsCubit = null;
      }

      if (settingsCubit != null) {
        final ok = await settingsCubit.setApiBaseUrl(url);
        if (!ok) return;
      } else {
        await ApiConfig.setBaseUrl(url);
      }

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.settings_ethernet_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Pengaturan API',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih server atau masukkan URL API secara manual:',
              style: TextStyle(color: AppColors.textGrey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ...List.generate(_presets.length, (index) {
              final preset = _presets[index];
              final isSelected = _selectedPreset == preset['name'];

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedPreset = preset['name'];
                      _urlController.text = preset['url']!;
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.grey.shade300),
                        width: isSelected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      color: isSelected
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : null,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textGrey,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                preset['name']!,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: isSelected ? AppColors.primary : null,
                                ),
                              ),
                              Text(
                                preset['description']!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            InkWell(
              onTap: () => setState(() => _selectedPreset = null),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _selectedPreset == null
                        ? AppColors.primary
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.grey.shade300),
                    width: _selectedPreset == null ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  color: _selectedPreset == null
                      ? AppColors.primary.withValues(alpha: 0.08)
                      : null,
                ),
                child: Row(
                  children: [
                    Icon(
                      _selectedPreset == null
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: _selectedPreset == null
                          ? AppColors.primary
                          : AppColors.textGrey,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Custom URL',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _selectedPreset == null
                                  ? AppColors.primary
                                  : null,
                            ),
                          ),
                          const Text(
                            'Masukkan URL API manual',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: 'http://192.168.x.x:8000/api/v1',
                prefixIcon: Icon(Icons.link_rounded, color: AppColors.primary),
              ),
              keyboardType: TextInputType.url,
              onChanged: (value) {
                bool matchesPreset = false;
                for (final preset in _presets) {
                  if (preset['url'] == value) {
                    setState(() => _selectedPreset = preset['name']);
                    matchesPreset = true;
                    break;
                  }
                }
                if (!matchesPreset && _selectedPreset != null) {
                  setState(() => _selectedPreset = null);
                }
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Contoh: http://192.168.0.100:8000/api/v1',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textGrey,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _saveAndContinue,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('Simpan & Lanjutkan'),
        ),
      ],
    );
  }
}
