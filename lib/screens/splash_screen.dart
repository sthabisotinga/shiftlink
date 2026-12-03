import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/brand.dart';
import '../widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.error, this.onRetry});

  final Object? error;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: Brand.brandGradient),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const BrandMark(size: 72),
            const SizedBox(height: 18),
            Text('CADRE', style: AppTheme.display(26, color: Colors.white).copyWith(letterSpacing: 6)),
            const SizedBox(height: 4),
            Text('Officer', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Brand.onNavyMuted, letterSpacing: 2)),
            const SizedBox(height: 32),
            if (error == null)
              const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Brand.emeraldBright))
            else ...[
              Text('We couldn\'t load your shifts.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white)),
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, style: FilledButton.styleFrom(backgroundColor: Brand.emeraldBright), child: const Text('Try again')),
            ],
          ]),
        ),
      ),
    );
  }
}
