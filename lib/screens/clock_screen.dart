import 'package:flutter/material.dart';

import '../data/models.dart';
import '../state/site_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';
import '../widgets/ui.dart';

/// The screen the phone shows all day: put a finger on the scanner, see who was clocked in or
/// out, and today's clocks at this site.
class ClockScreen extends StatelessWidget {
  const ClockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = SiteScope.of(context);
    final t = Theme.of(context).textTheme;
    final ins = app.today.where((r) => r.status == ScanStatus.accepted && r.clockIn).length;
    final outs = app.today.where((r) => r.status == ScanStatus.accepted && !r.clockIn).length;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [
          const CadreMark(size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.phone?.siteName ?? 'Site', style: AppTheme.display(16), overflow: TextOverflow.ellipsis),
              Text('ShiftLink site phone', style: t.bodySmall),
            ]),
          ),
          StatusPill(app.online ? 'Online' : 'Offline', tone: app.online ? Tone.success : Tone.warning),
        ]),
      ),
      body: ListView(padding: const EdgeInsets.all(Brand.pagePadding), children: [
        _ClockPanel(app: app),
        if (app.simulated != null) ...[const SizedBox(height: 12), _SimulatorPanel(app: app)],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _Stat(label: 'Clocked in today', value: '$ins', tone: Tone.success)),
          const SizedBox(width: 12),
          Expanded(child: _Stat(label: 'Clocked out today', value: '$outs', tone: Tone.info)),
        ]),
        const SizedBox(height: 20),
        Text('Today', style: t.titleMedium),
        const SizedBox(height: 8),
        if (app.today.isEmpty)
          Panel(child: Text('No clocks yet today.', style: t.bodySmall))
        else
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (i, r) in app.today.indexed) ...[
                if (i > 0) const Divider(height: 1),
                _ResultRow(r),
              ],
            ]),
          ),
      ]),
    );
  }
}

class _ClockPanel extends StatelessWidget {
  const _ClockPanel({required this.app});
  final SiteController app;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final b = app.banner;
    final scannerReady = app.scanner == ScannerState.ready;
    final (Color bg, Color fg, IconData icon) = !scannerReady
        ? (Brand.amberSoft, Brand.amberInk, Icons.usb_off_rounded)
        : switch (b.kind) {
            BannerKind.clockedIn => (Brand.green, Colors.white, Icons.login_rounded),
            BannerKind.clockedOut => (Brand.blue, Colors.white, Icons.logout_rounded),
            BannerKind.rejected || BannerKind.unknown => (Brand.red, Colors.white, Icons.close_rounded),
            BannerKind.offline => (Brand.amberSoft, Brand.amberInk, Icons.cloud_off_rounded),
            BannerKind.reading || BannerKind.sending => (Brand.blueSoft, Brand.blueDark, Icons.fingerprint_rounded),
            BannerKind.ready => (Colors.white, Brand.ink, Icons.fingerprint_rounded),
          };
    final title = !scannerReady ? (app.scanner == ScannerState.connecting ? 'Connecting the scanner…' : 'Scanner not connected') : b.title;
    final detail = !scannerReady
        ? (app.scannerError ?? 'Plug the fingerprint scanner into the phone.')
        : b.kind == BannerKind.ready
            ? (app.syncing ? 'Updating fingerprints on the scanner…' : 'The first scan clocks you in, the next clocks you out.')
            : b.detail;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Brand.radius), border: Border.all(color: bg == Colors.white ? Brand.border : bg)),
      child: Column(children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(shape: BoxShape.circle, color: fg.withValues(alpha: 0.1), border: Border.all(color: fg.withValues(alpha: 0.25), width: 2)),
          child: b.kind == BannerKind.reading || b.kind == BannerKind.sending
              ? Padding(padding: const EdgeInsets.all(30), child: CircularProgressIndicator(color: fg, strokeWidth: 3))
              : Icon(icon, size: 64, color: b.kind == BannerKind.ready && scannerReady ? Brand.blue : fg),
        ),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: AppTheme.display(22, color: fg)),
        if (detail != null) ...[
          const SizedBox(height: 6),
          Text(detail, textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: fg.withValues(alpha: 0.85))),
        ],
        if (!scannerReady && app.scanner != ScannerState.connecting) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(onPressed: app.connectScanner, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
        ],
      ]),
    );
  }
}

/// Debug only: put a pretend finger on the simulated scanner.
class _SimulatorPanel extends StatelessWidget {
  const _SimulatorPanel({required this.app});
  final SiteController app;

  @override
  Widget build(BuildContext context) {
    final sim = app.simulated!;
    final officers = app.siteList.values.toList()..sort((a, b) => a.slot.compareTo(b.slot));
    Future<void> press(String finger) async {
      sim.touch(finger);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      sim.touch(null);
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.science_outlined, size: 18, color: Brand.mutedInk),
          const SizedBox(width: 6),
          Text('Simulated scanner: tap a finger', style: Theme.of(context).textTheme.labelMedium),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in officers)
            ActionChip(
              avatar: const Icon(Icons.fingerprint, size: 18),
              label: Text('${o.employeeName} · ${fingerName(o.finger)}'),
              onPressed: () => press('${o.employeeId}:${o.finger}'),
            ),
          ActionChip(avatar: const Icon(Icons.help_outline, size: 18), label: const Text('Unknown finger'), onPressed: () => press('stranger')),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.tone});
  final String label;
  final String value;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: tone.foreground, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ]),
          const SizedBox(height: 8),
          Text(value, style: AppTheme.display(26)),
        ]),
      );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow(this.r);
  final ScanResult r;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (String label, Tone tone) = switch (r.status) {
      ScanStatus.accepted => (r.clockIn ? 'In' : 'Out', r.clockIn ? Tone.success : Tone.info),
      ScanStatus.rejected => ('Rejected', Tone.danger),
      ScanStatus.processing => ('Processing', Tone.neutral),
      ScanStatus.sending => (r.offline ? 'Waiting for signal' : 'Sending', Tone.warning),
    };
    final notes = [
      if (r.status == ScanStatus.rejected && r.reason != null) r.reason!,
      for (final f in r.flags) flagLabels[f] ?? f,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        SizedBox(width: 48, child: Text(hhmm(r.occurredAt), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.employeeName ?? 'Officer', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            if (notes.isNotEmpty) Text(notes.join(' · '), style: t.bodySmall),
          ]),
        ),
        StatusPill(label, tone: tone),
      ]),
    );
  }
}
