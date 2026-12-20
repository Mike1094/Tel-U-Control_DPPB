import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'config/api_config.dart';
import 'config/app_theme.dart';
import 'cubits/auth_cubit.dart';
import 'cubits/auth_state.dart';
import 'cubits/connectivity_cubit.dart';
import 'cubits/laporan_cubit.dart';
import 'cubits/laporan_state.dart';
import 'cubits/lost_found_cubit.dart';
import 'cubits/lost_found_state.dart';
import 'cubits/navigation_cubit.dart';
import 'cubits/settings_cubit.dart';
import 'cubits/settings_state.dart';
import 'cubits/status_cubit.dart';
import 'cubits/status_state.dart';
import 'cubits/theme_cubit.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/home_screen.dart';
import 'services/local_db.dart';
import 'utils/helpers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final db = LocalDb.instance;
  await ApiConfig.init();
  final savedTheme = await ThemeCubit.loadSavedTheme(db);

  runApp(MyApp(db: db, initialTheme: savedTheme));
}

class MyApp extends StatelessWidget {
  final LocalDb? db;
  final ThemeMode initialTheme;
  final bool enableConnectivityMonitoring;

  const MyApp({
    super.key,
    this.db,
    this.initialTheme = ThemeMode.light,
    this.enableConnectivityMonitoring = true,
  });

  @override
  Widget build(BuildContext context) {
    final localDb = db ?? LocalDb.instance;

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => ThemeCubit(localDb, initialTheme)),
        BlocProvider(
          create: (_) {
            final cubit = ConnectivityCubit();
            if (enableConnectivityMonitoring) {
              cubit.startMonitoring();
            }
            return cubit;
          },
        ),
        BlocProvider(create: (_) => SettingsCubit(localDb)..loadSettings()),
        BlocProvider(create: (_) => NavigationCubit()),
        BlocProvider(create: (_) => AuthCubit(localDb)),
        BlocProvider(create: (_) => LaporanCubit(localDb)),
        BlocProvider(create: (_) => LostFoundCubit(localDb)),
        BlocProvider(create: (_) => StatusCubit(localDb)),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<AuthCubit, AuthState>(
            listenWhen: (previous, current) =>
                current.message != null && current.message != previous.message,
            listener: (context, state) {
              showMessage(state.message!, isError: state.isError);
            },
          ),
          BlocListener<LaporanCubit, LaporanState>(
            listenWhen: (previous, current) =>
                current.message != null && current.message != previous.message,
            listener: (context, state) {
              showMessage(state.message!, isError: state.isError);
            },
          ),
          BlocListener<LostFoundCubit, LostFoundState>(
            listenWhen: (previous, current) =>
                current.message != null && current.message != previous.message,
            listener: (context, state) {
              showMessage(state.message!, isError: state.isError);
            },
          ),
          BlocListener<StatusCubit, StatusState>(
            listenWhen: (previous, current) =>
                current.message != null && current.message != previous.message,
            listener: (context, state) {
              showMessage(state.message!, isError: state.isError);
            },
          ),
          BlocListener<SettingsCubit, SettingsState>(
            listenWhen: (previous, current) =>
                current.message != null && current.message != previous.message,
            listener: (context, state) {
              showMessage(state.message!, isError: state.isError);
            },
          ),
          BlocListener<ConnectivityCubit, bool>(
            listenWhen: (previous, current) => previous != current,
            listener: (context, isOnline) {
              if (isOnline) {
                final isLoggedIn = context.read<AuthCubit>().state.isLoggedIn;
                if (isLoggedIn) {
                  context.read<AuthCubit>().checkLogin(silent: true);
                  context.read<LaporanCubit>().syncReports(notify: true);
                  context.read<LostFoundCubit>().syncItems();
                }
                context.read<StatusCubit>().syncStatus();
              } else {
                showMessage(
                  'Anda sedang offline, menampilkan data tersimpan',
                  isError: true,
                );
              }
            },
          ),
        ],
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, themeMode) {
            return MaterialApp(
              title: 'Tel-U Control',
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: messengerKey,
              themeMode: themeMode,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              home: const SplashScreen(),
            );
          },
        ),
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final authCubit = context.read<AuthCubit>();
    final laporanCubit = context.read<LaporanCubit>();
    final lostFoundCubit = context.read<LostFoundCubit>();
    final statusCubit = context.read<StatusCubit>();

    await Future.wait([
      Future<void>.delayed(const Duration(seconds: 2)),
      authCubit.checkLogin(),
    ]);

    if (!mounted) return;
    final loggedIn = authCubit.state.isLoggedIn;
    if (loggedIn) {
      laporanCubit.loadReports();
      lostFoundCubit.loadItems();
      statusCubit.loadStatus();
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => loggedIn ? const HomeScreen() : const LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.mainGradient),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/LogoTU.png',
                    width: 88,
                    height: 88,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Tel-U Control',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Smart Campus Telkom University',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              const SizedBox(height: 44),
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  strokeWidth: 3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
