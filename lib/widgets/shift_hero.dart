import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../screens/attendance/clock_sheet.dart';
import '../screens/shifts/shift_detail_screen.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';
import 'common.dart';

/// The navy "what am I doing right now" card: the focus shift, its status,
/// live time on duty and the clock-in / clock-out action.
class ShiftHeroCard extends StatelessWidget {
  const ShiftHeroCard({super.key, this.showDetailsLink = true, this.embedded = false});

  final bool showDetailsLink;

  /// Drop the card's own background so it can sit inside a navy header.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Ticker(
      every: const Duration(seconds: 1),
      builder: (context) {
        final shift = app.focusShift;
        final site = app.siteOf(shift.siteId);
        final phase = app.phaseOf(shift);
        final record = app.recordFor(shift.id);
        final now = app.now;
        final t = Theme.of(context).textTheme;
        final onNavy = t.bodySmall?.copyWith(color: Brand.onNavyMuted);

        final (String headline, String caption) = switch (phase) {
          ShiftPhase.onDuty => (Fmt.duration(record!.workedAt(now)), 'on duty since ${Fmt.time(record.clockIn.at)}'),
          ShiftPhase.upcoming => (Fmt.relativeDay(shift.start, now), 'starts ${Fmt.fromNow(shift.start, now)}'),
          ShiftPhase.clockInOpen => (Fmt.time(shift.start), 'starts ${Fmt.fromNow(shift.start, now)}'),
          ShiftPhase.late => ('${Fmt.duration(now.difference(shift.start))} late', 'shift started at ${Fmt.time(shift.start)}'),
          ShiftPhase.completed => ('Done', 'shift complete'),
          ShiftPhase.missed => ('Missed', 'no attendance recorded'),
        };

        final card = Container(
          decoration: embedded
              ? BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.1)))
              : BoxDecoration(gradient: Brand.brandGradient, borderRadius: BorderRadius.circular(20), boxShadow: Brand.elevatedShadow),
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: _PhaseChip(phase: phase)),
              if (showDetailsLink) ...[
                const Spacer(),
                const Icon(Icons.chevron_right_rounded, color: Brand.onNavyMuted),
              ],
            ]),
            const SizedBox(height: 14),
            Text(headline, style: AppTheme.display(34, color: Colors.white, height: 1.05)),
            const SizedBox(height: 4),
            Text(caption, style: onNavy?.copyWith(fontSize: 13.5)),
            const SizedBox(height: 16),
            _HeroLine(icon: Icons.location_on_outlined, text: site.name),
            const SizedBox(height: 6),
            _HeroLine(icon: Icons.schedule_rounded, text: '${Fmt.relativeDay(shift.start, now)} · ${Fmt.range(shift.start, shift.end)}'),
            if (phase == ShiftPhase.onDuty) ...[
              const SizedBox(height: 16),
              _ShiftProgress(worked: record!.workedAt(now), scheduled: shift.scheduled, end: shift.end),
            ],
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: _ClockButton(shift: shift, phase: phase)),
          ]),
        );
        if (!showDetailsLink) return card;
        return Semantics(
          button: true,
          label: 'Shift details',
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShiftDetailScreen(shiftId: shift.id))),
            child: card,
          ),
        );
      },
    );
  }
}

class _ClockButton extends StatelessWidget {
  const _ClockButton({required this.shift, required this.phase});
  final Shift shift;
  final ShiftPhase phase;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final onDuty = phase == ShiftPhase.onDuty;
    final canClockIn = app.canClockIn(shift);
    final enabled = onDuty || canClockIn;
    final label = onDuty
        ? 'Clock out'
        : canClockIn
            ? 'Clock in'
            : phase == ShiftPhase.upcoming
                ? 'Clock in from ${Fmt.relativeDay(shift.clockInOpensAt, app.now) == 'Today' ? Fmt.time(shift.clockInOpensAt) : Fmt.relativeDay(shift.clockInOpensAt, app.now).toLowerCase()}'
                : 'Clock-in closed';
    return FilledButton.icon(
      onPressed: enabled ? () => showClockSheet(context, shift) : null,
      style: FilledButton.styleFrom(
        backgroundColor: onDuty ? Colors.white : Brand.emeraldBright,
        foregroundColor: onDuty ? Brand.navy : Colors.white,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.1),
        disabledForegroundColor: Brand.onNavyMuted,
      ),
      icon: Icon(onDuty ? Icons.logout_rounded : (enabled ? Icons.fingerprint_rounded : Icons.lock_clock_outlined)),
      label: Text(label),
    );
  }
}

class _PhaseChip extends StatelessWidget {
  const _PhaseChip({required this.phase});
  final ShiftPhase phase;

  @override
  Widget build(BuildContext context) {
    final color = switch (phase) {
      ShiftPhase.onDuty => Brand.emeraldBright,
      ShiftPhase.late || ShiftPhase.missed => const Color(0xFFFF7A7F),
      ShiftPhase.clockInOpen => Brand.amber,
      _ => Brand.onNavyMuted,
    };
    final label = switch (phase) {
      ShiftPhase.onDuty => 'ON DUTY',
      ShiftPhase.clockInOpen => 'CLOCK-IN OPEN',
      ShiftPhase.late => 'NOT CLOCKED IN',
      ShiftPhase.upcoming => 'NEXT SHIFT',
      ShiftPhase.completed => 'COMPLETED',
      ShiftPhase.missed => 'MISSED',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _PulseDot(color: color, pulse: phase == ShiftPhase.onDuty || phase == ShiftPhase.late),
        const SizedBox(width: 7),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, letterSpacing: 0.8)),
        ),
      ]),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color, required this.pulse});
  final Color color;
  final bool pulse;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_PulseDot old) {
    super.didUpdateWidget(old);
    if (widget.pulse && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.pulse && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 1.0, end: widget.pulse ? 0.35 : 1.0).animate(_c),
        child: Container(width: 7, height: 7, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
      );
}

class _HeroLine extends StatelessWidget {
  const _HeroLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 18, color: Brand.emeraldBright),
        const SizedBox(width: 8),
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Colors.white))),
      ]);
}

/// How far through the shift the officer is, with the time left.
class _ShiftProgress extends StatelessWidget {
  const _ShiftProgress({required this.worked, required this.scheduled, required this.end});
  final Duration worked;
  final Duration scheduled;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final value = scheduled.inSeconds == 0 ? 0.0 : (worked.inSeconds / scheduled.inSeconds).clamp(0.0, 1.0);
    final left = scheduled - worked;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 6,
          backgroundColor: Colors.white.withValues(alpha: 0.12),
          valueColor: const AlwaysStoppedAnimation(Brand.emeraldBright),
        ),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Text('${(value * 100).round()}% of shift', style: t.bodySmall?.copyWith(color: Brand.onNavyMuted)),
        const Spacer(),
        Text(left.isNegative ? 'Past end time' : '${Fmt.duration(left)} left', style: t.bodySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
      ]),
    ]);
  }
}
