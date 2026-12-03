import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_widgets.dart';
import '../../widgets/tiles.dart';

class OccurrenceDetailScreen extends StatelessWidget {
  const OccurrenceDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final e = app.occurrences.where((o) => o.id == id).firstOrNull;
    if (e == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This entry is no longer available.')));
    final t = Theme.of(context).textTheme;
    final site = app.siteOf(e.siteId);

    Widget block(String title, String body) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.toUpperCase(), style: t.labelSmall),
            const SizedBox(height: 4),
            Text(body, style: t.bodyMedium),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: Text(e.reference)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 32),
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            StatusPill(e.type.label, tone: Tone.info, icon: occurrenceIcon(e.type)),
            if (e.severity != null) StatusPill('${e.severity!.label} severity', tone: severityTone(e.severity)),
          ]),
          const SizedBox(height: 12),
          Text(e.title, style: AppTheme.display(22)),
          const SizedBox(height: 16),
          SLCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              InfoRow(icon: Icons.event_outlined, label: 'When', value: '${Fmt.dayLong(e.occurredAt)} at ${Fmt.time(e.occurredAt)}'),
              InfoRow(icon: Icons.location_on_outlined, label: 'Where', value: '${e.location} · ${site.name}'),
            ]),
          ),
          const SizedBox(height: 12),
          SLCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('WHAT HAPPENED', style: t.labelSmall),
              const SizedBox(height: 4),
              Text(e.description, style: t.bodyMedium),
              if (e.peopleInvolved.isNotEmpty) block('People or vehicles involved', e.peopleInvolved),
              if (e.actionTaken.isNotEmpty) block('Action taken', e.actionTaken),
              if (e.policeReference.isNotEmpty) block('SAPS case number', e.policeReference),
            ]),
          ),
          if (e.photoPaths.isNotEmpty) ...[
            const SectionHeader('Photo evidence'),
            Wrap(spacing: 10, runSpacing: 10, children: [for (final p in e.photoPaths) EvidenceThumb(path: p, gallery: e.photoPaths, size: 100)]),
          ],
          const SectionHeader('Status'),
          SLCard(
            child: Column(children: [
              _Step(done: true, title: 'Submitted', subtitle: '${Fmt.relativeDay(e.submittedAt, app.now)} at ${Fmt.time(e.submittedAt)} by ${e.createdOnDevice ? 'you' : app.officer.fullName}'),
              _Step(
                done: e.status == OccurrenceStatus.acknowledged,
                last: true,
                title: e.status == OccurrenceStatus.acknowledged ? 'Acknowledged' : 'Waiting for acknowledgement',
                subtitle: e.status == OccurrenceStatus.acknowledged ? 'by ${e.acknowledgedBy}' : 'Your supervisor or the control room will review this entry.',
              ),
            ]),
          ),
          if (e.createdOnDevice && app.isSample) ...[
            const SizedBox(height: 12),
            const SampleNotice('Sample mode — this entry is stored on this phone and has not been sent to a control room.'),
          ],
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.done, required this.title, required this.subtitle, this.last = false});
  final bool done;
  final bool last;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: done ? Brand.emerald : Colors.white, shape: BoxShape.circle, border: Border.all(color: done ? Brand.emerald : Brand.border, width: 2)),
            child: done ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
          ),
          if (!last) Expanded(child: Container(width: 2, color: Brand.hairline, margin: const EdgeInsets.symmetric(vertical: 2))),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleSmall?.copyWith(color: done ? Brand.ink : Brand.mutedInk)),
              Text(subtitle, style: t.bodySmall),
            ]),
          ),
        ),
      ]),
    );
  }
}
