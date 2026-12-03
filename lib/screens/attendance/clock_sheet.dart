import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'selfie_camera_screen.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../services/location_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/geofence_radar.dart';

/// Opens the GPS-verified clock-in or clock-out flow for [shift].
///
/// Returns the saved record, or null if the officer cancelled.
Future<AttendanceRecord?> showClockSheet(BuildContext context, Shift shift) {
  return showModalBottomSheet<AttendanceRecord>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ClockSheet(shift: shift),
  );
}

enum _Stage { locating, located, failed, saving, done }

class _ClockSheet extends StatefulWidget {
  const _ClockSheet({required this.shift});
  final Shift shift;

  @override
  State<_ClockSheet> createState() => _ClockSheetState();
}

class _ClockSheetState extends State<_ClockSheet> {
  _Stage _stage = _Stage.locating;
  GeofenceCheck? _check;
  LocationFailure? _failure;
  AttendanceRecord? _saved;
  String? _saveError;
  final _reason = TextEditingController();
  late final AppController _app = AppScope.read(context);
  late final AttendanceRecord? _open = _app.recordFor(widget.shift.id);
  bool get _isClockOut => _open != null && _open.open;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _stage = _Stage.locating;
      _failure = null;
    });
    try {
      final check = await _app.verifyLocation(_app.siteOf(widget.shift.siteId));
      if (!mounted) return;
      HapticFeedback.selectionClick();
      setState(() {
        _check = check;
        _stage = _Stage.located;
      });
    } on LocationFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _stage = _Stage.failed;
      });
    }
  }

  /// A selfie from the in-app front camera, so managers can see who clocked. Null if the officer closed it.
  Future<String?> _selfie() async {
    if (_app.isSample) return '';
    return SelfieCameraScreen.open(context, title: _isClockOut ? 'Clock-out selfie' : 'Clock-in selfie');
  }

  Future<void> _confirm() async {
    final check = _check!;
    final reason = check.within ? null : _reason.text.trim();
    final selfie = await _selfie();
    if (!mounted) return;
    if (selfie == null) {
      setState(() => _saveError = 'Take a selfie to ${_isClockOut ? 'clock out' : 'clock in'}.');
      return;
    }
    setState(() {
      _stage = _Stage.saving;
      _saveError = null;
    });
    try {
      final photo = selfie.isEmpty ? null : selfie;
      final record = _isClockOut
          ? await _app.clockOut(_open!, check, reason: reason, selfiePath: photo)
          : await _app.clockIn(widget.shift, check, reason: reason, selfiePath: photo);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _saved = record;
        _stage = _Stage.done;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saveError = e is Exception && e.toString().isNotEmpty && !e.toString().startsWith('Exception')
            ? e.toString()
            : 'Could not save your ${_isClockOut ? 'clock-out' : 'clock-in'}. Check your connection and try again.';
        _stage = _Stage.located;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final site = _app.siteOf(widget.shift.siteId);
    final verb = _isClockOut ? 'Clock out' : 'Clock in';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Brand.pagePadding, 0, Brand.pagePadding, 24),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: _stage == _Stage.done
              ? _done(t, site)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(verb, style: AppTheme.display(22)),
                  const SizedBox(height: 2),
                  Text('${site.name} · ${shiftKindLabel(widget.shift.kind)} ${Fmt.range(widget.shift.start, widget.shift.end)}', style: t.bodySmall),
                  const SizedBox(height: 18),
                  Center(
                    child: GeofenceRadar(
                      radiusM: site.radiusM,
                      distanceM: _stage == _Stage.located || _stage == _Stage.saving ? _check?.distanceM : null,
                      bearingDeg: _check?.bearingDeg ?? 0,
                      accuracyM: _check?.fix.accuracyM ?? 0,
                      size: 196,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ...switch (_stage) {
                    _Stage.locating => [_locatingBody(t)],
                    _Stage.failed => _failedBody(t),
                    _Stage.located || _Stage.saving => _locatedBody(t, site),
                    _Stage.done => const <Widget>[],
                  },
                ]),
        ),
      ),
    );
  }

  Widget _locatingBody(TextTheme t) => Column(children: [
        Text('Verifying your location…', style: t.titleMedium),
        const SizedBox(height: 4),
        Text('Hold still for a moment while we get a GPS fix.', style: t.bodySmall),
        const SizedBox(height: 18),
        const LinearProgressIndicator(minHeight: 3),
      ]);

  List<Widget> _failedBody(TextTheme t) {
    final f = _failure!;
    return [
      _Banner(tone: Tone.danger, icon: Icons.location_off_outlined, title: 'Location unavailable', message: f.message),
      const SizedBox(height: 16),
      if (f.openSettings || f.openLocationServices) ...[
        OutlinedButton.icon(
          onPressed: f.openSettings ? _app.location.openAppSettings : _app.location.openLocationSettings,
          icon: const Icon(Icons.settings_outlined),
          label: Text(f.openSettings ? 'Open app settings' : 'Open location settings'),
        ),
        const SizedBox(height: 10),
      ],
      FilledButton.icon(onPressed: _locate, icon: const Icon(Icons.my_location_rounded), label: const Text('Try again')),
    ];
  }

  List<Widget> _locatedBody(TextTheme t, Site site) {
    final check = _check!;
    final now = _app.now;
    final saving = _stage == _Stage.saving;
    final late = !_isClockOut && now.isAfter(widget.shift.start.add(const Duration(minutes: 5)));
    final early = _isClockOut && now.isBefore(widget.shift.end.subtract(const Duration(minutes: 10)));
    final openTasks = _isClockOut ? _app.currentTasks.where((x) => x.status != TaskStatus.done).length : 0;
    final needsReason = !check.within;
    return [
      if (check.within)
        _Banner(
          tone: Tone.success,
          icon: Icons.verified_outlined,
          title: 'You\'re at ${site.name}',
          message: '${Fmt.distance(check.distanceM)} from the site centre · GPS accuracy ±${check.fix.accuracyM.round()} m',
        )
      else
        _Banner(
          tone: Tone.warning,
          icon: Icons.wrong_location_outlined,
          title: '${Fmt.distance(check.distanceM)} from your site',
          message: 'You\'re outside the ${site.radiusM.round()} m site boundary. You can still ${_isClockOut ? 'clock out' : 'clock in'}, '
              'but it will be flagged for your supervisor to review.',
        ),
      const SizedBox(height: 12),
      SLCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          _Line(label: _isClockOut ? 'Clock-out time' : 'Clock-in time', value: Fmt.time(now), strong: true),
          _Line(label: 'Scheduled', value: Fmt.range(widget.shift.start, widget.shift.end)),
          if (_isClockOut) _Line(label: 'Time on duty', value: Fmt.duration(_open!.workedAt(now))),
          if (late) _Line(label: 'Arrival', value: '${Fmt.duration(now.difference(widget.shift.start))} late', tone: Tone.danger),
          if (early) _Line(label: 'Leaving', value: '${Fmt.duration(widget.shift.end.difference(now))} early', tone: Tone.warning),
        ]),
      ),
      if (openTasks > 0) ...[
        const SizedBox(height: 12),
        _Banner(
          tone: Tone.info,
          icon: Icons.checklist_rounded,
          title: '$openTasks duty task${openTasks == 1 ? '' : 's'} still open',
          message: 'Your supervisor will see these as incomplete. You can still clock out.',
        ),
      ],
      if (needsReason) ...[
        const SizedBox(height: 14),
        TextField(
          controller: _reason,
          enabled: !saving,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Reason for your supervisor', hintText: 'e.g. Posted at the client\'s second gate today'),
        ),
      ],
      if (check.fix.simulated) ...[
        const SizedBox(height: 12),
        const SampleNotice('Sample location — this is a simulated GPS fix, not your real position. Change it in Profile › Location source.'),
      ],
      if (_saveError != null) ...[
        const SizedBox(height: 12),
        Text(_saveError!, style: t.bodySmall?.copyWith(color: Brand.red)),
      ],
      const SizedBox(height: 18),
      FilledButton(
        onPressed: saving || (needsReason && _reason.text.trim().length < 5) ? null : _confirm,
        style: FilledButton.styleFrom(backgroundColor: _isClockOut ? Brand.navy : Brand.emerald),
        child: saving
            ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_isClockOut ? Icons.logout_rounded : Icons.login_rounded, size: 22),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    needsReason ? 'Confirm ${_isClockOut ? 'clock-out' : 'clock-in'} (flagged)' : 'Confirm ${_isClockOut ? 'clock-out' : 'clock-in'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
      ),
      const SizedBox(height: 8),
      Text('Your location is sent to CADRE with this ${_isClockOut ? 'clock-out' : 'clock-in'}. With no signal it is saved on your phone and sent later.',
          textAlign: TextAlign.center, style: t.bodySmall),
      const SizedBox(height: 8),
      TextButton.icon(onPressed: saving ? null : _locate, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Check my location again')),
    ];
  }

  Widget _done(TextTheme t, Site site) {
    final record = _saved!;
    final out = record.clockOut;
    final flagged = record.review == ReviewStatus.flagged;
    return Column(children: [
      const SizedBox(height: 8),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(color: flagged ? Brand.amberSoft : Brand.emeraldSoft, shape: BoxShape.circle),
          child: Icon(out == null ? Icons.login_rounded : Icons.logout_rounded, size: 40, color: flagged ? Brand.amberInk : Brand.emerald),
        ),
      ),
      const SizedBox(height: 18),
      Text(out == null ? 'Clocked in at ${Fmt.time(record.clockIn.at)}' : 'Clocked out at ${Fmt.time(out.at)}', style: AppTheme.display(22), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text(
        out == null ? 'You\'re on duty at ${site.name}. Have a safe shift.' : 'You worked ${Fmt.duration(record.workedAt(out.at))} today. Thank you.',
        style: t.bodyMedium?.copyWith(color: Brand.mutedInk),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 14),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        StatusPill(flagged ? 'Flagged for supervisor review' : 'Sent for supervisor approval', tone: flagged ? Tone.warning : Tone.success, dot: true),
      ]),
      const SizedBox(height: 26),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context, record), child: const Text('Done'))),
    ]);
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.tone, required this.icon, required this.title, required this.message});

  final Tone tone;
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(Brand.radius)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: tone.accent, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t.titleSmall?.copyWith(color: tone.foreground)),
            const SizedBox(height: 2),
            Text(message, style: t.bodySmall?.copyWith(color: tone.foreground.withValues(alpha: 0.85))),
          ]),
        ),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.strong = false, this.tone});
  final String label;
  final String value;
  final bool strong;
  final Tone? tone;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: Brand.mutedInk))),
        Text(value, style: strong ? AppTheme.display(18) : t.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: tone?.foreground)),
      ]),
    );
  }
}
