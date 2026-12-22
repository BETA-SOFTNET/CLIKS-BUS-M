import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/network/cliks_auth_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/notifiers/auth_notifier.dart';
import 'features/auth/pages/login_screen.dart';
import 'features/navigation/pages/splash_screen.dart';
import 'features/navigation/shell_layout.dart';
import 'features/navigation/widgets/macos_showroom_menu_card.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  runApp(
    const ProviderScope(
      child: CliksBusinessApp(),
    ),
  );
}

class CliksBusinessApp extends ConsumerStatefulWidget {
  const CliksBusinessApp({super.key});

  @override
  ConsumerState<CliksBusinessApp> createState() => _CliksBusinessAppState();
}

class _CliksBusinessAppState extends ConsumerState<CliksBusinessApp> {
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    CliksAuthService.instance.branchIdProvider = () {
      return ref.read(selectedShowroomScopeProvider);
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (!_isInitialized) return;
      if (previous?.isLoggedIn == true && !next.isLoggedIn) {
        rootNavigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
      final msg = next.sessionExpiredMessage;
      if (msg != null &&
          msg.isNotEmpty &&
          msg != previous?.sessionExpiredMessage) {
        rootScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    });

    final authState = ref.watch(authProvider);
    final isDarkMode = ref.watch(appDarkModeProvider);
    final showMainShell =
        _isInitialized && !authState.isRestoringSession && authState.isLoggedIn;
    final overlayStyle = showMainShell
        ? const SystemUiOverlayStyle(
            statusBarColor: AppColors.headerBackground,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          );
    SystemChrome.setSystemUIOverlayStyle(overlayStyle);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: MaterialApp(
        title: 'Cliks Business',
        navigatorKey: rootNavigatorKey,
        scaffoldMessengerKey: rootScaffoldMessengerKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: Duration.zero,
        home: (!_isInitialized || authState.isRestoringSession)
            ? SplashScreen(
                onInitializationComplete: () {
                  setState(() {
                    _isInitialized = true;
                  });
                },
              )
            : (authState.isLoggedIn
                ? const ShellLayout()
                : const LoginScreen()),
      ),
    );
  }
}
