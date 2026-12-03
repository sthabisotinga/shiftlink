import 'package:flutter/material.dart';

import 'screens/shell.dart';
import 'screens/sign_in_screen.dart';
import 'state/site_controller.dart';
import 'theme/app_theme.dart';
import 'theme/brand.dart';

class ShiftLinkApp extends StatelessWidget {
  const ShiftLinkApp({super.key, required this.controller});

  final SiteController controller;

  @override
  Widget build(BuildContext context) {
    return SiteScope(
      controller: controller,
      child: MaterialApp(
        title: 'ShiftLink',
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
    final app = SiteScope.of(context);
    final Widget child = switch (app.auth) {
      AuthState.loading => const Scaffold(backgroundColor: Brand.night, body: Center(child: CircularProgressIndicator(color: Colors.white))),
      AuthState.signedOut => const SignInScreen(),
      AuthState.signedIn => const AppShell(),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(app.auth), child: child));
  }
}
