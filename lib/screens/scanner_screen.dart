import 'package:flutter/material.dart';

import '../state/site_controller.dart';
import '../theme/brand.dart';
import '../widgets/ui.dart';

/// The phone and its scanner: is it plugged in, are the fingerprints copied onto it, are scans
/// waiting for signal. CADRE shows the same on its Fingerprint scanners page.
class ScannerScreen extends StatelessWidget {
  const ScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = SiteScope.of(context);
    final t = Theme.of(context).textTheme;
    final (String state, Tone tone) = switch (app.scanner) {
      ScannerState.ready => (app.syncing ? 'Updating' : 'Ready', app.syncing ? Tone.info : Tone.success),
      ScannerState.connecting => ('Connecting', Tone.info),
      ScannerState.failed => ('Problem', Tone.danger),
      ScannerState.none => ('Not connected', Tone.warning),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner')),
      body: ListView(padding: const EdgeInsets.all(Brand.pagePadding), children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.fingerprint, color: Brand.blue, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text(app.sensor?.model != null ? '${app.sensor!.model} scanner' : 'Fingerprint scanner', style: t.titleMedium)),
              StatusPill(state, tone: tone),
            ]),
            if (app.scannerError != null) ...[
              const SizedBox(height: 10),
              Text(app.scannerError!, style: t.bodySmall?.copyWith(color: Brand.red)),
            ],
            const SizedBox(height: 8),
            InfoRow('Fingerprints on the scanner', Text('${app.onScanner} of ${app.siteList.length}')),
            InfoRow('Slots', Text('${app.sensor?.capacity ?? 200}')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: app.connectScanner, icon: const Icon(Icons.usb_rounded), label: const Text('Reconnect'))),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: app.scanner == ScannerState.ready && !app.syncing ? app.syncScanner : null,
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Update'),
                ),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('This phone', style: t.titleMedium),
            const SizedBox(height: 4),
            InfoRow('Site', Text(app.phone?.siteName ?? '—')),
            InfoRow('Signal', StatusPill(app.online ? 'Online' : 'Offline', tone: app.online ? Tone.success : Tone.warning)),
            InfoRow('Scans waiting to send', Text('${app.pendingScans}')),
            InfoRow('App version', const Text(appVersion)),
          ]),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Setting up the scanner', style: t.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Plug the scanner into the phone with the USB OTG adapter and allow ShiftLink to use it. '
              'The fingerprints for this site copy onto it by themselves. Enrol new officers from CADRE.',
              style: t.bodySmall,
            ),
          ]),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Sign out this phone?'),
                content: const Text('Nobody can clock in here until it signs in again with the password from CADRE.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sign out')),
                ],
              ),
            );
            if (ok == true) await app.signOut();
          },
          icon: const Icon(Icons.logout_rounded, color: Brand.red),
          label: const Text('Sign out', style: TextStyle(color: Brand.red)),
        ),
      ]),
    );
  }
}
