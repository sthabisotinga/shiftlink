import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/tiles.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  AnnouncementCategory? _category;
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final list = app.announcements.where((a) => (_category == null || a.category == _category) && (!_unreadOnly || !a.read)).toList();
    final t = Theme.of(context).textTheme;

    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: selected,
            showCheckmark: false,
            labelStyle: t.labelMedium?.copyWith(color: selected ? Colors.white : Brand.ink),
            onSelected: (_) => onTap(),
          ),
        );

    return TabPage(
      title: 'Announcements',
      subtitle: app.unreadCount == 0 ? 'You\'re all caught up' : '${app.unreadCount} unread',
      onRefresh: app.refresh,
      actions: [
        if (app.unreadCount > 0)
          TextButton(onPressed: () => app.markRead(app.announcements.where((a) => !a.read).map((a) => a.id)), child: const Text('Mark all read')),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 2, Brand.pagePadding, 6),
              children: [
                chip('All', _category == null && !_unreadOnly, () => setState(() {
                      _category = null;
                      _unreadOnly = false;
                    })),
                chip('Unread', _unreadOnly, () => setState(() => _unreadOnly = !_unreadOnly)),
                for (final c in AnnouncementCategory.values) chip(c.label, _category == c, () => setState(() => _category = _category == c ? null : c)),
              ],
            ),
          ),
        ),
        if (list.isEmpty)
          const PagePad(
            child: Padding(
              padding: EdgeInsets.only(top: 12),
              child: EmptyState(icon: Icons.campaign_outlined, title: 'Nothing here', message: 'No announcements match this filter.'),
            ),
          ),
        for (final a in list) PagePad(child: Padding(padding: const EdgeInsets.only(top: 10), child: AnnouncementTile(announcement: a))),
      ],
    );
  }
}
