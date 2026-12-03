import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tiles.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  bool _showEarlier = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final shift = app.focusShift;
    final current = app.currentTasks;
    final done = current.where((x) => x.status == TaskStatus.done).length;
    final t = Theme.of(context).textTheme;

    Widget group(String title, List<DutyTask> list) => list.isEmpty
        ? const SliverToBoxAdapter()
        : SliverMainAxisGroup(slivers: [
            PagePad(child: SectionHeader('$title (${list.length})')),
            PagePad(
              child: SLCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, task) in list.indexed) ...[if (i > 0) const Divider(indent: 16, endIndent: 16), TaskTile(task: task)],
                ]),
              ),
            ),
          ]);

    return TabPage(
      title: 'Duty tasks',
      subtitle: '${app.siteOf(shift.siteId).name} · ${Fmt.relativeDay(shift.start, app.now)}',
      onRefresh: app.refresh,
      slivers: [
        PagePad(
          child: SLCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('$done of ${current.length} done', style: AppTheme.display(20))),
                StatusPill(app.onDuty ? 'On duty' : 'Off duty', tone: app.onDuty ? Tone.success : Tone.neutral, dot: true),
              ]),
              const SizedBox(height: 4),
              Text('${shiftKindLabel(shift.kind)} ${Fmt.range(shift.start, shift.end)} · assigned by ${shift.supervisorName}', style: t.bodySmall),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: current.isEmpty ? 0 : done / current.length, minHeight: 8),
              ),
            ]),
          ),
        ),
        group('In progress', current.where((x) => x.status == TaskStatus.inProgress).toList()),
        group('To do', current.where((x) => x.status == TaskStatus.todo).toList()),
        group('Completed', current.where((x) => x.status == TaskStatus.done).toList()),
        if (app.earlierTasks.isNotEmpty) ...[
          PagePad(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: TextButton.icon(
                onPressed: () => setState(() => _showEarlier = !_showEarlier),
                icon: Icon(_showEarlier ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                label: Text(_showEarlier ? 'Hide previous shift' : 'Show previous shift (${app.earlierTasks.length})'),
              ),
            ),
          ),
          if (_showEarlier) group('Previous shift', app.earlierTasks),
        ],
      ],
    );
  }
}
