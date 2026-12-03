import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../services/launcher.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../announcements/announcement_detail_screen.dart';
import '../attendance/attendance_detail_screen.dart';
import '../attendance/attendance_screen.dart';
import '../attendance/clock_sheet.dart';

class ShiftDetailScreen extends StatelessWidget {
  const ShiftDetailScreen({super.key, required this.shiftId});
  final String shiftId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final shift = app.shifts.where((s) => s.id == shiftId).firstOrNull;
    if (shift == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This shift is no longer on your roster.')));
    final site = app.siteOf(shift.siteId);
    final phase = app.phaseOf(shift);
    final record = app.recordFor(shift.id);
    final notice = app.announcementForShift(shift.id);
    final now = app.now;
    final t = Theme.of(context).textTheme;
    final canAct = app.canClockIn(shift) || phase == ShiftPhase.onDuty;

    return Scaffold(
      appBar: AppBar(title: const Text('Shift details')),
      bottomNavigationBar: canAct
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
              child: FilledButton.icon(
                onPressed: () => showClockSheet(context, shift),
                style: FilledButton.styleFrom(backgroundColor: phase == ShiftPhase.onDuty ? Brand.navy : Brand.emerald),
                icon: Icon(phase == ShiftPhase.onDuty ? Icons.logout_rounded : Icons.fingerprint_rounded),
                label: Text(phase == ShiftPhase.onDuty ? 'Clock out' : 'Clock in'),
              ),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 32),
        children: [
          Row(children: [
            StatusPill(phase.label, tone: phaseTone(phase), dot: true),
            const SizedBox(width: 8),
            StatusPill(shiftKindLabel(shift.kind), tone: Tone.info, icon: shiftKindIcon(shift.kind)),
          ]),
          const SizedBox(height: 12),
          Text('${Fmt.relativeDay(shift.start, now)}, ${Fmt.day(shift.start)}', style: AppTheme.display(24)),
          const SizedBox(height: 2),
          Text('${Fmt.range(shift.start, shift.end)} · ${Fmt.duration(shift.scheduled)}', style: t.bodyLarge?.copyWith(color: Brand.mutedInk)),
          if (shift.changeNote != null) ...[
            const SizedBox(height: 16),
            SLCard(
              accent: Brand.amber,
              onTap: notice == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnnouncementDetailScreen(id: notice.id))),
              child: Row(children: [
                const IconTile(Icons.swap_horiz_rounded, tone: Tone.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('This shift was changed', style: t.titleSmall),
                    const SizedBox(height: 2),
                    Text(shift.changeNote!, style: t.bodySmall),
                  ]),
                ),
                if (notice != null) const Icon(Icons.chevron_right_rounded, color: Brand.border),
              ]),
            ),
          ],
          const SectionHeader('Site'),
          SiteCard(site: site, shift: shift),
          const SectionHeader('Assignment'),
          SLCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              InfoRow(icon: Icons.shield_outlined, label: 'Post', value: shift.post),
              InfoRow(icon: Icons.work_outline_rounded, label: 'Role', value: shift.role),
              InfoRow(
                icon: Icons.supervisor_account_outlined,
                label: 'Supervisor',
                value: shift.supervisorName,
                trailing: RoundAction(icon: Icons.call_rounded, tooltip: 'Call ${shift.supervisorName}', onPressed: () => Launcher.call(context, shift.supervisorPhone)),
              ),
              InfoRow(icon: Icons.business_outlined, label: 'Client', value: site.client),
              InfoRow(icon: Icons.receipt_long_outlined, label: 'Contract · booking', value: '${site.contractNumber} · ${shift.bookingReference} line ${shift.lineNumber}'),
            ]),
          ),
          const SectionHeader('Post instructions'),
          SLCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, line) in shift.instructions.indexed)
                Padding(
                  padding: EdgeInsets.only(bottom: i == shift.instructions.length - 1 ? 0 : 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Brand.emeraldSoft, shape: BoxShape.circle),
                      child: Text('${i + 1}', style: t.labelSmall?.copyWith(color: Brand.emeraldInk)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(line, style: t.bodyMedium)),
                  ]),
                ),
            ]),
          ),
          const SectionHeader('Arriving on site'),
          SLCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, color: Brand.navy, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(site.accessNotes, style: t.bodyMedium)),
            ]),
          ),
          if (record != null) ...[
            const SectionHeader('Your attendance'),
            SLCard(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AttendanceDetailScreen(recordId: record.id))),
              child: Row(children: [
                const IconTile(Icons.fingerprint_rounded, tone: Tone.success),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${Fmt.time(record.clockIn.at)} → ${record.clockOut == null ? 'on duty' : Fmt.time(record.clockOut!.at)}', style: t.titleSmall),
                    Text('${Fmt.duration(record.workedAt(now))} worked', style: t.bodySmall),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Brand.border),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
