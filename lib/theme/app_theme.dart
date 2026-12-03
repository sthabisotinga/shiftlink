import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'brand.dart';

/// Sora for display text and Manrope for body text, as on the dashboard.
abstract final class AppTheme {
  static TextStyle display(double size, {FontWeight weight = FontWeight.w600, Color color = Brand.ink, double? height}) =>
      GoogleFonts.sora(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: -0.2, fontFeatures: const [FontFeature.tabularFigures()]);

  static ThemeData light() {
    final scheme = const ColorScheme.light(
      primary: Brand.navy,
      onPrimary: Colors.white,
      primaryContainer: Brand.secondary,
      onPrimaryContainer: Brand.navy,
      secondary: Brand.emerald,
      onSecondary: Colors.white,
      secondaryContainer: Brand.emeraldSoft,
      onSecondaryContainer: Brand.emeraldInk,
      tertiary: Brand.amber,
      error: Brand.red,
      onError: Colors.white,
      surface: Brand.surface,
      onSurface: Brand.ink,
      onSurfaceVariant: Brand.mutedInk,
      outline: Brand.border,
      outlineVariant: Brand.hairline,
      surfaceContainerHighest: Brand.muted,
      surfaceContainerHigh: Brand.secondary,
      surfaceContainer: Brand.background,
      surfaceContainerLow: Brand.background,
      surfaceContainerLowest: Colors.white,
    );

    final body = GoogleFonts.manropeTextTheme().apply(bodyColor: Brand.ink, displayColor: Brand.ink);
    final text = body.copyWith(
      displaySmall: display(30),
      headlineLarge: display(28),
      headlineMedium: display(24),
      headlineSmall: display(20),
      titleLarge: display(18),
      titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
      titleSmall: body.titleSmall?.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
      bodyLarge: body.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
      bodyMedium: body.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
      bodySmall: body.bodySmall?.copyWith(fontSize: 12.5, color: Brand.mutedInk, height: 1.4),
      labelLarge: body.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      labelMedium: body.labelMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 12.5),
      labelSmall: body.labelSmall?.copyWith(fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.6, color: Brand.mutedInk),
    );

    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radiusSmall + 2));
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(Brand.radiusSmall + 2), borderSide: BorderSide(color: color, width: width));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Brand.background,
      textTheme: text,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: const DividerThemeData(color: Brand.hairline, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: Brand.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Brand.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: display(18),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Brand.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.navy,
          minimumSize: const Size(64, 52),
          shape: rounded,
          side: const BorderSide(color: Brand.border),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Brand.emerald, textStyle: text.labelMedium?.copyWith(fontSize: 13.5)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: field(Brand.hairline),
        enabledBorder: field(Brand.hairline),
        focusedBorder: field(Brand.emerald, 1.6),
        errorBorder: field(Brand.red),
        focusedErrorBorder: field(Brand.red, 1.6),
        labelStyle: text.bodyMedium?.copyWith(color: Brand.mutedInk),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: Brand.emerald, fontWeight: FontWeight.w600),
        hintStyle: text.bodyMedium?.copyWith(color: Brand.mutedInk.withValues(alpha: 0.75)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: Brand.navy,
        side: const BorderSide(color: Brand.hairline),
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium?.copyWith(color: Colors.white),
        checkmarkColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(text.labelMedium),
          side: const WidgetStatePropertyAll(BorderSide(color: Brand.hairline)),
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Brand.navy : Colors.white),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : Brand.ink),
          iconColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : Brand.ink),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Brand.emeraldSoft,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelMedium?.copyWith(fontSize: 11.5, color: s.contains(WidgetState.selected) ? Brand.navy : Brand.mutedInk, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(size: 23, color: s.contains(WidgetState.selected) ? Brand.emeraldInk : Brand.mutedInk),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: Brand.border,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: display(18),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Brand.navyDeep,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Brand.emerald : Brand.muted),
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: Brand.emerald, linearTrackColor: Brand.muted),
    );
  }
}
