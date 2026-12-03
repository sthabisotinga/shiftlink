import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/officer_repository.dart';
import '../../state/app_controller.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';

/// "I was on duty but missed my clock": the officer's requests and their answers, and a
/// form for a new one. A supervisor decides in CADRE Timesheets.
class MissedClockScreen extends StatefulWidget {
  const MissedClockScreen({super.key});

  @override
  State<MissedClockScreen> createState() => _MissedClockScreenState();
}

class _MissedClockScreenState extends State<MissedClockScreen> {
  late Future<List<ClockDispute>> _load = AppScope.read(context).repository.clockDisputes();

  void _reload() => setState(() => _load = AppScope.read(context).repository.clockDisputes());

  Future<void> _new() async {
    final sent = await Navigator.push<bool>(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const _MissedClockForm()));
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent to your supervisor. You\'ll see their answer here.')));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Missed clocks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        backgroundColor: Brand.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Report a missed clock'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          try {
            await _load;
          } catch (_) {}
        },
        child: FutureBuilder<List<ClockDispute>>(
          future: _load,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final list = snap.hasError ? const <ClockDispute>[] : (snap.data ?? const []);
            return CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              PagePad(
                child: Text(
                  'Were you on duty but forgot to clock, or your phone died? Tell your supervisor what happened. '
                  'They check it and add your hours if they agree.',
                  style: t.bodyMedium?.copyWith(color: Brand.mutedInk),
                ),
              ),
              if (list.isEmpty)
                const PagePad(
                  child: Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: EmptyState(icon: Icons.history_toggle_off_rounded, title: 'No requests yet', message: 'Your missed-clock requests and their answers show here.'),
                  ),
                )
              else ...[
                const PagePad(child: SectionHeader('Your requests')),
                PagePad(
                  child: SLCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (final (i, d) in list.indexed) ...[
                        if (i > 0) const Divider(indent: 16, endIndent: 16),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(
                                child: Text(
                                  '${d.missed == MissedClock.both ? 'Clock in and out' : d.missed.label} · ${app.data.sites[d.siteId]?.name ?? 'Site'}',
                                  style: t.titleSmall,
                                ),
                              ),
                              StatusPill(
                                d.status == 'approved' ? 'Approved' : d.status == 'rejected' ? 'Rejected' : 'Waiting',
                                tone: d.status == 'approved' ? Tone.success : d.status == 'rejected' ? Tone.danger : Tone.warning,
                              ),
                            ]),
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (d.claimedIn != null) 'Started ${Fmt.day(d.claimedIn!)} ${Fmt.time(d.claimedIn!)}',
                                if (d.claimedOut != null) 'Finished ${Fmt.time(d.claimedOut!)}',
                              ].join(' · '),
                              style: t.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            Text('${d.reasonType}: ${d.reason}', style: t.bodyMedium),
                            if (d.note.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('Supervisor: ${d.note}', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                            ],
                          ]),
                        ),
                      ],
                    ]),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ]);
          },
        ),
      ),
    );
  }
}

class _MissedClockForm extends StatefulWidget {
  const _MissedClockForm();

  @override
  State<_MissedClockForm> createState() => _MissedClockFormState();
}

class _MissedClockFormState extends State<_MissedClockForm> {
  final _reason = TextEditingController();
  Shift? _shift;
  MissedClock _missed = MissedClock.both;
  DateTime? _in;
  DateTime? _out;
  String? _reasonType;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Shifts in the last week that have started, with no finished clock.
  List<Shift> _choices(AppController app) {
    final now = app.now;
    return app.shifts
        .where((s) => s.start.isBefore(now) && s.start.isAfter(now.subtract(const Duration(days: 7))))
        .where((s) {
          final r = app.recordFor(s.id);
          return r == null || r.open;
        })
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
  }

  void _pick(AppController app, Shift s) {
    final record = app.recordFor(s.id);
    setState(() {
      _shift = s;
      _missed = record != null && record.open ? MissedClock.clockOut : MissedClock.both;
      _in = record?.clockIn.at ?? s.start;
      _out = s.end.isAfter(app.now) ? app.now : s.end;
      _error = null;
    });
  }

  Future<void> _pickTime(bool start) async {
    final base = start ? _in : _out;
    if (base == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null) return;
    setState(() {
      var d = DateTime(base.year, base.month, base.day, picked.hour, picked.minute);
      if (start) {
        _in = d;
      } else {
        // A night shift finishes the next morning.
        if (_in != null && !d.isAfter(_in!)) d = d.add(const Duration(days: 1));
        _out = d;
      }
    });
  }

