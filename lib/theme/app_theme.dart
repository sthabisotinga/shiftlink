import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'brand.dart';

/// Poppins for headings and Figtree for everything else, as on the CADRE dashboard.
abstract final class AppTheme {
  static TextStyle display(double size, {FontWeight weight = FontWeight.w600, Color color = Brand.ink, double? height}) =>
      GoogleFonts.poppins(fontSize: size, fontWeight: weight, color: color, height: height, fontFeatures: const [FontFeature.tabularFigures()]);

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: Brand.blue,
      onPrimary: Colors.white,
      primaryContainer: Brand.blueSoft,
      onPrimaryContainer: Brand.blueDark,
      secondary: Brand.green,
      onSecondary: Colors.white,
      secondaryContainer: Brand.greenSoft,
      tertiary: Brand.amber,
      error: Brand.red,
      onError: Colors.white,
      surface: Brand.surface,
      onSurface: Brand.ink,
      onSurfaceVariant: Brand.mutedInk,
      outline: Brand.input,
      outlineVariant: Brand.border,
      surfaceContainerHighest: Brand.muted,
      surfaceContainerHigh: Brand.secondary,
      surfaceContainer: Brand.background,
      surfaceContainerLow: Brand.background,
      surfaceContainerLowest: Colors.white,
    );

    final body = GoogleFonts.figtreeTextTheme().apply(bodyColor: Brand.ink, displayColor: Brand.ink);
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
      labelLarge: body.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
      labelMedium: body.labelMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 12.5),
      labelSmall: body.labelSmall?.copyWith(fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.4, color: Brand.mutedInk),
    );

    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radiusSmall));
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(Brand.radiusSmall), borderSide: BorderSide(color: color, width: width));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Brand.background,
      textTheme: text,
      dividerTheme: const DividerThemeData(color: Brand.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Brand.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: display(18),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        shape: const Border(bottom: BorderSide(color: Brand.border)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radius), side: const BorderSide(color: Brand.border)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Brand.blue,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.ink,
          minimumSize: const Size(64, 48),
          shape: rounded,
          side: const BorderSide(color: Brand.input),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Brand.blue, textStyle: text.labelMedium?.copyWith(fontSize: 13.5)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: field(Brand.input),
        enabledBorder: field(Brand.input),
        focusedBorder: field(Brand.blue, 1.6),
        errorBorder: field(Brand.red),
        focusedErrorBorder: field(Brand.red, 1.6),
        labelStyle: text.bodyMedium?.copyWith(color: Brand.mutedInk),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: Brand.blue, fontWeight: FontWeight.w600),
        hintStyle: text.bodyMedium?.copyWith(color: Brand.mutedInk.withValues(alpha: 0.75)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Brand.blueSoft,
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelMedium?.copyWith(fontSize: 11.5, color: s.contains(WidgetState.selected) ? Brand.blue : Brand.mutedInk),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(size: 23, color: s.contains(WidgetState.selected) ? Brand.blue : Brand.mutedInk),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radius)),
        titleTextStyle: display(18),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Brand.night,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radiusSmall)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: Brand.blue, linearTrackColor: Brand.muted),
    );
  }
}
