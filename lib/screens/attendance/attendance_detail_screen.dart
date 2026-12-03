import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/face_scan_widgets.dart';

class AttendanceDetailScreen extends StatelessWidget {
  const AttendanceDetailScreen({super.key, required this.recordId});
  final String recordId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final record = app.attendance.where((r) => r.id == recordId).firstOrNull;
    if (record == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This record is no longer available.')));
    final shift = app.shiftOf(record);
    final site = app.siteOf(record.siteId);
    final t = Theme.of(context).textTheme;
    final late = app.isLate(record);

    final (String reviewTitle, String reviewBody, Tone tone) = record.open
        ? ('On duty', 'Clock out at the end of your shift to complete this record.', Tone.success)
        : switch (record.review) {
            ReviewStatus.approved => ('Approved', 'Your supervisor approved these hours for payroll.', Tone.success),
            ReviewStatus.pending => ('Pending approval', 'Your supervisor still needs to approve these hours before payroll.', Tone.info),
            ReviewStatus.flagged => ('Flagged for review', 'A clock event was outside the site boundary. Your supervisor will review your reason.', Tone.warning),
          };

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance record')),
      body: Ticker(
        every: const Duration(seconds: 30),
        builder: (_) => ListView(
          padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 32),
          children: [
            Text(Fmt.dayLong(record.clockIn.at), style: AppTheme.display(22)),
            const SizedBox(height: 2),
            Text(site.name, style: t.bodyMedium?.copyWith(color: Brand.mutedInk)),
            const SizedBox(height: 16),
            SLCard(
              accent: tone.accent,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconTile(record.open ? Icons.timelapse_rounded : Icons.fact_check_outlined, tone: tone),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(reviewTitle, style: t.titleSmall),
                    const SizedBox(height: 2),
                    Text(reviewBody, style: t.bodySmall),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Figure(label: 'Worked', value: Fmt.duration(record.workedAt(app.now)))),
              const SizedBox(width: 10),
              Expanded(child: _Figure(label: 'Scheduled', value: shift == null ? '—' : Fmt.duration(shift.scheduled))),
            ]),
            if (shift != null) ...[
              const SizedBox(height: 10),
              SLCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(children: [
                  InfoRow(icon: shiftKindIcon(shift.kind), label: shiftKindLabel(shift.kind), value: Fmt.range(shift.start, shift.end)),
                  InfoRow(icon: Icons.badge_outlined, label: 'Post', value: shift.post),
                  InfoRow(icon: Icons.receipt_long_outlined, label: 'Booking', value: '${shift.bookingReference} · line ${shift.lineNumber}'),
                ]),
              ),
            ],
            const SectionHeader('Clock events'),
            _EventCard(event: record.clockIn, title: 'Clock in', late: late),
            const SizedBox(height: 10),
            if (record.clockOut != null)
              _EventCard(event: record.clockOut!, title: 'Clock out')
            else
              const EmptyState(icon: Icons.logout_rounded, title: 'Not clocked out yet', message: 'Your clock-out will appear here.'),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SLCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          Text(value, style: AppTheme.display(22)),
        ]),
      );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.title, this.late = false});
  final ClockEvent event;
  final String title;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SLCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(event.type == ClockType.clockIn ? Icons.login_rounded : Icons.logout_rounded, tone: event.withinGeofence ? Tone.success : Tone.warning, size: 36),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: t.titleSmall)),
          Text(Fmt.time(event.at), style: AppTheme.display(20)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          StatusPill(event.withinGeofence ? 'Inside site boundary' : 'Outside site boundary', tone: event.withinGeofence ? Tone.success : Tone.warning, dot: true),
          if (late) const StatusPill('Late', tone: Tone.danger),
          if (event.simulated) const StatusPill('Sample GPS', tone: Tone.neutral, icon: Icons.science_outlined),
        ]),
        const SizedBox(height: 8),
        const Divider(),
        InfoRow(icon: Icons.social_distance_outlined, label: 'Distance from site centre', value: Fmt.distance(event.distanceM)),
        InfoRow(icon: Icons.gps_fixed_rounded, label: 'GPS position (±${event.accuracyM.round()} m)', value: '${event.latitude.toStringAsFixed(5)}, ${event.longitude.toStringAsFixed(5)}'),
        if (event.exceptionReason != null) InfoRow(icon: Icons.comment_outlined, label: 'Your reason', value: event.exceptionReason!),
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            FaceScanThumb(scan: event.faceScan, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Face scan', style: t.titleSmall),
                const SizedBox(height: 4),
                Align(alignment: Alignment.centerLeft, child: FaceScanPill(scan: event.faceScan)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
