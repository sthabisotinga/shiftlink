import 'dart:async';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';

enum Tone { success, warning, danger, neutral, info }

extension ToneColors on Tone {
  Color get background => switch (this) {
        Tone.success => Brand.emeraldSoft,
        Tone.warning => Brand.amberSoft,
        Tone.danger => Brand.redSoft,
        Tone.neutral => Brand.muted,
        Tone.info => Brand.secondary,
      };
  Color get foreground => switch (this) {
        Tone.success => Brand.emeraldInk,
        Tone.warning => Brand.amberInk,
        Tone.danger => Brand.red,
        Tone.neutral => Brand.mutedInk,
        Tone.info => Brand.navy,
      };
  Color get accent => switch (this) {
        Tone.success => Brand.emerald,
        Tone.warning => Brand.amber,
        Tone.danger => Brand.red,
        Tone.neutral => Brand.mutedInk,
        Tone.info => Brand.navy,
      };
}

Tone phaseTone(ShiftPhase p) => switch (p) {
      ShiftPhase.onDuty => Tone.success,
      ShiftPhase.clockInOpen => Tone.info,
      ShiftPhase.late || ShiftPhase.missed => Tone.danger,
      ShiftPhase.completed => Tone.neutral,
      ShiftPhase.upcoming => Tone.neutral,
    };

/// The dashboard's StatusPill, at mobile size.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = Tone.neutral, this.icon, this.dot = false});

  final String label;
  final Tone tone;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(width: 6, height: 6, decoration: BoxDecoration(color: tone.accent, shape: BoxShape.circle)),
          const SizedBox(width: 6),
        ],
        if (icon != null) ...[Icon(icon, size: 13, color: tone.foreground), const SizedBox(width: 4)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.foreground, fontSize: 11.5, height: 1.1)),
        ),
      ]),
    );
  }
}

/// White card with the dashboard's card shadow and a hairline border.
class SLCard extends StatelessWidget {
  const SLCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.accent});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  /// Optional coloured top bar, like the dashboard's Metric cards.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(Brand.radius);
    return Container(
      decoration: BoxDecoration(
        color: color ?? Brand.surface,
        borderRadius: radius,
        border: Border.all(color: Brand.hairline),
        boxShadow: Brand.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (accent != null) Container(height: 4, color: accent),
            Padding(padding: padding, child: child),
          ]),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction, this.padding = const EdgeInsets.fromLTRB(4, 24, 0, 10)});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(children: [
        Expanded(child: Text(title, style: AppTheme.display(16))),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Text(actionLabel!), const SizedBox(width: 2), const Icon(Icons.chevron_right_rounded, size: 18)]),
          ),
      ]),
    );
  }
}

/// Rounded square icon tile used in lists and quick actions.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.tone = Tone.info, this.size = 40});

  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Icon(icon, size: size * 0.5, color: tone.foreground),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Brand.radius),
        border: Border.all(color: Brand.border.withValues(alpha: 0.6)),
      ),
      child: Column(children: [
        IconTile(icon, tone: Tone.success, size: 48),
        const SizedBox(height: 14),
        Text(title, style: t.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(message, style: t.bodySmall, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ]),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset('assets/brand/shiftlink-icon.png', width: size, height: size, fit: BoxFit.cover),
      );
}

/// Label/value row for detail screens.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.label, required this.value, this.trailing, this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          Icon(icon, size: 20, color: Brand.mutedInk),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: t.bodySmall),
              const SizedBox(height: 1),
              Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ]),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}

/// Small round icon button used for call/directions actions.
class RoundAction extends StatelessWidget {
  const RoundAction({super.key, required this.icon, required this.tooltip, required this.onPressed, this.tone = Tone.success});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Tone tone;

  @override
  Widget build(BuildContext context) => IconButton.filled(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(backgroundColor: tone.background, foregroundColor: tone.foreground, fixedSize: const Size(40, 40)),
        icon: Icon(icon, size: 19),
      );
}

/// Rebuilds its child on an interval, for live clocks and countdowns.
class Ticker extends StatefulWidget {
  const Ticker({super.key, required this.builder, this.every = const Duration(seconds: 1)});

  final WidgetBuilder builder;
  final Duration every;

  @override
  State<Ticker> createState() => _TickerState();
}

class _TickerState extends State<Ticker> {
  late final Timer _timer = Timer.periodic(widget.every, (_) => setState(() {}));

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Standard scrolling page with a large title, used by every tab.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.title, this.subtitle, this.actions, required this.slivers, this.onRefresh, this.floatingActionButton});

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget scroll = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverAppBar(
          pinned: true,
          toolbarHeight: 64,
          titleSpacing: Brand.pagePadding,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTheme.display(22)),
            if (subtitle != null) Text(subtitle!, style: t.bodySmall),
          ]),
          actions: [...?actions, const SizedBox(width: 8)],
        ),
        ...slivers,
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
    if (onRefresh != null) scroll = RefreshIndicator(color: Brand.emerald, onRefresh: onRefresh!, child: scroll);
    return Scaffold(body: scroll, floatingActionButton: floatingActionButton);
  }
}

/// Horizontal page padding for sliver content.
class PagePad extends StatelessWidget {
  const PagePad({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Brand.pagePadding), sliver: SliverToBoxAdapter(child: child));
}

String shiftKindLabel(ShiftKind k) => k == ShiftKind.day ? 'Day shift' : 'Night shift';
IconData shiftKindIcon(ShiftKind k) => k == ShiftKind.day ? Icons.wb_sunny_outlined : Icons.nightlight_outlined;

/// "Sample data" banner shown wherever records are stored only on the device.
class SampleNotice extends StatelessWidget {
  const SampleNotice(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Brand.secondary.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(Brand.radiusSmall)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.science_outlined, size: 18, color: Brand.navy),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Brand.navy))),
        ]),
      );
}
