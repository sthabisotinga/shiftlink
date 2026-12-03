import 'package:flutter/material.dart';

/// ShiftLink brand tokens.
///
/// Every value is converted from the oklch design tokens in the ShiftLink
/// dashboard (`pixel-perfect-replica/src/styles.css`) so the officer app and the
/// management dashboard read as one product.
abstract final class Brand {
  // Navy family — dashboard --primary, --sidebar, --sidebar-accent, gradient end.
  static const navy = Color(0xFF162A50);
  static const navyDeep = Color(0xFF0E1E3E);
  static const navyRaised = Color(0xFF1B2C51);
  static const navyLine = Color(0xFF223251);
  static const navyEnd = Color(0xFF0F3562);
  static const onNavyMuted = Color(0xFFC8D2DE);

  // Neutrals — --foreground, --background, --muted, --secondary, --border.
  static const ink = Color(0xFF0F1A2F);
  static const background = Color(0xFFF6F8FA);
  static const surface = Colors.white;
  static const secondary = Color(0xFFDFE9F5);
  static const muted = Color(0xFFE1E9F3);
  static const mutedInk = Color(0xFF5F6A7B);
  static const border = Color(0xFFADB8C7);
  static const hairline = Color(0xFFE3E8EF);

  // Emerald — --success, --sidebar-primary, --success-soft, --accent-foreground.
  static const emerald = Color(0xFF02985F);
  static const emeraldBright = Color(0xFF15AD6E);
  static const emeraldSoft = Color(0xFFD9F7E5);
  static const emeraldInk = Color(0xFF004B2C);

  // Amber — --warning, --warning-soft, --warning-foreground.
  static const amber = Color(0xFFE99B2A);
  static const amberSoft = Color(0xFFFFF0CC);
  static const amberInk = Color(0xFF472400);

  // Red — --destructive, --destructive-soft.
  static const red = Color(0xFFDB2B33);
  static const redSoft = Color(0xFFFFEBE8);

  // Chart 3 — used for night shifts and info accents.
  static const sky = Color(0xFF6FA5CB);

  /// Dashboard --gradient-brand (135deg).
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyDeep, navyEnd],
  );

  /// Dashboard --shadow-card.
  static const cardShadow = [
    BoxShadow(color: Color(0x0F0F1A2F), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x380F1A2F), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -14),
  ];

  /// Dashboard --shadow-elevated.
  static const elevatedShadow = [
    BoxShadow(color: Color(0x590F1A2F), blurRadius: 50, offset: Offset(0, 20), spreadRadius: -20),
  ];

  static const radius = 14.0;
  static const radiusSmall = 10.0;
  static const pagePadding = 20.0;
}
