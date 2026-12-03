import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../services/launcher.dart';
import '../../services/location_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import 'emergency_contacts_screen.dart';
import 'payslips_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _chooseLocation(BuildContext context, AppController app) async {
    final mode = await showModalBottomSheet<LocationMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('Location source', style: AppTheme.display(18))),
            RadioGroup<LocationMode>(
              groupValue: app.settings.locationMode,
              onChanged: (m) => Navigator.pop(context, m),
              child: Column(children: [
                for (final m in LocationMode.values)
                  if (m == LocationMode.device || app.isSample)
                    RadioListTile<LocationMode>(value: m, title: Text(m.label), subtitle: Text(m.description), activeColor: Brand.emerald),
              ]),
            ),
          ]),
        ),
      ),
    );
    if (mode != null) await app.updateSettings(app.settings.copyWith(locationMode: mode));
  }

  Future<void> _signOut(BuildContext context, AppController app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(app.onDuty
            ? 'You are still on duty. Signing out does not clock you out — your shift keeps running until you clock out.'
            : 'You\'ll need your employee number and PIN to sign in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), style: TextButton.styleFrom(foregroundColor: Brand.red), child: const Text('Sign out')),
        ],
      ),
    );
    if (ok == true) await app.signOut();
  }

  Future<void> _reset(BuildContext context, AppController app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset sample data?'),
        content: const Text('This removes the clock-ins, OB entries, task progress and contact changes made on this phone, and restores the sample roster.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), style: TextButton.styleFrom(foregroundColor: Brand.red), child: const Text('Reset')),
        ],
      ),
    );
    if (ok != true) return;
    await app.resetSampleData();
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sample data restored')));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final o = app.officer;
    final c = app.company;
    final t = Theme.of(context).textTheme;
    final now = app.now;
    final psiraDays = o.psiraExpiry?.difference(now).inDays;

    Widget card(List<Widget> rows) => SLCard(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Column(children: rows));

    return TabPage(
      title: 'Profile',
      onRefresh: app.refresh,
      slivers: [
        PagePad(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: Brand.brandGradient, borderRadius: BorderRadius.circular(20), boxShadow: Brand.elevatedShadow),
            child: Row(children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: Brand.emeraldBright,
                child: Text(o.initials, style: AppTheme.display(22, color: Colors.white)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.fullName, style: AppTheme.display(20, color: Colors.white)),
                  Text('${o.jobTitle} · ${c.name}', style: t.bodySmall?.copyWith(color: Brand.onNavyMuted)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _DarkPill(o.employeeNumber),
                    _DarkPill('PSIRA Grade ${o.psiraGrade}'),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        const PagePad(child: SectionHeader('My details')),
        PagePad(
          child: card([
            InfoRow(icon: Icons.phone_outlined, label: 'Mobile', value: o.phone),
            InfoRow(icon: Icons.location_on_outlined, label: 'Home site', value: app.siteOf(o.homeSiteId).name),
            InfoRow(
              icon: Icons.verified_user_outlined,
              label: 'PSIRA',
              value: o.psiraExpiry == null ? (o.psiraNumber.isEmpty ? 'Not on file' : o.psiraNumber) : 'Expires ${Fmt.dayYear(o.psiraExpiry!)}',
              trailing: psiraDays == null
                  ? null
                  : psiraDays <= 90
                      ? StatusPill(psiraDays < 0 ? 'Expired' : 'Renew soon', tone: psiraDays < 0 ? Tone.danger : Tone.warning)
                      : const StatusPill('Valid', tone: Tone.success),
            ),
          ]),
        ),
        PagePad(
          child: Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text('To change your details, contact HR.', style: t.bodySmall),
          ),
        ),
        const PagePad(child: SectionHeader('Get help')),
        PagePad(
          child: card([
            InfoRow(
              icon: Icons.support_agent_rounded,
              label: 'Control room (24 hours)',
              value: c.controlRoomPhone,
              trailing: RoundAction(icon: Icons.call_rounded, tooltip: 'Call control room', onPressed: () => Launcher.call(context, c.controlRoomPhone), tone: Tone.danger),
            ),
            InfoRow(
              icon: Icons.groups_outlined,
              label: 'HR',
              value: c.hrPhone,
              trailing: RoundAction(icon: Icons.call_rounded, tooltip: 'Call HR', onPressed: () => Launcher.call(context, c.hrPhone)),
            ),
          ]),
        ),
        const PagePad(child: SectionHeader('Payslips')),
        PagePad(
          child: SLCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined, color: Brand.mutedInk),
              title: Text('My payslips', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text('Month by month, from payroll', style: t.bodySmall),
              trailing: const Icon(Icons.chevron_right_rounded, color: Brand.border),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PayslipsScreen())),
            ),
          ),
        ),
        PagePad(
          child: SectionHeader(
            'Emergency contacts',
            actionLabel: 'Edit',
            onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyContactsScreen())),
          ),
        ),
        PagePad(
          child: o.emergencyContacts.isEmpty
              ? EmptyState(
                  icon: Icons.contact_emergency_outlined,
                  title: 'No emergency contacts',
                  message: 'Add someone we can call if something happens to you on duty.',
                  action: FilledButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyContactsScreen())),
                    child: const Text('Add a contact'),
                  ),
                )
              : card([
                  for (final e in o.emergencyContacts)
                    InfoRow(
                      icon: Icons.contact_emergency_outlined,
                      label: e.relationship,
                      value: '${e.name} · ${e.phone}',
                      trailing: RoundAction(icon: Icons.call_rounded, tooltip: 'Call ${e.name}', onPressed: () => Launcher.call(context, e.phone)),
                    ),
                ]),
        ),
        const PagePad(child: SectionHeader('Settings')),
        PagePad(
          child: SLCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.my_location_rounded, color: Brand.mutedInk),
                title: Text('Location source', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                subtitle: Text(app.settings.locationMode.label, style: t.bodySmall),
                trailing: const Icon(Icons.chevron_right_rounded, color: Brand.border),
                onTap: () => _chooseLocation(context, app),
              ),
              const Divider(indent: 16, endIndent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.alarm_rounded, color: Brand.mutedInk),
                title: Text('Shift reminders', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                subtitle: Text('An hour before my shift', style: t.bodySmall),
                value: app.settings.shiftReminders,
                onChanged: (v) => app.updateSettings(app.settings.copyWith(shiftReminders: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.campaign_outlined, color: Brand.mutedInk),
                title: Text('Notice alerts', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                value: app.settings.announcementAlerts,
                onChanged: (v) => app.updateSettings(app.settings.copyWith(announcementAlerts: v)),
              ),
              const Divider(indent: 16, endIndent: 16),
              if (app.isSample)
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded, color: Brand.mutedInk),
                  title: Text('Reset sample data', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  onTap: () => _reset(context, app),
                ),
              ListTile(
                leading: const Icon(Icons.logout_rounded, color: Brand.red),
                title: Text('Sign out', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: Brand.red)),
                onTap: () => _signOut(context, app),
              ),
            ]),
          ),
        ),
        if (app.isSample)
          const PagePad(
            child: Padding(
              padding: EdgeInsets.only(top: 14),
              child: SampleNotice('Sample mode — this app is showing sample data. Reminders and alerts are saved as preferences and start once your company connects CADRE.'),
            ),
          ),
      ],
    );
  }
}

class _DarkPill extends StatelessWidget {
  const _DarkPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white, fontSize: 11.5)),
      );
}
