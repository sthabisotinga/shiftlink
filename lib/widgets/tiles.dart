import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../screens/announcements/announcement_detail_screen.dart';
import '../screens/attendance/attendance_detail_screen.dart';
import '../screens/occurrences/occurrence_detail_screen.dart';
import '../screens/shifts/shift_detail_screen.dart';
import '../screens/tasks/task_detail_screen.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';
import 'common.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.tone = Tone.info, this.onTap});

  final String label;
  final String value;
  final IconData icon;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SLCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 16, color: tone.accent),
          const SizedBox(width: 6),
          Flexible(child: Text(label.toUpperCase(), style: t.labelSmall, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 8),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: AppTheme.display(20))),
      ]),
    );
  }
}

class QuickAction extends StatelessWidget {
  const QuickAction({super.key, required this.icon, required this.label, required this.onTap, this.tone = Tone.info, this.badge = 0});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Tone tone;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: Column(children: [
        Badge(
          isLabelVisible: badge > 0,
          label: Text('$badge'),
          backgroundColor: Brand.red,
          offset: const Offset(6, -4),
          child: IconTile(icon, tone: tone, size: 44),
        ),
        const SizedBox(height: 8),
        Text(label, textAlign: TextAlign.center, maxLines: 2, style: Theme.of(context).textTheme.labelMedium?.copyWith(height: 1.2, fontSize: 12)),
      ]),
    );
  }
}

IconData categoryIcon(AnnouncementCategory c) => switch (c) {
      AnnouncementCategory.shiftChange => Icons.swap_horiz_rounded,
      AnnouncementCategory.operations => Icons.shield_outlined,
      AnnouncementCategory.safety => Icons.health_and_safety_outlined,
      AnnouncementCategory.company => Icons.apartment_rounded,
    };

Tone categoryTone(AnnouncementCategory c) => switch (c) {
      AnnouncementCategory.shiftChange => Tone.warning,
      AnnouncementCategory.operations => Tone.info,
      AnnouncementCategory.safety => Tone.danger,
      AnnouncementCategory.company => Tone.success,
    };

class AnnouncementTile extends StatelessWidget {
  const AnnouncementTile({super.key, required this.announcement, this.emphasised = false});

  final Announcement announcement;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final a = announcement;
    final t = Theme.of(context).textTheme;
    final tone = categoryTone(a.category);
    return SLCard(
      accent: emphasised ? tone.accent : null,
      onTap: () => _push(context, AnnouncementDetailScreen(id: a.id)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(categoryIcon(a.category), tone: tone),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(a.category.label.toUpperCase(), style: t.labelSmall?.copyWith(color: tone.foreground)),
              const SizedBox(width: 6),
              Text('· ${Fmt.fromNow(a.postedAt, app.now)}', style: t.bodySmall?.copyWith(fontSize: 11.5)),
              const Spacer(),
              if (!a.read) Container(width: 8, height: 8, decoration: const BoxDecoration(color: Brand.emerald, shape: BoxShape.circle)),
            ]),
            const SizedBox(height: 4),
            Text(a.title, style: t.titleSmall?.copyWith(fontWeight: a.read ? FontWeight.w600 : FontWeight.w800)),
            const SizedBox(height: 3),
            Text(a.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

IconData taskIcon(TaskCategory c) => switch (c) {
      TaskCategory.patrol => Icons.directions_walk_rounded,
      TaskCategory.inspection => Icons.fact_check_outlined,
      TaskCategory.access => Icons.badge_outlined,
      TaskCategory.report => Icons.edit_document,
    };

class TaskTile extends StatelessWidget {
  const TaskTile({super.key, required this.task});
  final DutyTask task;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final overdue = task.overdueAt(app.now);
    final done = task.status == TaskStatus.done;
    final (String label, Tone tone) = switch (task.status) {
      TaskStatus.done => ('Done', Tone.success),
      TaskStatus.inProgress => ('In progress', Tone.info),
      TaskStatus.todo when overdue => ('Overdue', Tone.danger),
      TaskStatus.todo => ('Due ${Fmt.time(task.dueAt)}', Tone.neutral),
    };
    return InkWell(
      onTap: () => _push(context, TaskDetailScreen(taskId: task.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(children: [
          IconTile(done ? Icons.check_rounded : taskIcon(task.category), tone: done ? Tone.success : (task.highPriority ? Tone.warning : Tone.info)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(task.title,
                  style: t.titleSmall?.copyWith(decoration: done ? TextDecoration.lineThrough : null, color: done ? Brand.mutedInk : Brand.ink)),
              const SizedBox(height: 2),
              Text(
                [task.category.label, if (task.highPriority) 'High priority', if (task.requiresReport) 'Report required'].join(' · '),
                style: t.bodySmall,
              ),
            ]),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 104), child: StatusPill(label, tone: tone)),
        ]),
      ),
    );
  }
}

