import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() => _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  late List<EmergencyContact> _contacts = List.of(AppScope.read(context).officer.emergencyContacts);
  bool _saving = false;
  bool _changed = false;

  Future<void> _edit([EmergencyContact? existing]) async {
    final result = await showModalBottomSheet<EmergencyContact>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ContactSheet(existing: existing),
    );
    if (result == null) return;
    setState(() {
      final i = _contacts.indexWhere((c) => c.id == result.id);
      if (i >= 0) {
        _contacts[i] = result;
      } else {
        _contacts = [..._contacts, result];
      }
      _changed = true;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await AppScope.read(context).saveContacts(_contacts);
      messenger.showSnackBar(const SnackBar(content: Text('Emergency contacts saved')));
      nav.pop();
    } catch (_) {
      setState(() => _saving = false);
      messenger.showSnackBar(const SnackBar(content: Text('Couldn\'t save your contacts. Try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency contacts')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
        child: FilledButton(
          onPressed: _saving || !_changed ? null : _save,
          child: _saving ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Save changes'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 24),
        children: [
          Text('We call these people if you are injured or unreachable while on duty. Add at least one.', style: t.bodyMedium?.copyWith(color: Brand.mutedInk)),
          const SizedBox(height: 16),
          for (final c in _contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SLCard(
                onTap: () => _edit(c),
                child: Row(children: [
                  const IconTile(Icons.person_outline_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name, style: t.titleSmall),
                      Text('${c.relationship} · ${c.phone}', style: t.bodySmall),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Remove ${c.name}',
                    onPressed: () => setState(() {
                      _contacts = _contacts.where((x) => x.id != c.id).toList();
                      _changed = true;
                    }),
                    icon: const Icon(Icons.delete_outline_rounded, color: Brand.red),
                  ),
                ]),
              ),
            ),
          OutlinedButton.icon(onPressed: _contacts.length >= 4 ? null : () => _edit(), icon: const Icon(Icons.add_rounded), label: const Text('Add contact')),
        ],
      ),
    );
  }
}

class _ContactSheet extends StatefulWidget {
  const _ContactSheet({this.existing});
  final EmergencyContact? existing;

  @override
  State<_ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<_ContactSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _relationship = TextEditingController(text: widget.existing?.relationship);
  late final _phone = TextEditingController(text: widget.existing?.phone);

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _done() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      EmergencyContact(
        id: widget.existing?.id ?? 'ec-${DateTime.now().microsecondsSinceEpoch}',
        name: _name.text.trim(),
        relationship: _relationship.text.trim(),
        phone: _phone.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(Brand.pagePadding, 0, Brand.pagePadding, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.existing == null ? 'Add contact' : 'Edit contact', style: AppTheme.display(20)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full name'),
            validator: (v) => (v ?? '').trim().length < 2 ? 'Enter their name' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _relationship,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Relationship', hintText: 'e.g. Mother, Partner'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'How are they related to you?' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
            decoration: const InputDecoration(labelText: 'Phone number', hintText: '+27 82 000 0000'),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 9 ? 'Enter a valid phone number' : null,
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: _done, child: Text(widget.existing == null ? 'Add' : 'Update')),
        ]),
      ),
    );
  }
}
