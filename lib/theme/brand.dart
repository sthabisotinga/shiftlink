import 'package:flutter/material.dart';

/// CADRE brand tokens, the same values as the dashboard's `src/shiftlink/shiftlink.css`, so the
/// site app and the dashboard read as one product.
abstract final class Brand {
  // Primary blue: --primary, --ring, --accent, --accent-foreground.
  static const blue = Color(0xFF0073EA);
  static const blueDark = Color(0xFF0060C2);
  static const blueSoft = Color(0xFFE6F0FD);
  static const secondary = Color(0xFFF0F3FF);

  // The dashboard's dark sidebar and brand gradient.
  static const night = Color(0xFF181B34);
  static const nightRaised = Color(0xFF292D4F);
  static const nightLine = Color(0xFF2C3052);
  static const onNight = Color(0xFFC5C7D9);
  static const violet = Color(0xFF8F8FFF);
  static const indigo = Color(0xFF6161FF);

  // Neutrals: --foreground, --background, --muted, --muted-foreground, --border, --input.
  static const ink = Color(0xFF323338);
  static const background = Color(0xFFF6F7FB);
  static const surface = Colors.white;
  static const muted = Color(0xFFF5F6F8);
  static const mutedInk = Color(0xFF676879);
  static const border = Color(0xFFE3E6F0);
  static const input = Color(0xFFC3C6D4);

  // Status: --success, --warning, --destructive and their soft backgrounds.
  static const green = Color(0xFF00A35F);
  static const greenBright = Color(0xFF00C875);
  static const greenSoft = Color(0xFFE0F8EE);
  static const amber = Color(0xFFFDAB3D);
  static const amberInk = Color(0xFF9A5A00);
  static const amberSoft = Color(0xFFFFF2DF);
  static const red = Color(0xFFDF2F4A);
  static const redSoft = Color(0xFFFDE8EC);

  /// --gradient-brand (120deg).
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [night, Color(0xFF3B3BA8), indigo],
    stops: [0, 0.55, 1],
  );

  /// --shadow-elevated.
  static const elevatedShadow = [
    BoxShadow(color: Color(0x47181B34), blurRadius: 48, offset: Offset(0, 24), spreadRadius: -16),
  ];

  /// --radius is 0.625rem (10px); cards use the larger "rounded-xl".
  static const radius = 12.0;
  static const radiusSmall = 8.0;
  static const pagePadding = 20.0;
}
