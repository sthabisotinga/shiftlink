import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_widgets.dart';
import '../../widgets/tiles.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});
  final String taskId;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Couldn\'t update the task. Try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete(DutyTask task) async {
    final report = await showModalBottomSheet<(String, List<String>)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CompletionSheet(task: task),
    );
    if (report == null || !mounted) return;
    final app = AppScope.read(context);
    await _run(() => app.completeTask(task, note: report.$1.isEmpty ? null : report.$1, photos: report.$2), 'Task marked complete');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final task = app.tasks.where((x) => x.id == widget.taskId).firstOrNull;
    if (task == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This task is no longer assigned to you.')));
    final t = Theme.of(context).textTheme;
    final now = app.now;
    final overdue = task.overdueAt(now);
    final site = app.siteOf(task.siteId);
    final isCurrent = app.currentTasks.any((x) => x.id == task.id);

    return Scaffold(
      appBar: AppBar(title: const Text('Task')),
      bottomNavigationBar: !isCurrent
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
              child: switch (task.status) {
                TaskStatus.todo => FilledButton.icon(
                    onPressed: _busy ? null : () => _run(() => app.startTask(task), 'Task started'),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start task'),
                  ),
                TaskStatus.inProgress => FilledButton.icon(
                    onPressed: _busy ? null : () => _complete(task),
                    style: FilledButton.styleFrom(backgroundColor: Brand.emerald),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(task.requiresReport ? 'Complete & report' : 'Mark complete'),
                  ),
                TaskStatus.done => OutlinedButton.icon(
                    onPressed: _busy ? null : () => _run(() => app.reopenTask(task), 'Task reopened'),
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Reopen task'),
                  ),
              },
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 32),
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            StatusPill(task.category.label, tone: Tone.info, icon: taskIcon(task.category)),
            StatusPill(task.status.label, tone: task.status == TaskStatus.done ? Tone.success : (overdue ? Tone.danger : Tone.neutral), dot: true),
            if (task.highPriority) const StatusPill('High priority', tone: Tone.warning),
          ]),
          const SizedBox(height: 12),
          Text(task.title, style: AppTheme.display(22)),
          const SizedBox(height: 6),
          Text(task.summary, style: t.bodyMedium?.copyWith(color: Brand.mutedInk)),
          const SizedBox(height: 16),
          SLCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              InfoRow(
                icon: Icons.alarm_rounded,
                label: overdue ? 'Overdue — was due' : 'Due',
                value: '${Fmt.relativeDay(task.dueAt, now)} at ${Fmt.time(task.dueAt)}',
                trailing: overdue ? const StatusPill('Overdue', tone: Tone.danger) : null,
              ),
              InfoRow(icon: Icons.location_on_outlined, label: 'Site', value: site.name),
              InfoRow(icon: Icons.person_outline_rounded, label: 'Assigned by', value: task.assignedBy),
              if (task.requiresReport) const InfoRow(icon: Icons.edit_note_rounded, label: 'On completion', value: 'A short report is required'),
            ]),
          ),
          const SectionHeader('Instructions'),
          SLCard(
            child: Column(children: [
              for (final (i, step) in task.steps.indexed)
                Padding(
                  padding: EdgeInsets.only(bottom: i == task.steps.length - 1 ? 0 : 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Brand.secondary, shape: BoxShape.circle),
                      child: Text('${i + 1}', style: t.labelSmall?.copyWith(color: Brand.navy)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(step, style: t.bodyMedium)),
                  ]),
                ),
            ]),
          ),
          if (task.startedAt != null || task.completedAt != null) ...[
            const SectionHeader('Progress'),
            SLCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (task.startedAt != null) InfoRow(icon: Icons.play_circle_outline_rounded, label: 'Started', value: '${Fmt.relativeDay(task.startedAt!, now)} at ${Fmt.time(task.startedAt!)}'),
                if (task.completedAt != null) InfoRow(icon: Icons.check_circle_outline_rounded, label: 'Completed', value: '${Fmt.relativeDay(task.completedAt!, now)} at ${Fmt.time(task.completedAt!)}'),
                if (task.completionNote != null) InfoRow(icon: Icons.notes_rounded, label: 'Your report', value: task.completionNote!),
                if (task.completionPhotos.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12, top: 4),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in task.completionPhotos) EvidenceThumb(path: p, gallery: task.completionPhotos, size: 72),
                    ]),
                  ),
              ]),
            ),
          ],
          if (!isCurrent) ...[
            const SizedBox(height: 16),
            const SampleNotice('This task belongs to a previous shift and can no longer be changed.'),
          ],
        ],
      ),
    );
  }
}

class _CompletionSheet extends StatefulWidget {
  const _CompletionSheet({required this.task});
  final DutyTask task;

  @override
  State<_CompletionSheet> createState() => _CompletionSheetState();
}

class _CompletionSheetState extends State<_CompletionSheet> {
  final _note = TextEditingController();
  final List<String> _photos = [];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final required = widget.task.requiresReport;
    final ok = !required || _note.text.trim().length >= 10;
    return Padding(
      padding: EdgeInsets.fromLTRB(Brand.pagePadding, 0, Brand.pagePadding, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(required ? 'Completion report' : 'Mark complete', style: AppTheme.display(20)),
          const SizedBox(height: 4),
          Text(widget.task.title, style: t.bodySmall),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            autofocus: required,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: required ? 'What did you find?' : 'Note (optional)',
              alignLabelWithHint: true,
              hintText: 'e.g. Fence intact. Roller door 3 was unlocked — locked it and informed the supervisor.',
              helperText: required ? 'At least 10 characters' : null,
            ),
          ),
          const SizedBox(height: 14),
          if (AppScope.read(context).isSample)
            Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in _photos) EvidenceThumb(path: p, gallery: _photos, size: 68, onRemove: () => setState(() => _photos.remove(p))),
            if (_photos.length < 4)
              OutlinedButton.icon(
                onPressed: () async {
                  final p = await pickEvidencePhoto(context);
                  if (p != null && mounted) setState(() => _photos.add(p));
                },
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: const Text('Add photo'),
              ),
          ]),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: ok ? () => Navigator.pop(context, (_note.text.trim(), List<String>.of(_photos))) : null,
            style: FilledButton.styleFrom(backgroundColor: Brand.emerald),
            child: const Text('Submit & complete'),
          ),
        ]),
      ),
    );
  }
}
