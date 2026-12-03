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
  final _form = GlobalKey<FormState>();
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
  bool _showSeverityError = false;
  bool _more = false;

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

  Future<void> _submit() async {
    final valid = _form.currentState!.validate();
    setState(() => _showSeverityError = _needsSeverity && _severity == null);
    if (!valid || _showSeverityError) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please complete the highlighted fields.')));
      return;
    }
    setState(() => _saving = true);
    final app = AppScope.read(context);
    try {
      final entry = await app.submitOccurrence(OccurrenceDraft(
        type: _type,
        severity: _needsSeverity ? _severity : null,
        title: _title.text.trim(),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Couldn\'t save the entry. Your text is still here — try again.')));
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this entry?'),
        content: const Text('What you have written will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep writing')),
          TextButton(onPressed: () => Navigator.pop(context, true), style: TextButton.styleFrom(foregroundColor: Brand.red), child: const Text('Discard')),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () async {
              if (await _confirmDiscard() && context.mounted) Navigator.of(context).pop();
            },
          ),
          title: const Text('New OB entry'),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
          child: FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Text('Submit'),
          ),
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Text('What are you recording?', style: AppTheme.display(16)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final type in OccurrenceType.values)
                  ChoiceChip(
                    avatar: Icon(occurrenceIcon(type), size: 17, color: _type == type ? Colors.white : Brand.navy),
                    label: Text(type.label),
                    selected: _type == type,
                    showCheckmark: false,
                    labelStyle: t.labelMedium?.copyWith(color: _type == type ? Colors.white : Brand.ink),
                    onSelected: _saving ? null : (_) => setState(() => _type = type),
                  ),
              ]),
              if (_needsSeverity) ...[
                const SizedBox(height: 20),
                Text('Severity', style: t.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<Severity>(
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  segments: [for (final s in Severity.values) ButtonSegment(value: s, label: Text(s.label))],
                  selected: {?_severity},
                  onSelectionChanged: (v) => setState(() {
                    _severity = v.firstOrNull;
                    _showSeverityError = false;
                  }),
                ),
                if (_showSeverityError)
                  Padding(padding: const EdgeInsets.only(top: 6, left: 12), child: Text('Choose how serious this is', style: t.bodySmall?.copyWith(color: Brand.red))),
              ],
              const SizedBox(height: 22),
              TextFormField(
                controller: _title,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Short title', hintText: 'e.g. Delivery vehicle without a gate pass', counterText: ''),
                validator: (v) => (v ?? '').trim().length < 4 ? 'Give the entry a short title' : null,
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: _PickerField(label: 'Date & time', value: '${Fmt.relativeDay(_when, app.now)}, ${Fmt.time(_when)}', icon: Icons.event_outlined, onTap: _saving ? null : _pickWhen),
                ),
              ]),
              const SizedBox(height: 14),
              TextFormField(
                controller: _location,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Where on site', hintText: 'e.g. North fence, loading bay, P2'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Say where on site this happened' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                enabled: !_saving,
                minLines: 4,
                maxLines: 10,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What happened',
                  alignLabelWithHint: true,
                  hintText: 'Describe what you saw and heard, in order. Include times, vehicle registrations and descriptions of people.',
                ),
                validator: (v) => (v ?? '').trim().length < 15 ? 'Add a little more detail (at least 15 characters)' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _action,
                enabled: !_saving,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: _isIncident ? 'Action taken' : 'Action taken (optional)', alignLabelWithHint: true),
                validator: (v) => _isIncident && (v ?? '').trim().isEmpty ? 'Record what you did in response' : null,
              ),
              const SizedBox(height: 6),
              if (!_more)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _more = true),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add more details'),
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _siteId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Site'),
                  items: [for (final s in app.data.sites.values) DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))],
                  onChanged: _saving ? null : (v) => setState(() => _siteId = v ?? _siteId),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _people,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'People or vehicles involved (optional)'),
                ),
                const SizedBox(height: 14),
                if (_isIncident) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _police,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'SAPS case number (if reported)', hintText: 'e.g. CAS 214/11/2026'),
                  ),
                ],
              ],
              const SizedBox(height: 22),
              Row(children: [
                Expanded(child: Text('Photos', style: t.titleSmall)),
                Text('${_photos.length}/$_maxPhotos', style: t.bodySmall),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final p in _photos) EvidenceThumb(path: p, gallery: _photos, onRemove: _saving ? null : () => setState(() => _photos.remove(p))),
                if (_photos.length < _maxPhotos)
                  InkWell(
                    onTap: _saving ? null : _addPhoto,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Brand.border, style: BorderStyle.solid),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.add_a_photo_outlined, color: Brand.navy),
                        const SizedBox(height: 4),
                        Text('Add photo', style: t.labelMedium?.copyWith(fontSize: 11)),
                      ]),
                    ),
                  ),
              ]),
              if (app.isSample) ...[
                const SizedBox(height: 20),
                const SampleNotice('Sample mode — entries and photos are stored on this phone only until ShiftLink is connected to your company.'),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({required this.label, required this.value, required this.icon, required this.onTap});
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon)),
          child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ),
      );
}
