import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_widgets.dart';
import '../../widgets/tiles.dart';

/// Create a Digital Occurrence Book entry. Pops with the saved [Occurrence].
class OccurrenceFormScreen extends StatefulWidget {
  const OccurrenceFormScreen({super.key, this.initialType});
  final OccurrenceType? initialType;

  @override
  State<OccurrenceFormScreen> createState() => _OccurrenceFormScreenState();
}

class _OccurrenceFormScreenState extends State<OccurrenceFormScreen> {
  static const _maxPhotos = 6;
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _location = TextEditingController();
  final _people = TextEditingController();
  final _action = TextEditingController();
  final _police = TextEditingController();

  late OccurrenceType _type = widget.initialType ?? OccurrenceType.routine;
  Severity? _severity;
  late DateTime _when = AppScope.read(context).now;
  late String _siteId = AppScope.read(context).focusShift.siteId;
  final List<String> _photos = [];
  bool _saving = false;

  bool get _needsSeverity => _type == OccurrenceType.incident || _type == OccurrenceType.hazard || _type == OccurrenceType.alarm;
  bool get _isIncident => _type == OccurrenceType.incident || _type == OccurrenceType.alarm;
  bool get _dirty =>
      [_title, _description, _location, _people, _action, _police].any((c) => c.text.trim().isNotEmpty) || _photos.isNotEmpty;

  @override
  void dispose() {
    for (final c in [_title, _description, _location, _people, _action, _police]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickWhen() async {
    final now = AppScope.read(context).now;
    final date = await showDatePicker(context: context, initialDate: _when, firstDate: now.subtract(const Duration(days: 7)), lastDate: now);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (time == null) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() => _when = picked.isAfter(now) ? now : picked);
  }

  Future<void> _addPhoto() async {
    final path = await pickEvidencePhoto(context);
    if (path != null && mounted) setState(() => _photos.add(path));
  }

  // ------------------------------------------------------------------ steps

  int _step = 0;
  String? _stepError;

  /// The questions, one per screen. Severity and the SAPS number only show when they apply.
  List<_Step> get _steps => [
        _Step.type,
        if (_needsSeverity) _Step.severity,
        _Step.description,
        _Step.where,
        _Step.photos,
        _Step.review,
      ];

  _Step get _current => _steps[_step.clamp(0, _steps.length - 1)];

  /// Why the current answer isn't enough yet, or null when the officer can go on.
  String? _problem(_Step step) => switch (step) {
        _Step.severity => _severity == null ? 'Choose how serious this is.' : null,
        _Step.where => _location.text.trim().isEmpty ? 'Say where on site this happened.' : null,
        _Step.description => _description.text.trim().length < 10 ? 'Add a little more detail.' : null,
        _ => null,
      };

  void _next() {
    final problem = _problem(_current);
    if (problem != null) {
      setState(() => _stepError = problem);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _stepError = null;
      _step = (_step + 1).clamp(0, _steps.length - 1);
    });
  }

  void _back() {
    FocusScope.of(context).unfocus();
    setState(() {
      _stepError = null;
      _step = (_step - 1).clamp(0, _steps.length - 1);
    });
  }