class ShiftTile extends StatelessWidget {
  const ShiftTile({super.key, required this.shift, this.showDate = true});
  final Shift shift;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final site = app.siteOf(shift.siteId);
    final phase = app.phaseOf(shift);
    return InkWell(
      onTap: () => _push(context, ShiftDetailScreen(shiftId: shift.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          _DateBadge(date: shift.start, kind: shift.kind),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(Fmt.range(shift.start, shift.end), style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Icon(shiftKindIcon(shift.kind), size: 14, color: shift.kind == ShiftKind.day ? Brand.amber : Brand.sky),
              ]),
              const SizedBox(height: 2),
              Text(site.name, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (shift.changeNote != null) ...[
                const SizedBox(height: 6),
                const StatusPill('Changed', tone: Tone.warning, icon: Icons.swap_horiz_rounded),
              ],
            ]),
          ),
          if (phase != ShiftPhase.upcoming) ...[
            const SizedBox(width: 8),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 118), child: StatusPill(phase.label, tone: phaseTone(phase))),
          ],
          const Icon(Icons.chevron_right_rounded, color: Brand.border),
        ]),
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date, required this.kind});
  final DateTime date;
  final ShiftKind kind;

  @override
  Widget build(BuildContext context) {
    final night = kind == ShiftKind.night;
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(color: night ? Brand.navy : Brand.secondary, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Text(Fmt.weekday(date).toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 10, color: night ? Brand.onNavyMuted : Brand.mutedInk)),
        Text('${date.day}', style: AppTheme.display(18, color: night ? Colors.white : Brand.navy, height: 1.15)),
      ]),
    );
  }
}

class AttendanceTile extends StatelessWidget {
  const AttendanceTile({super.key, required this.record});
  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final site = app.siteOf(record.siteId);
    final late = app.isLate(record);
    final (String label, Tone tone) = record.open
        ? ('On duty', Tone.success)
        : switch (record.review) {
            ReviewStatus.approved => ('Approved', Tone.success),
            ReviewStatus.pending => ('Pending approval', Tone.info),
            ReviewStatus.flagged => ('Flagged', Tone.warning),
          };
    return InkWell(
      onTap: () => _push(context, AttendanceDetailScreen(recordId: record.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(children: [
          _DateBadge(date: record.clockIn.at, kind: app.shiftOf(record)?.kind ?? ShiftKind.day),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                '${Fmt.time(record.clockIn.at)} → ${record.clockOut == null ? 'now' : Fmt.time(record.clockOut!.at)}',
                style: t.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(site.name, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                StatusPill(label, tone: tone, dot: true),
                if (late) const StatusPill('Late', tone: Tone.danger),
                if (record.hasGeofenceException) const StatusPill('Outside site', tone: Tone.warning),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Text(Fmt.duration(record.workedAt(app.now)), style: AppTheme.display(15)),
        ]),
      ),
    );
  }
}

IconData occurrenceIcon(OccurrenceType type) => switch (type) {
      OccurrenceType.incident => Icons.report_gmailerrorred_rounded,
      OccurrenceType.routine => Icons.edit_note_rounded,
      OccurrenceType.patrol => Icons.directions_walk_rounded,
      OccurrenceType.visitor => Icons.local_shipping_outlined,
      OccurrenceType.hazard => Icons.warning_amber_rounded,
      OccurrenceType.alarm => Icons.notifications_active_outlined,
      OccurrenceType.handover => Icons.handshake_outlined,
    };

Tone severityTone(Severity? s) => switch (s) {
      Severity.high => Tone.danger,
      Severity.medium => Tone.warning,
      Severity.low => Tone.info,
      null => Tone.neutral,
    };

class OccurrenceTile extends StatelessWidget {
  const OccurrenceTile({super.key, required this.entry});
  final Occurrence entry;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final tone = entry.type == OccurrenceType.incident || entry.type == OccurrenceType.hazard ? severityTone(entry.severity) : Tone.info;
    return SLCard(
      onTap: () => _push(context, OccurrenceDetailScreen(id: entry.id)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(occurrenceIcon(entry.type), tone: tone),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(entry.reference, style: t.labelSmall?.copyWith(color: Brand.navy)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${Fmt.relativeDay(entry.occurredAt, app.now)}, ${Fmt.time(entry.occurredAt)}',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            Text(entry.title, style: t.titleSmall),
            const SizedBox(height: 3),
            Text(entry.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              StatusPill(entry.type.label, tone: Tone.neutral),
              if (entry.severity != null) StatusPill('${entry.severity!.label} severity', tone: severityTone(entry.severity)),
              if (entry.photoPaths.isNotEmpty) StatusPill('${entry.photoPaths.length} photo${entry.photoPaths.length == 1 ? '' : 's'}', tone: Tone.info, icon: Icons.photo_outlined),
              StatusPill(entry.status == OccurrenceStatus.acknowledged ? 'Acknowledged' : 'Submitted',
                  tone: entry.status == OccurrenceStatus.acknowledged ? Tone.success : Tone.info, dot: true),
            ]),
          ]),
        ),
      ]),
    );
  }
}
