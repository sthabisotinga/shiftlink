import 'package:flutter/material.dart';

/// ShiftLink brand tokens.
///
/// The CADRE dashboard's colours (blue #0073EA, ink #323338, greys, green, orange and red)
/// so the officer app and the dashboard read as one product. The names are kept from the
/// earlier navy theme; "navy" is now CADRE blue.
abstract final class Brand {
  // Primary family — CADRE blue (headers, primary buttons).
  static const navy = Color(0xFF0073EA);
  static const navyDeep = Color(0xFF0060C2);
  static const navyRaised = Color(0xFF1F86F0);
  static const navyLine = Color(0xFF3D95F2);
  static const navyEnd = Color(0xFF0058B8);
  static const onNavyMuted = Color(0xFFD6E9FF);

  // Neutrals — --foreground, --background, --muted, --secondary, --border.
  static const ink = Color(0xFF323338);
  static const background = Color(0xFFF6F7FB);
  static const surface = Colors.white;
  static const secondary = Color(0xFFE5F4FF);
  static const muted = Color(0xFFF1F3F8);
  static const mutedInk = Color(0xFF676879);
  static const border = Color(0xFFC3C6D4);
  static const hairline = Color(0xFFE6E9EF);

  // Emerald — --success, --sidebar-primary, --success-soft, --accent-foreground.
  static const emerald = Color(0xFF00854D);
  static const emeraldBright = Color(0xFF00C875);
  static const emeraldSoft = Color(0xFFE3F8EE);
  static const emeraldInk = Color(0xFF00583A);

  // Amber — --warning, --warning-soft, --warning-foreground.
  static const amber = Color(0xFFFDAB3D);
  static const amberSoft = Color(0xFFFFF6E8);
  static const amberInk = Color(0xFF7A4A00);

  // Red — --destructive, --destructive-soft.
  static const red = Color(0xFFE2445C);
  static const redSoft = Color(0xFFFFEBEF);

  // Chart 3 — used for night shifts and info accents.
  static const sky = Color(0xFF579BFC);

  /// Dashboard --gradient-brand (135deg).
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyDeep, navyEnd],
  );

  /// Dashboard --shadow-card.
  static const cardShadow = [
    BoxShadow(color: Color(0x0F323338), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x38323338), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -14),
  ];

  /// Dashboard --shadow-elevated.
  static const elevatedShadow = [
    BoxShadow(color: Color(0x59323338), blurRadius: 50, offset: Offset(0, 20), spreadRadius: -20),
  ];

  static const radius = 14.0;
  static const radiusSmall = 10.0;
  static const pagePadding = 20.0;
}