  Future<void> _submit() async {
    for (final (i, step) in _steps.indexed) {
      if (_problem(step) != null) {
        setState(() {
          _step = i;
          _stepError = _problem(step);
        });
        return;
      }
    }
    setState(() => _saving = true);
    final app = AppScope.read(context);
    try {
      final entry = await app.submitOccurrence(OccurrenceDraft(
        type: _type,
        severity: _needsSeverity ? _severity : null,
        title: _title.text.trim().isNotEmpty ? _title.text.trim() : _headline(_description.text),
        description: _description.text.trim(),
        occurredAt: _when,
        siteId: _siteId,
        location: _location.text.trim(),
        peopleInvolved: _people.text.trim(),
        actionTaken: _action.text.trim(),
        policeReference: _isIncident ? _police.text.trim() : '',
        photoPaths: List.of(_photos),
      ));
      if (mounted) Navigator.pop(context, entry);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Couldn\'t send the report. Your answers are still here — try again.')));
    }
  }

  /// A short title from the first words of what the officer wrote.
  static String _headline(String text) {
    final first = text.trim().split(RegExp(r'[.!?\n]')).first.trim();
    return first.length <= 60 ? first : '${first.substring(0, 57).trimRight()}…';
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this report?'),
        content: const Text('Your answers will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep going')),
          TextButton(onPressed: () => Navigator.pop(context, true), style: TextButton.styleFrom(foregroundColor: Brand.red), child: const Text('Discard')),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final step = _current;
    final last = step == _Step.review;
    final optional = step == _Step.people || step == _Step.police || step == _Step.photos || (step == _Step.action && !_isIncident);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _saving) return;
        // Back goes to the previous question; from the first one it leaves (asking first if anything was written).
        if (_step > 0) {
          _back();
          return;
        }
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: _saving
                ? null
                : () async {
                    if (await _confirmDiscard() && context.mounted) Navigator.of(context).pop();
                  },
          ),
          title: Text('Step ${_step + 1} of ${steps.length}'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_step + 1) / steps.length),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 4, backgroundColor: Brand.hairline, color: Brand.navy),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
          child: Row(children: [
            if (_step > 0) ...[
              Expanded(child: OutlinedButton(onPressed: _saving ? null : _back, child: const Text('Back'))),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: _saving ? null : (last ? _submit : _next),
                child: _saving
                    ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Text(last ? 'Send report' : optional && _isEmpty(step) ? 'Skip' : 'Next'),
              ),
            ),
          ]),
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a), child: child),
          ),
          child: ListView(
            key: ValueKey(step),
            padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 20, Brand.pagePadding, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              ..._question(step),
              if (_stepError != null) ...[
                const SizedBox(height: 12),
                Row(children: [
                  const Icon(Icons.error_outline_rounded, size: 18, color: Brand.red),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_stepError!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Brand.red))),
                ]),
              ],
              if (AppScope.of(context).isSample && step == _Step.review) ...[
                const SizedBox(height: 20),
                const SampleNotice('Sample mode — entries and photos are stored on this phone only until CADRE is connected to your company.'),
              ],
            ],
          ),
        ),
      ),
    );
  }

  bool _isEmpty(_Step step) => switch (step) {
        _Step.people => _people.text.trim().isEmpty,
        _Step.police => _police.text.trim().isEmpty,
        _Step.photos => _photos.isEmpty,
        _Step.action => _action.text.trim().isEmpty,
        _ => false,
      };

  Widget _heading(String question, [String? help]) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(question, style: AppTheme.display(22)),
        if (help != null) ...[const SizedBox(height: 6), Text(help, style: t.bodyMedium?.copyWith(color: Brand.mutedInk))],
      ]),
    );
  }

  /// A big, easy-to-tap answer.
  Widget _option({required String label, String? detail, IconData? icon, Color? color, required bool selected, required VoidCallback onTap}) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? Brand.secondary : Colors.white,
        borderRadius: BorderRadius.circular(Brand.radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(Brand.radius),
          onTap: _saving ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Brand.radius),
              border: Border.all(color: selected ? Brand.navy : Brand.hairline, width: selected ? 2 : 1),
            ),
            child: Row(children: [
              if (icon != null) ...[Icon(icon, color: color ?? Brand.navy), const SizedBox(width: 14)],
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

  Widget _text(TextEditingController c, {String? hint, int lines = 1, TextCapitalization caps = TextCapitalization.sentences}) => TextField(
        controller: c,
        enabled: !_saving,
        autofocus: true,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 6,
        textCapitalization: caps,
        textInputAction: lines == 1 ? TextInputAction.next : TextInputAction.newline,
        onSubmitted: lines == 1 ? (_) => _next() : null,
        onChanged: (_) {
          if (_stepError != null) setState(() => _stepError = null);
          setState(() {});
        },
        decoration: InputDecoration(hintText: hint),
      );

  List<Widget> _question(_Step step) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    switch (step) {
      case _Step.type:
        return [
          _heading('What are you reporting?'),
          for (final type in OccurrenceType.values)
            _option(
              label: type.label,
              icon: occurrenceIcon(type),
              selected: _type == type,
              onTap: () => setState(() {
                _type = type;
                if (!_needsSeverity) _severity = null;
                _step = 1;
                _stepError = null;
              }),
            ),
        ];
      case _Step.severity:
        return [
          _heading('How serious is it?'),
          for (final (s, detail, color) in [
            (Severity.low, 'No one hurt, nothing taken or damaged', Brand.emerald),
            (Severity.medium, 'Damage, a loss or a risk that needs follow-up', Brand.amber),
            (Severity.high, 'Someone hurt, a crime, or danger right now', Brand.red),
          ])
            _option(
              label: s.label,
              detail: detail,
              icon: Icons.circle,
              color: color,
              selected: _severity == s,
              onTap: () => setState(() {
                _severity = s;
                _stepError = null;
                _step++;
              }),
            ),
        ];
      case _Step.when:
        final now = app.now;
        final justNow = now.difference(_when).inMinutes.abs() < 2;
        return [
          _heading('When did it happen?'),
          _option(label: 'Just now', icon: Icons.bolt_rounded, selected: justNow, onTap: () => setState(() => _when = AppScope.read(context).now)),
          _option(
            label: justNow ? 'Earlier' : '${Fmt.relativeDay(_when, now)}, ${Fmt.time(_when)}',
            detail: justNow ? 'Choose the date and time' : 'Tap to change',
            icon: Icons.event_outlined,
            selected: !justNow,
            onTap: _pickWhen,
          ),
        ];
      case _Step.where:
        final sites = app.data.sites.values.toList();
        return [
          _heading('Where did it happen?', 'For example: north fence, loading bay, parking level 2.'),
          if (sites.length > 1) ...[
            DropdownButtonFormField<String>(
              initialValue: _siteId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Site'),
              items: [for (final s in sites) DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))],
              onChanged: _saving ? null : (v) => setState(() => _siteId = v ?? _siteId),
            ),
            const SizedBox(height: 14),
          ],
          _text(_location, hint: 'Where on site'),
        ];
      case _Step.title:
        return [
          _heading('In a few words, what happened?', 'Like a headline. For example: "Gate left open" or "Delivery without a gate pass".'),
          _text(_title, hint: 'Short title'),
        ];
      case _Step.description:
        return [
          _heading('What happened?', 'Say what you saw, who was involved and what you did about it.'),
          _text(_description, hint: 'What happened', lines: 6),
        ];
      case _Step.action:
        return [
          _heading('What did you do about it?', _isIncident ? null : 'You can skip this.'),
          _text(_action, hint: 'For example: called the supervisor, locked the gate', lines: 3),
        ];
      case _Step.people:
        return [
          _heading('Who or what was involved?', 'Names, descriptions or number plates. You can skip this.'),
          _text(_people, hint: 'People or vehicles', lines: 2, caps: TextCapitalization.words),
        ];
      case _Step.police:
        return [
          _heading('Was it reported to SAPS?', 'If yes, type the case number. Otherwise skip.'),
          _text(_police, hint: 'e.g. CAS 214/11/2026', caps: TextCapitalization.characters),
        ];
      case _Step.photos:
        return [
          _heading('Add photos', 'Photos help the control room. You can skip this.'),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final p in _photos) EvidenceThumb(path: p, gallery: _photos, onRemove: _saving ? null : () => setState(() => _photos.remove(p))),
            if (_photos.length < _maxPhotos)
              InkWell(
                onTap: _saving ? null : _addPhoto,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Brand.border)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.add_a_photo_outlined, color: Brand.navy),
                    const SizedBox(height: 4),
                    Text('Add photo', style: t.labelMedium?.copyWith(fontSize: 12)),
                  ]),
                ),
              ),
          ]),
        ];
      case _Step.review:
        final site = app.data.sites[_siteId]?.name ?? '';
        final rows = <(String, String, _Step)>[
          ('Type', _type.label, _Step.type),
          if (_needsSeverity) ('How serious', _severity?.label ?? '', _Step.severity),
          ('When', '${Fmt.relativeDay(_when, app.now)}, ${Fmt.time(_when)}', _Step.when),
          ('Where', [site, _location.text.trim()].where((x) => x.isNotEmpty).join(' · '), _Step.where),
          ('What happened', _description.text.trim(), _Step.description),
          ('Photos', _photos.isEmpty ? 'None' : '${_photos.length}', _Step.photos),
        ];
        return [
          _heading('Check and send', 'Tap anything to change it.'),
          SLCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final (label, value, target) in rows)
                ListTile(
                  title: Text(label, style: t.bodySmall),
                  subtitle: Text(value, style: t.bodyMedium?.copyWith(color: Brand.ink), maxLines: 4, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.edit_outlined, size: 18, color: Brand.mutedInk),
                  onTap: _saving
                      ? null
                      : target == _Step.when
                          ? _pickWhen
                          : () => setState(() => _step = _steps.indexOf(target)),
                ),
            ]),
          ),
        ];
    }
  }
}

enum _Step { type, severity, when, where, title, description, action, people, police, photos, review }
