import 'package:flutter/material.dart';

import '../theme/brand.dart';

enum Tone { success, warning, danger, neutral, info }

extension ToneColors on Tone {
  Color get background => switch (this) {
        Tone.success => Brand.greenSoft,
        Tone.warning => Brand.amberSoft,
        Tone.danger => Brand.redSoft,
        Tone.neutral => Brand.muted,
        Tone.info => Brand.blueSoft,
      };
  Color get foreground => switch (this) {
        Tone.success => Brand.green,
        Tone.warning => Brand.amberInk,
        Tone.danger => Brand.red,
        Tone.neutral => Brand.mutedInk,
        Tone.info => Brand.blueDark,
      };
}

/// The dashboard's StatusPill.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = Tone.neutral});
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(6)),
        child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.foreground, fontSize: 12)),
      );
}

/// A white card with the dashboard's border and radius.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(Brand.radius), border: Border.all(color: Brand.border)),
        child: child,
      );
}

/// A label and value row, like the dashboard's <dl>.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          DefaultTextStyle.merge(style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600), child: value),
        ]),
      );
}

/// The CADRE mark: a white tile with a blue "C", as on the dashboard and printed material.
class CadreMark extends StatelessWidget {
  const CadreMark({super.key, this.size = 36, this.inverted = false});
  final double size;
  final bool inverted;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: inverted ? Colors.white : Brand.blue, borderRadius: BorderRadius.circular(size * 0.26)),
        child: Text('C', style: TextStyle(color: inverted ? Brand.blue : Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.55, height: 1)),
      );
}
