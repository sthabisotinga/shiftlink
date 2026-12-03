import 'dart:io';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/brand.dart';
import 'common.dart';

/// Short status for a clock event's face scan.
class FaceScanPill extends StatelessWidget {
  const FaceScanPill({super.key, required this.scan});
  final FaceScan? scan;

  @override
  Widget build(BuildContext context) {
    final s = scan;
    if (s == null) return const StatusPill('No face scan', tone: Tone.neutral, icon: Icons.face_outlined);
    if (s.simulated) return const StatusPill('Sample face scan', tone: Tone.warning, icon: Icons.face_outlined);
    return const StatusPill('Face scanned · awaiting match', tone: Tone.info, icon: Icons.face_retouching_natural_rounded);
  }
}

/// Round thumbnail of the face scan photo, or a placeholder.
class FaceScanThumb extends StatelessWidget {
  const FaceScanThumb({super.key, required this.scan, this.size = 56});
  final FaceScan? scan;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = scan?.photoPath;
    final file = path == null ? null : File(path);
    final hasPhoto = file != null && file.existsSync();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Brand.muted,
        border: Border.all(color: scan == null ? Brand.hairline : Brand.emerald, width: 2),
        image: hasPhoto ? DecorationImage(image: FileImage(file), fit: BoxFit.cover) : null,
      ),
      child: hasPhoto ? null : Icon(Icons.face_outlined, color: Brand.mutedInk, size: size * 0.5),
    );
  }
}
