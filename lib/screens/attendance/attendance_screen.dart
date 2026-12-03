import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../services/launcher.dart';
import '../../services/location_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/shift_hero.dart';
import '../../widgets/tiles.dart';
import 'missed_clock_screen.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  int _visible = 8;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final shift = app.focusShift;
    final site = app.siteOf(shift.siteId);
    final history = app.attendance;

    return TabPage(
      title: 'Attendance',
      subtitle: '${Fmt.hours(app.hoursThisWeek)} h worked this week',
      onRefresh: app.refresh,
      slivers: [
        const PagePad(child: ShiftHeroCard()),
        PagePad(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SLCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.history_toggle_off_rounded, color: Brand.navy),
                title: const Text('Missed a clock?'),
                subtitle: const Text('Ask your supervisor to add your hours'),
                trailing: const Icon(Icons.chevron_right_rounded, color: Brand.border),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MissedClockScreen())),
              ),
            ),
          ),
        ),
        const PagePad(child: SectionHeader('Your site')),
        PagePad(child: SiteCard(site: site, shift: shift)),
        const PagePad(child: SectionHeader('History')),
        PagePad(
          child: history.isEmpty
              ? const EmptyState(icon: Icons.fingerprint_rounded, title: 'No attendance yet', message: 'Your clock-ins will appear here.')
              : SLCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final (i, r) in history.take(_visible).indexed) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      AttendanceTile(record: r),
                    ],
                    if (history.length > _visible) ...[
                      const Divider(),
                      TextButton(
                        onPressed: () => setState(() => _visible += 10),
                        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        child: Text('Show earlier (${history.length - _visible} more)'),
                      ),
                    ],
                  ]),
                ),
        ),
      ],
    );
  }
}

/// The assigned site with its geofence, address and quick actions.
class SiteCard extends StatefulWidget {
  const SiteCard({super.key, required this.site, required this.shift});
  final Site site;
  final Shift shift;

  @override
  State<SiteCard> createState() => _SiteCardState();
}

class _SiteCardState extends State<SiteCard> {
  GeofenceCheck? _check;
  bool _checking = false;
  String? _error;

  Future<void> _checkLocation() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final c = await AppScope.read(context).verifyLocation(widget.site);
      if (mounted) setState(() => _check = c);
    } on LocationFailure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  void didUpdateWidget(SiteCard old) {
    super.didUpdateWidget(old);
    if (old.site.id != widget.site.id) _check = null;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final site = widget.site;
    final c = _check;
    return SLCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(site.name, style: AppTheme.display(16)),
        const SizedBox(height: 3),
        Text(site.address, style: t.bodySmall),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _checking
              ? Padding(
                  key: const ValueKey('checking'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Text('Checking your location…', style: t.bodySmall),
                  ]),
                )
              : c != null
                  ? Padding(
                      key: ValueKey(c),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(children: [
                        Icon(c.within ? Icons.check_circle_rounded : Icons.error_outline_rounded, size: 18, color: c.within ? Brand.emerald : Brand.amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.within
                                ? 'You\'re inside the site boundary (${Fmt.distance(c.distanceM)} from centre)${c.fix.simulated ? ' · sample location' : ''}'
                                : 'You\'re ${Fmt.distance(c.distanceM)} from the site — outside the boundary${c.fix.simulated ? ' · sample location' : ''}',
                            style: t.bodySmall?.copyWith(color: Brand.ink, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ]),
                    )
                  : _error != null
                      ? Padding(
                          key: const ValueKey('error'),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error!, style: t.bodySmall?.copyWith(color: Brand.red)),
                        )
                      : const SizedBox.shrink(),
        ),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _checking ? null : _checkLocation,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: const Text('Am I on site?'),
            ),
          ),
          const SizedBox(width: 8),
          RoundAction(icon: Icons.directions_rounded, tooltip: 'Directions', onPressed: () => Launcher.directions(context, site), tone: Tone.info),
          const SizedBox(width: 6),
          RoundAction(icon: Icons.call_rounded, tooltip: 'Call ${widget.shift.supervisorName}', onPressed: () => Launcher.call(context, widget.shift.supervisorPhone)),
        ]),
      ]),
    );
  }
}
