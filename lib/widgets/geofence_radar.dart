import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// A compact, map-free view of the site geofence and the officer's GPS fix.
///
/// The site is the centre; the shaded circle is the site boundary. When
/// [distanceM] is null the radar pulses to show a fix is being acquired.
class GeofenceRadar extends StatefulWidget {
  const GeofenceRadar({super.key, required this.radiusM, this.distanceM, this.bearingDeg = 0, this.accuracyM = 0, this.size = 220});

  final double radiusM;
  final double? distanceM;
  final double bearingDeg;
  final double accuracyM;
  final double size;

  @override
  State<GeofenceRadar> createState() => _GeofenceRadarState();
}

class _GeofenceRadarState extends State<GeofenceRadar> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => CustomPaint(
          painter: _RadarPainter(
            radiusM: widget.radiusM,
            distanceM: widget.distanceM,
            bearingDeg: widget.bearingDeg,
            accuracyM: widget.accuracyM,
            pulse: _pulse.value,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({required this.radiusM, required this.distanceM, required this.bearingDeg, required this.accuracyM, required this.pulse});

  final double radiusM;
  final double? distanceM;
  final double bearingDeg;
  final double accuracyM;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final within = distanceM == null || distanceM! <= radiusM + math.min(accuracyM, 50);
    final tone = distanceM == null ? Brand.emerald : (within ? Brand.emerald : Brand.amber);

    // Backdrop and range rings.
    canvas.drawCircle(c, r, Paint()..color = Brand.background);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = Brand.hairline
      ..strokeWidth = 1;
    for (final f in [0.35, 0.68, 0.99]) {
      canvas.drawCircle(c, r * f, ring);
    }
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ring);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ring);

    // Geofence.
    final fenceR = r * 0.55;
    canvas.drawCircle(c, fenceR, Paint()..color = Brand.emerald.withValues(alpha: 0.12));
    canvas.drawCircle(
      c,
      fenceR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Brand.emerald.withValues(alpha: 0.7),
    );

    if (distanceM == null) {
      // Acquiring: expanding ping from the centre.
      for (final offset in [0.0, 0.5]) {
        final p = (pulse + offset) % 1;
        canvas.drawCircle(
          c,
          r * p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Brand.emerald.withValues(alpha: (1 - p) * 0.55),
        );
      }
      // Sweep line.
      final angle = pulse * 2 * math.pi;
      canvas.drawLine(c, c + Offset(math.sin(angle), -math.cos(angle)) * r, Paint()..color = Brand.emerald.withValues(alpha: 0.35)..strokeWidth = 2);
    }

    // Site pin.
    canvas.drawCircle(c, 11, Paint()..color = Colors.white);
    canvas.drawCircle(c, 8, Paint()..color = Brand.navy);
    canvas.drawCircle(c, 3, Paint()..color = Colors.white);

    if (distanceM != null) {
      final scale = fenceR / radiusM;
      final maxPx = r * 0.86;
      final offScale = distanceM! * scale > maxPx;
      final px = math.min(distanceM! * scale, maxPx);
      final b = bearingDeg * math.pi / 180;
      final pos = c + Offset(math.sin(b), -math.cos(b)) * px;

      if (offScale) {
        final dash = Paint()
          ..color = tone.withValues(alpha: 0.7)
          ..strokeWidth = 1.6;
        const steps = 14;
        for (var i = 0; i < steps; i += 2) {
          canvas.drawLine(Offset.lerp(c, pos, i / steps)!, Offset.lerp(c, pos, (i + 1) / steps)!, dash);
        }
      }

      final accPx = math.max(accuracyM * scale, 14.0);
      canvas.drawCircle(pos, math.min(accPx, r * 0.3), Paint()..color = tone.withValues(alpha: 0.16 + 0.08 * math.sin(pulse * 2 * math.pi)));
      canvas.drawCircle(pos, 10, Paint()..color = Colors.white);
      canvas.drawCircle(pos, 7, Paint()..color = tone);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => true;
}
