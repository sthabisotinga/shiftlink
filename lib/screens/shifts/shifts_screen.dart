import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/tiles.dart';
import 'shift_detail_screen.dart';

enum _View { week, month }

class ShiftsScreen extends StatefulWidget {
  const ShiftsScreen({super.key});

  @override
  State<ShiftsScreen> createState() => _ShiftsScreenState();
}

class _ShiftsScreenState extends State<ShiftsScreen> {
  _View _view = _View.week;
  DateTime? _selected;
  DateTime? _anchor;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _weekOf(DateTime d) => _dateOnly(d).subtract(Duration(days: d.weekday - DateTime.monday));

  void _move(int step) {
    setState(() {
      final a = _anchor!;
      _anchor = _view == _View.week ? DateTime(a.year, a.month, a.day + 7 * step) : DateTime(a.year, a.month + step);
      _selected = _view == _View.week ? _anchor : DateTime(_anchor!.year, _anchor!.month, 1);
    });
  }

  void _today(DateTime now) => setState(() {
        _selected = _dateOnly(now);
        _anchor = _view == _View.week ? _weekOf(now) : DateTime(now.year, now.month);
      });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = app.now;
    _selected ??= _dateOnly(now);
    _anchor ??= _weekOf(now);
    final selected = _selected!;
    final nextWeek = app.shifts.where((s) => s.start.isAfter(now) && s.start.isBefore(now.add(const Duration(days: 7)))).length;
    final changed = app.shifts.where((s) => s.changeNote != null && s.end.isAfter(now)).toList();
    final dayShifts = app.shiftsOn(selected);

    return TabPage(
      title: 'My Shifts',
      subtitle: '$nextWeek shift${nextWeek == 1 ? '' : 's'} in the next 7 days',
      onRefresh: app.refresh,
      actions: [IconButton(tooltip: 'Jump to today', onPressed: () => _today(now), icon: const Icon(Icons.today_rounded))],
      slivers: [
        for (final s in changed)
          PagePad(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SLCard(
                accent: Brand.amber,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ShiftDetailScreen(shiftId: s.id))),
                child: Row(children: [
                  const IconTile(Icons.swap_horiz_rounded, tone: Tone.warning),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Shift change · ${Fmt.relativeDay(s.start, now)}', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(s.changeNote!, style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Brand.border),
                ]),
              ),
            ),
          ),
        PagePad(
          child: SegmentedButton<_View>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _View.week, label: Text('Week')),
              ButtonSegment(value: _View.month, label: Text('Month')),
            ],
            selected: {_view},
            onSelectionChanged: (v) => setState(() {
              _view = v.first;
              _anchor = _view == _View.week ? _weekOf(selected) : DateTime(selected.year, selected.month);
            }),
          ),
        ),
        PagePad(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SLCard(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
              child: Column(children: [
                Row(children: [
                  IconButton(tooltip: 'Previous', onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left_rounded)),
                  Expanded(
                    child: Column(children: [
                      Text(
                        _view == _View.week
                            ? '${Fmt.day(_anchor!)} – ${Fmt.day(_anchor!.add(const Duration(days: 6)))}'
                            : Fmt.month(_anchor!),
                        style: AppTheme.display(15),
                      ),
                    ]),
                  ),
                  IconButton(tooltip: 'Next', onPressed: () => _move(1), icon: const Icon(Icons.chevron_right_rounded)),
                ]),
                const SizedBox(height: 8),
                if (_view == _View.week)
                  _WeekStrip(start: _anchor!, selected: selected, now: now, onSelect: (d) => setState(() => _selected = d))
                else
                  _MonthGrid(month: _anchor!, selected: selected, now: now, onSelect: (d) => setState(() => _selected = d)),
              ]),
            ),
          ),
        ),
        PagePad(child: SectionHeader(Fmt.relativeDay(selected, now) == 'Today' ? 'Today · ${Fmt.day(selected)}' : Fmt.dayLong(selected))),
        PagePad(
          child: dayShifts.isEmpty
              ? SLCard(
                  child: Row(children: [
                    const IconTile(Icons.weekend_outlined, tone: Tone.neutral),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Rest day', style: Theme.of(context).textTheme.titleSmall),
                        Text('You have no shift scheduled.', style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ),
                  ]),
                )
              : SLCard(padding: EdgeInsets.zero, child: Column(children: [for (final s in dayShifts) ShiftTile(shift: s)])),
        ),
        const PagePad(child: SectionHeader('Coming up')),
        PagePad(child: _upcoming(app)),
      ],
    );
  }

  Widget _upcoming(AppController app) {
    final list = [app.focusShift, ...app.upcomingShifts(limit: 5)];
    return SLCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (final (i, s) in list.indexed) ...[if (i > 0) const Divider(indent: 16, endIndent: 16), ShiftTile(shift: s)],
      ]),
    );
  }

}