  Future<void> _send() async {
    final app = AppScope.read(context);
    final shift = _shift;
    String? problem;
    if (shift == null) {
      problem = 'Choose the shift.';
    } else if (_reasonType == null) {
      problem = 'Choose why you missed it.';
    } else if (_reason.text.trim().length < 15) {
      problem = 'Explain what happened in a sentence or two.';
    } else if (_missed != MissedClock.clockIn && _out != null && _in != null && !_out!.isAfter(_in!)) {
      problem = 'The finish time must be after the start time.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await app.repository.reportMissedClock(MissedClockDraft(
        missed: _missed,
        siteId: shift!.siteId,
        shiftRef: shift.id,
        claimedIn: _missed == MissedClock.clockOut ? null : _in,
        claimedOut: _missed == MissedClock.clockIn ? null : _out,
        reasonType: _reasonType!,
        reason: _reason.text.trim(),
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final text = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _saving = false;
        _error = text.isEmpty ? 'Couldn\'t send it. Check your connection and try again.' : text;
      });
    }
  }

  Widget _choice(String label, bool selected, VoidCallback onTap, {String? detail}) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? Brand.secondary : Colors.white,
        borderRadius: BorderRadius.circular(Brand.radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(Brand.radius),
          onTap: _saving ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Brand.radius),
              border: Border.all(color: selected ? Brand.navy : Brand.hairline, width: selected ? 2 : 1),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: t.titleSmall),
                  if (detail != null) Text(detail, style: t.bodySmall),
                ]),
              ),
              if (selected) const Icon(Icons.check_circle_rounded, color: Brand.navy),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final shifts = _choices(app);
    final open = _shift != null && (app.recordFor(_shift!.id)?.open ?? false);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: _saving ? null : () => Navigator.pop(context)),
        title: const Text('Report a missed clock'),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
        child: FilledButton(
          onPressed: _saving ? null : _send,
          child: _saving
              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Text('Send to supervisor'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 12, Brand.pagePadding, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text('Which shift?', style: t.titleMedium),
          const SizedBox(height: 8),
          if (shifts.isEmpty)
            Text('You have no shifts from the last 7 days that are missing a clock.', style: t.bodyMedium?.copyWith(color: Brand.mutedInk))
          else
            for (final s in shifts.take(8))
              _choice(
                '${Fmt.relativeDay(s.start, app.now)} · ${Fmt.range(s.start, s.end)}',
                _shift?.id == s.id,
                () => _pick(app, s),
                detail: app.siteOf(s.siteId).name,
              ),
          if (_shift != null) ...[
            const SizedBox(height: 16),
            Text('What did you miss?', style: t.titleMedium),
            const SizedBox(height: 8),
            for (final m in open ? const [MissedClock.clockOut] : const [MissedClock.both, MissedClock.clockIn])
              _choice(
                m == MissedClock.both ? 'Clock in and clock out' : m == MissedClock.clockIn ? 'Only clock in (I\'m still on duty)' : 'Clock out',
                _missed == m,
                () => setState(() => _missed = m),
              ),
            const SizedBox(height: 16),
            Text('Your times', style: t.titleMedium),
            const SizedBox(height: 8),
            Row(children: [
              if (_missed != MissedClock.clockOut)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : () => _pickTime(true),
                    icon: const Icon(Icons.login_rounded),
                    label: Text('Started ${_in == null ? '' : Fmt.time(_in!)}'),
                  ),
                ),
              if (_missed == MissedClock.both) const SizedBox(width: 10),
              if (_missed != MissedClock.clockIn)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : () => _pickTime(false),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text('Finished ${_out == null ? '' : Fmt.time(_out!)}'),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text('Why did you miss it?', style: t.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in missedClockReasons)
                ChoiceChip(
                  label: Text(r),
                  selected: _reasonType == r,
                  showCheckmark: false,
                  onSelected: _saving ? null : (_) => setState(() => _reasonType = r),
                ),
            ]),
            const SizedBox(height: 16),
            Text('What happened?', style: t.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _reason,
              enabled: !_saving,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'For example: my phone died at 05:50. I was at the gate from 06:00, ask the day supervisor.'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.error_outline_rounded, size: 18, color: Brand.red),
              const SizedBox(width: 6),
              Expanded(child: Text(_error!, style: t.bodyMedium?.copyWith(color: Brand.red))),
            ]),
          ],
        ],
      ),
    );
  }
}
