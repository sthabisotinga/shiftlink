import 'package:flutter/material.dart';

import 'screens/shell.dart';
import 'screens/sign_in_screen.dart';
import 'screens/splash_screen.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';

class ShiftLinkOfficerApp extends StatelessWidget {
  const ShiftLinkOfficerApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: MaterialApp(
        title: 'ShiftLink Officer',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final Widget child = switch (app.auth) {
      AuthState.loading => const SplashScreen(),
      AuthState.signedOut => const SignInScreen(),
      AuthState.signedIn when !app.hasData => SplashScreen(error: app.loadError, onRetry: app.refresh),
      AuthState.signedIn => const AppShell(),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child));
  }
}
