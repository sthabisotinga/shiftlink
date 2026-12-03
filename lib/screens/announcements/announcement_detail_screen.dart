import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/tiles.dart';
import '../shifts/shift_detail_screen.dart';

class AnnouncementDetailScreen extends StatefulWidget {
  const AnnouncementDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<AnnouncementDetailScreen> createState() => _AnnouncementDetailScreenState();
}

class _AnnouncementDetailScreenState extends State<AnnouncementDetailScreen> {
  @override
  void initState() {
    super.initState();
    // Opening an announcement marks it read.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).markRead([widget.id]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final a = app.announcements.where((x) => x.id == widget.id).firstOrNull;
    if (a == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This announcement has been withdrawn.')));
    final t = Theme.of(context).textTheme;
    final tone = categoryTone(a.category);

    return Scaffold(
      appBar: AppBar(title: Text(a.category.label)),
      bottomNavigationBar: a.shiftId == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(Brand.pagePadding, 8, Brand.pagePadding, 12),
              child: FilledButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ShiftDetailScreen(shiftId: a.shiftId!))),
                icon: const Icon(Icons.event_outlined),
                label: const Text('View the updated shift'),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 4, Brand.pagePadding, 32),
        children: [
          Row(children: [
            StatusPill(a.category.label, tone: tone, icon: categoryIcon(a.category)),
            if (a.important) ...[const SizedBox(width: 6), const StatusPill('Important', tone: Tone.danger)],
          ]),
          const SizedBox(height: 14),
          Text(a.title, style: AppTheme.display(23, height: 1.25)),
          const SizedBox(height: 14),
          Row(children: [
            CircleAvatar(radius: 16, backgroundColor: Brand.secondary, child: Icon(categoryIcon(a.category), size: 16, color: Brand.navy)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.author, style: t.labelMedium),
                Text('${Fmt.dayLong(a.postedAt)} at ${Fmt.time(a.postedAt)}', style: t.bodySmall),
              ]),
            ),
          ]),
          const SizedBox(height: 18),
          const Divider(),
          const SizedBox(height: 18),
          Text(a.body, style: t.bodyLarge?.copyWith(height: 1.6)),
        ],
      ),
    );
  }
}
