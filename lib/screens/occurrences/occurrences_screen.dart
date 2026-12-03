import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/tiles.dart';
import 'occurrence_form_screen.dart';

class OccurrencesScreen extends StatefulWidget {
  const OccurrencesScreen({super.key});

  @override
  State<OccurrencesScreen> createState() => _OccurrencesScreenState();
}

class _OccurrencesScreenState extends State<OccurrencesScreen> {
  String _query = '';

  Future<void> _new() async {
    final entry = await Navigator.push<Occurrence>(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const OccurrenceFormScreen()));
    if (entry != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${entry.reference} added to the Occurrence Book')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final q = _query.trim().toLowerCase();
    final entries = app.occurrences.where((e) {
      if (q.isEmpty) return true;
      return '${e.reference} ${e.title} ${e.description} ${e.location}'.toLowerCase().contains(q);
    }).toList()
      // Newest on top.
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    // Group by calendar day.
    final groups = <DateTime, List<Occurrence>>{};
    for (final e in entries) {
      groups.putIfAbsent(DateTime(e.occurredAt.year, e.occurredAt.month, e.occurredAt.day), () => []).add(e);
    }

    return TabPage(
      title: 'Occurrence Book',
      subtitle: '${app.siteOf(app.focusShift.siteId).name} · ${app.occurrences.length} entries',
      onRefresh: app.refresh,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        backgroundColor: Brand.emerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New entry'),
      ),
      slivers: [
        PagePad(
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search entries',
              prefixIcon: Icon(Icons.search_rounded),
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 4)),
        if (entries.isEmpty)
          PagePad(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: EmptyState(
                icon: Icons.menu_book_outlined,
                title: q.isEmpty ? 'No entries yet' : 'No matching entries',
                message: q.isEmpty ? 'Record incidents and daily occurrences as they happen.' : 'Try a different search.',
                action: q.isEmpty ? FilledButton.icon(onPressed: _new, icon: const Icon(Icons.add_rounded), label: const Text('New entry')) : null,
              ),
            ),
          ),
        for (final MapEntry(key: day, value: list) in groups.entries) ...[
          PagePad(child: SectionHeader(Fmt.relativeDay(day, app.now) == 'Today' || Fmt.relativeDay(day, app.now) == 'Yesterday' ? Fmt.relativeDay(day, app.now) : Fmt.dayLong(day), padding: const EdgeInsets.fromLTRB(4, 16, 0, 8))),
          for (final e in list) PagePad(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: OccurrenceTile(entry: e))),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 64)),
      ],
    );
  }
}
