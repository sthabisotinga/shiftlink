import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../services/launcher.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/shift_hero.dart';
import '../../widgets/tiles.dart';
import '../announcements/announcements_screen.dart';
import '../occurrences/occurrence_form_screen.dart';
import '../tasks/tasks_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting(DateTime now) => now.hour < 12 ? 'Good morning' : (now.hour < 17 ? 'Good afternoon' : 'Good evening');

  void _open(BuildContext context, Widget page, {bool dialog = false}) =>
      Navigator.push(context, MaterialPageRoute(fullscreenDialog: dialog, builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = app.now;
    final t = Theme.of(context).textTheme;
    final important = app.announcements.where((a) => !a.read && a.important).firstOrNull;
    final next = app.upcomingShifts(limit: 1).firstOrNull;
    final tasksLeft = app.openTaskCount;
    final unread = app.unreadCount;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          color: Brand.emerald,
          onRefresh: app.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // Navy header: greeting and the current shift.
              SliverToBoxAdapter(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: Brand.brandGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 10, Brand.pagePadding, 22),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Semantics(
                            button: true,
                            label: 'Profile',
                            child: GestureDetector(
                              onTap: () => app.tab.value = 4,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: Brand.emeraldBright),
                                child: CircleAvatar(
                                  radius: 21,
                                  backgroundColor: Brand.navy,
                                  child: Text(app.officer.initials, style: t.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${_greeting(now)},', style: t.bodySmall?.copyWith(color: Brand.onNavyMuted)),
                              Text(app.officer.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.display(21, color: Colors.white)),
                            ]),
                          ),
                          _BellButton(count: unread),
                        ]),
                        const SizedBox(height: 6),
                        Row(children: [
                          const Icon(Icons.calendar_today_rounded, size: 13, color: Brand.onNavyMuted),
                          const SizedBox(width: 6),
                          Text(Fmt.dayLong(now), style: t.bodySmall?.copyWith(color: Brand.onNavyMuted)),
                        ]),
                        const SizedBox(height: 18),
                        const ShiftHeroCard(embedded: true),
                      ]),
                    ),
                  ),
                ),
              ),

              // Two main actions.
              PagePad(
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Row(children: [
                    Expanded(
                      child: _ActionCard(
                        icon: Icons.edit_note_rounded,
                        title: 'Report\nincident',
                        subtitle: 'Add to the OB',
                        color: Brand.navy,
                        onTap: () => _open(context, const OccurrenceFormScreen(), dialog: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionCard(
                        icon: Icons.support_agent_rounded,
                        title: 'Call control\nroom',
                        subtitle: '24-hour line',
                        color: Brand.red,
                        onTap: () => Launcher.call(context, app.company.controlRoomPhone),
                      ),
                    ),
                  ]),
                ),
              ),

              if (important != null) ...[
                const PagePad(child: SectionHeader('Important')),
                PagePad(child: AnnouncementTile(announcement: important, emphasised: true)),
              ],

              const PagePad(child: SectionHeader('Your day')),
              PagePad(
                child: SLCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    _Row(
                      icon: Icons.task_alt_rounded,
                      tone: tasksLeft > 0 ? Tone.warning : Tone.success,
                      title: 'Duty tasks',
                      subtitle: tasksLeft == 0 ? 'Everything is done' : 'For this shift',
                      badge: tasksLeft == 0 ? 'All done' : '$tasksLeft left',
                      badgeTone: tasksLeft > 0 ? Tone.warning : Tone.success,
                      onTap: () => _open(context, const TasksScreen()),
                    ),
                    const Divider(indent: 68, endIndent: 16),
                    _Row(
                      icon: Icons.campaign_outlined,
                      tone: Tone.info,
                      title: 'Notices',
                      subtitle: 'From your company',
                      badge: unread == 0 ? 'No new' : '$unread new',
                      badgeTone: unread > 0 ? Tone.danger : Tone.neutral,
                      onTap: () => _open(context, const AnnouncementsScreen()),
                    ),
                    if (next != null) ...[
                      const Divider(indent: 68, endIndent: 16),
                      _Row(
                        icon: Icons.event_outlined,
                        tone: Tone.success,
                        title: 'Next shift',
                        subtitle: '${Fmt.relativeDay(next.start, now)} · ${Fmt.range(next.start, next.end)}',
                        onTap: () => app.tab.value = 2,
                      ),
                    ],
                  ]),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SLCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
        const SizedBox(height: 14),
        Text(title, maxLines: 2, style: AppTheme.display(15, height: 1.2)),
        const SizedBox(height: 4),
        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.badgeTone = Tone.neutral,
  });
  final IconData icon;
  final Tone tone;
  final String title;
  final String subtitle;
  final String? badge;
  final Tone badgeTone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          IconTile(icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleSmall),
              const SizedBox(height: 1),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
            ]),
          ),
          if (badge != null) ...[const SizedBox(width: 8), StatusPill(badge!, tone: badgeTone)],
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: Brand.border),
        ]),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Announcements',
        style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.1), fixedSize: const Size(46, 46)),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AnnouncementsScreen())),
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          backgroundColor: Brand.red,
          child: const Icon(Icons.notifications_none_rounded, size: 24, color: Colors.white),
        ),
      );
}
