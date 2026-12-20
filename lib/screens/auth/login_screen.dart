import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../config/api_config.dart';
import '../../cubits/auth_cubit.dart';
import '../../cubits/auth_state.dart';
import '../../cubits/laporan_cubit.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/navigation_cubit.dart';
import '../../cubits/settings_cubit.dart';
import '../../cubits/settings_state.dart';
import '../../cubits/status_cubit.dart';
import '../../widgets/api_settings_dialog.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_layout.dart';
import '../../widgets/gradient_button.dart';
import '../home/home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    final authCubit = context.read<AuthCubit>();
    final navigationCubit = context.read<NavigationCubit>();
    final laporanCubit = context.read<LaporanCubit>();
    final lostFoundCubit = context.read<LostFoundCubit>();
    final statusCubit = context.read<StatusCubit>();

    final success = await authCubit.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (success && mounted) {
      navigationCubit.reset();
      laporanCubit.loadReports();
      lostFoundCubit.loadItems();
      statusCubit.loadStatus();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
    }
  }

  Future<void> _openApiSettings() async {
    await ApiSettingsDialog.show(context);
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Selamat Datang!',
      subtitle: 'Masuk untuk mengakses layanan Tel-U Control',
      footer: _buildApiSettingsSection(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _emailController,
              label: 'Email',
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Email wajib diisi';
                }
                if (!value.contains('@')) {
                  return 'Format email salah';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _passwordController,
              label: 'Password',
              icon: Icons.lock_outline,
              isPassword: true,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Password wajib diisi';
                }
                if (value.length < 6) {
                  return 'Password minimal 6 karakter';
                }
                return null;
              },
            ),
            const SizedBox(height: 28),
            BlocBuilder<AuthCubit, AuthState>(
              builder: (context, state) {
                return GradientButton(
                  text: 'Login',
                  icon: Icons.login_rounded,
                  isLoading: state.isLoading,
                  onPressed: _login,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApiSettingsSection() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_outlined,
                color: Colors.white,
                size: 16,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: BlocBuilder<SettingsCubit, SettingsState>(
                  builder: (context, settingsState) {
                    final url = settingsState.apiBaseUrl.isNotEmpty
                        ? settingsState.apiBaseUrl
                        : ApiConfig.baseUrl;
                    return Text(
                      url,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: _openApiSettings,
          icon: const Icon(
            Icons.settings_rounded,
            color: Colors.white,
            size: 18,
          ),
          label: const Text(
            'Pengaturan API',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: TextButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.18),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: const StadiumBorder(),
          ),
        ),
      ],
    );
  }
}
