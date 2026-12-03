import 'dart:async';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../state/site_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';
import '../widgets/ui.dart';

/// Officers waiting to be enrolled at this site. CADRE sends them here from the officer's page
/// (Fingerprints → Enrol fingerprint).
class EnrolScreen extends StatelessWidget {
  const EnrolScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = SiteScope.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Enrol fingerprints')),
      body: ListView(padding: const EdgeInsets.all(Brand.pagePadding), children: [
        Text('To enrol an officer, open them in CADRE (Officers → officer → Fingerprints → Enrol fingerprint) and choose this site. They appear here.',
            style: t.bodySmall),
        const SizedBox(height: 16),
        if (app.requests.isEmpty)
          Panel(
            child: Column(children: [
              const Icon(Icons.how_to_reg_outlined, size: 40, color: Brand.input),
              const SizedBox(height: 8),
              Text('Nobody is waiting to enrol', style: t.titleSmall),
            ]),
          )
        else
          for (final r in app.requests) ...[
            Panel(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: const CircleAvatar(backgroundColor: Brand.blueSoft, child: Icon(Icons.fingerprint, color: Brand.blue)),
                title: Text(r.employeeName, style: t.titleSmall),
                subtitle: Text(fingerName(r.finger), style: t.bodySmall),
                trailing: FilledButton(
                  onPressed: app.scanner == ScannerState.ready ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EnrolFlow(request: r))) : null,
                  child: const Text('Enrol'),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        if (app.requests.isNotEmpty && app.scanner != ScannerState.ready)
          Text('Plug in the scanner to enrol.', style: t.bodySmall?.copyWith(color: Brand.red)),
      ]),
    );
  }
}

/// Three touches of the same finger, then the template goes to CADRE.
class EnrolFlow extends StatefulWidget {
  const EnrolFlow({super.key, required this.request});
  final EnrolRequest request;

  @override
  State<EnrolFlow> createState() => _EnrolFlowState();
}

class _EnrolFlowState extends State<EnrolFlow> {
  EnrolStep _step = EnrolStep.place1;
  String? _message;
  StreamSubscription<(EnrolStep, String?)>? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    _sub?.cancel();
    setState(() {
      _step = EnrolStep.place1;
      _message = null;
    });
    _sub = SiteScope.read(context).enrol(widget.request).listen((e) {
      if (mounted) {
        setState(() {
          _step = e.$1;
          _message = e.$2;
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final app = SiteScope.of(context);
    final r = widget.request;
    final (String title, String detail) = switch (_step) {
      EnrolStep.place1 => ('Place the finger', '${r.employeeName}: put your ${fingerName(r.finger).toLowerCase()} flat on the scanner.'),
      EnrolStep.lift1 || EnrolStep.lift2 => ('Lift the finger', 'Good. Lift it off the scanner.'),
      EnrolStep.place2 => ('Place it again', 'The same finger, flat on the scanner.'),
      EnrolStep.place3 => ('One more time', 'The same finger, to check it.'),
      EnrolStep.sending => ('Sending to CADRE…', 'Keep the phone on.'),
      EnrolStep.done => ('Enrolled', _message ?? 'Done.'),
      EnrolStep.failed => ("That didn't work", _message ?? 'Try again.'),
    };
    final touches = switch (_step) {
      EnrolStep.place1 => 0,
      EnrolStep.lift1 || EnrolStep.place2 => 1,
      EnrolStep.lift2 || EnrolStep.place3 => 2,
      _ => 3,
    };
    final done = _step == EnrolStep.done;
    final failed = _step == EnrolStep.failed;
    final color = done ? Brand.green : failed ? Brand.red : Brand.blue;
    return PopScope(
      canPop: !app.enrolling,
      child: Scaffold(
        appBar: AppBar(title: Text('Enrol ${r.employeeName}')),
        body: Padding(
          padding: const EdgeInsets.all(Brand.pagePadding),
          child: Column(children: [
            const SizedBox(height: 24),
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.08), border: Border.all(color: color.withValues(alpha: 0.3), width: 2)),
              child: Icon(done ? Icons.check_rounded : failed ? Icons.close_rounded : Icons.fingerprint_rounded, size: 80, color: color),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 36,
                  height: 6,
                  decoration: BoxDecoration(color: i < touches ? color : Brand.border, borderRadius: BorderRadius.circular(3)),
                ),
            ]),
            const SizedBox(height: 24),
            Text(title, style: AppTheme.display(24), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(detail, style: t.bodyLarge?.copyWith(color: Brand.mutedInk), textAlign: TextAlign.center),
            if (app.simulated != null && !done && !failed) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.science_outlined),
                label: const Text('Simulate a touch'),
                onPressed: () async {
                  final sim = app.simulated!;
                  sim.touch('${r.employeeId}:${r.finger}');
                  await Future<void>.delayed(const Duration(milliseconds: 700));
                  sim.touch(null);
                },
              ),
            ],
            const Spacer(),
            if (done) FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            if (failed) ...[
              FilledButton(onPressed: _start, child: const Text('Start again')),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ],
          ]),
        ),
      ),
    );
  }
}