class _DayMarker extends StatelessWidget {
  const _DayMarker({required this.shifts, required this.onDark});
  final List<Shift> shifts;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    if (shifts.isEmpty) return const SizedBox(height: 14);
    final s = shifts.first;
    final color = onDark ? Colors.white : (s.kind == ShiftKind.day ? Brand.amber : Brand.sky);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(shiftKindIcon(s.kind), size: 13, color: color),
      if (s.changeNote != null) ...[
        const SizedBox(width: 2),
        Container(width: 5, height: 5, decoration: BoxDecoration(color: onDark ? Colors.white : Brand.red, shape: BoxShape.circle)),
      ],
    ]);
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.start, required this.selected, required this.now, required this.onSelect});
  final DateTime start;
  final DateTime selected;
  final DateTime now;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    return Row(children: [
      for (var i = 0; i < 7; i++)
        Expanded(
          child: Builder(builder: (context) {
            final day = DateTime(start.year, start.month, start.day + i);
            final isSel = Fmt.sameDay(day, selected);
            final isToday = Fmt.sameDay(day, now);
            final shifts = app.shiftsOn(day);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: isSel ? Brand.navy : (isToday ? Brand.emeraldSoft : Colors.transparent),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelect(day),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(children: [
                      Text(Fmt.weekday(day).substring(0, 1), style: t.labelSmall?.copyWith(color: isSel ? Brand.onNavyMuted : Brand.mutedInk)),
                      const SizedBox(height: 4),
                      Text('${day.day}', style: AppTheme.display(17, color: isSel ? Colors.white : Brand.ink)),
                      const SizedBox(height: 4),
                      _DayMarker(shifts: shifts, onDark: isSel),
                    ]),
                  ),
                ),
              ),
            );
          }),
        ),
    ]);
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.selected, required this.now, required this.onSelect});
  final DateTime month;
  final DateTime selected;
  final DateTime now;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final first = DateTime(month.year, month.month, 1);
    final lead = first.weekday - DateTime.monday;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((lead + days) / 7).ceil() * 7;
    return Column(children: [
      Row(children: [
        for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
          Expanded(child: Center(child: Text(d, style: t.labelSmall))),
      ]),
      const SizedBox(height: 6),
      for (var row = 0; row < cells ~/ 7; row++)
        Row(children: [
          for (var col = 0; col < 7; col++)
            Expanded(
              child: Builder(builder: (context) {
                final n = row * 7 + col - lead + 1;
                if (n < 1 || n > days) return const SizedBox(height: 50);
                final day = DateTime(month.year, month.month, n);
                final isSel = Fmt.sameDay(day, selected);
                final isToday = Fmt.sameDay(day, now);
                final shifts = app.shiftsOn(day);
                return Padding(
                  padding: const EdgeInsets.all(2),
                  child: Material(
                    color: isSel ? Brand.navy : (shifts.isNotEmpty ? Brand.background : Colors.transparent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: isToday && !isSel ? const BorderSide(color: Brand.emerald, width: 1.6) : BorderSide.none,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onSelect(day),
                      child: SizedBox(
                        height: 46,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('$n', style: t.labelMedium?.copyWith(color: isSel ? Colors.white : Brand.ink, fontWeight: isToday ? FontWeight.w800 : FontWeight.w600)),
                          const SizedBox(height: 2),
                          _DayMarker(shifts: shifts, onDark: isSel),
                        ]),
                      ),
                    ),
                  ),
                );
              }),
            ),
        ]),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.wb_sunny_outlined, size: 13, color: Brand.amber),
        const SizedBox(width: 4),
        Text('Day', style: t.bodySmall),
        const SizedBox(width: 14),
        const Icon(Icons.nightlight_outlined, size: 13, color: Brand.sky),
        const SizedBox(width: 4),
        Text('Night', style: t.bodySmall),
        const SizedBox(width: 14),
        Container(width: 6, height: 6, decoration: const BoxDecoration(color: Brand.red, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text('Changed', style: t.bodySmall),
      ]),
    ]);
  }
}
