import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';

/// Live face scan with the front camera.
///
/// The phone checks that one real face is in the oval and blinks (so a
/// printed photo or a picture on another screen does not pass), then takes a
/// photo. Matching that photo to the officer happens on the backend and in
/// supervisor review, not here.
class FaceScanScreen extends StatefulWidget {
  const FaceScanScreen({super.key, required this.title, required this.allowSample, this.findCameras = availableCameras});

  final String title;

  /// Lists the device cameras. Replaced in tests.
  final Future<List<CameraDescription>> Function() findCameras;

  /// Sample mode: offer a clearly labelled sample scan when the device has no
  /// front camera (for example the iOS Simulator).
  final bool allowSample;

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

enum _Status { starting, noCamera, denied, failed, scanning, capturing }

class _FaceScanScreenState extends State<FaceScanScreen> with WidgetsBindingObserver {
  _Status _status = _Status.starting;
  CameraController? _camera;
  final _detector = FaceDetector(
    options: FaceDetectorOptions(enableClassification: true, performanceMode: FaceDetectorMode.fast, minFaceSize: 0.2),
  );

  bool _busy = false;
  bool _faceOk = false;
  bool _sawOpen = false;
  bool _sawClosed = false;
  String _hint = 'Fit your face inside the oval';
  DateTime _startedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopCamera();
    _detector.close().catchError((_) {});
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _stopCamera();
    } else if (state == AppLifecycleState.resumed && _camera == null && _status == _Status.scanning) {
      _start();
    }
  }

  Future<void> _stopCamera() async {
    final c = _camera;
    _camera = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _status = _Status.starting;
      _faceOk = _sawOpen = _sawClosed = false;
      _hint = 'Fit your face inside the oval';
    });
    try {
      final cameras = await widget.findCameras();
      final front = cameras.where((c) => c.lensDirection == CameraLensDirection.front).firstOrNull;
      if (front == null) {
        if (mounted) setState(() => _status = _Status.noCamera);
        return;
      }
      final c = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      _camera = c;
      _startedAt = DateTime.now();
      await c.startImageStream((image) => _onFrame(image, front));
      setState(() => _status = _Status.scanning);
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.contains('AccessDenied') || e.code.contains('Restricted');
      setState(() => _status = denied ? _Status.denied : _Status.failed);
    } catch (_) {
      // No camera plugin on this platform (for example in tests) counts as no camera.
      if (mounted) setState(() => _status = _Status.noCamera);
    }
  }

  InputImage? _toInputImage(CameraImage image, CameraDescription camera) {
    final rotation = InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (rotation == null || format == null || image.planes.length != 1) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _onFrame(CameraImage image, CameraDescription camera) async {
    if (_busy || _status != _Status.scanning) return;
    _busy = true;
    try {
      final input = _toInputImage(image, camera);
      if (input == null) return;
      final faces = await _detector.processImage(input);
      if (!mounted || _status != _Status.scanning) return;
      final upright = camera.sensorOrientation % 180 != 0;
      final w = (upright ? image.height : image.width).toDouble();
      final h = (upright ? image.width : image.height).toDouble();
      _evaluate(faces, w, h);
    } catch (e) {
      debugPrint('face detection failed: $e');
    } finally {
      _busy = false;
    }
  }

  void _evaluate(List<Face> faces, double w, double h) {
    String hint;
    var ok = false;
    if (faces.isEmpty) {
      hint = 'Fit your face inside the oval';
    } else if (faces.length > 1) {
      hint = 'Only you should be in the picture';
    } else {
      final f = faces.first;
      final box = f.boundingBox;
      final cx = box.center.dx / w, cy = box.center.dy / h;
      if (box.width / w < 0.3) {
        hint = 'Move a little closer';
      } else if (box.width / w > 0.85) {
        hint = 'Move a little further away';
      } else if (cx < 0.3 || cx > 0.7 || cy < 0.25 || cy > 0.75) {
        hint = 'Centre your face in the oval';
      } else if ((f.headEulerAngleY ?? 0).abs() > 15 || (f.headEulerAngleZ ?? 0).abs() > 15) {
        hint = 'Look straight at the camera';
      } else {
        ok = true;
        final l = f.leftEyeOpenProbability, r = f.rightEyeOpenProbability;
        if (l != null && r != null) {
          if (l > 0.7 && r > 0.7) {
            if (_sawClosed) {
              _capture();
              return;
            }
            _sawOpen = true;
          } else if (l < 0.3 && r < 0.3 && _sawOpen) {
            _sawClosed = true;
          }
        }
        final slow = DateTime.now().difference(_startedAt) > const Duration(seconds: 12);
        hint = slow ? 'Blink slowly, keeping your eyes on the screen' : 'Now blink';
      }
    }
    if (hint != _hint || ok != _faceOk) {
      setState(() {
        _hint = hint;
        _faceOk = ok;
      });
    }
  }

  Future<void> _capture() async {
    final c = _camera;
    if (c == null) return;
    setState(() {
      _status = _Status.capturing;
      _hint = 'Got it';
    });
    HapticFeedback.mediumImpact();
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      final shot = await c.takePicture();
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/face-scans');
      await dir.create(recursive: true);
      final target = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
      await File(shot.path).copy(target);
      if (!mounted) return;
      Navigator.pop(context, FaceScan(capturedAt: AppScope.read(context).now, photoPath: target, livenessPassed: true, simulated: false));
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = _Status.failed);
    }
  }

  void _useSample() {
    Navigator.pop(context, FaceScan(capturedAt: AppScope.read(context).now, livenessPassed: false, simulated: true));
  }

  @override
  Widget build(BuildContext context) {
    final c = _camera;
    final live = (_status == _Status.scanning || _status == _Status.capturing) && c != null && c.value.isInitialized;
    final ringColor = _status == _Status.capturing ? Brand.emeraldBright : (_faceOk ? Brand.emeraldBright : Colors.white);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Brand.navyDeep,
        body: Stack(fit: StackFit.expand, children: [
          if (live)
            ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(width: c.value.previewSize!.height, height: c.value.previewSize!.width, child: CameraPreview(c)),
              ),
            ),
          CustomPaint(painter: _OvalMask(ring: ringColor, dim: live ? 0.62 : 1)),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Row(children: [
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  Expanded(child: Text(widget.title, textAlign: TextAlign.center, style: AppTheme.display(17, color: Colors.white))),
                  const SizedBox(width: 48),
                ]),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                child: _footer(context),
              ),
            ]),
          ),
          if (!live && (_status == _Status.starting || _status == _Status.noCamera))
            const Align(alignment: Alignment(0, -0.16), child: Icon(Icons.face_retouching_natural_rounded, size: 96, color: Colors.white24)),
        ]),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final white = t.bodyMedium?.copyWith(color: Brand.onNavyMuted, height: 1.35);
    Widget big(String s) => Text(s, textAlign: TextAlign.center, style: AppTheme.display(22, color: Colors.white));
    switch (_status) {
      case _Status.starting:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          big('Starting camera…'),
          const SizedBox(height: 16),
          const SizedBox.square(dimension: 26, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white)),
        ]);
      case _Status.scanning:
      case _Status.capturing:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          big(_hint),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _Step(label: 'Face in oval', done: _faceOk || _status == _Status.capturing),
            const SizedBox(width: 18),
            _Step(label: 'Blink', done: _status == _Status.capturing),
          ]),
          const SizedBox(height: 12),
          Text('Your photo is attached to your attendance so it can be checked.', textAlign: TextAlign.center, style: white?.copyWith(fontSize: 12.5)),
        ]);
      case _Status.noCamera:
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          big('No front camera'),
          const SizedBox(height: 8),
          Text(
            widget.allowSample
                ? 'This device has no front camera. In sample mode you can continue with a sample scan. It is not a real face check and is marked as a sample.'
                : 'Face scan needs a front camera. Ask your supervisor to record your attendance.',
            textAlign: TextAlign.center,
            style: white,
          ),
          const SizedBox(height: 20),
          if (widget.allowSample)
            FilledButton.icon(
              onPressed: _useSample,
              style: FilledButton.styleFrom(backgroundColor: Brand.emeraldBright),
              icon: const Icon(Icons.face_rounded),
              label: const Text('Use sample scan'),
            )
          else
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ]);
      case _Status.denied:
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          big('Camera access is off'),
          const SizedBox(height: 8),
          Text('Allow ShiftLink to use the camera in your phone settings, then try again.', textAlign: TextAlign.center, style: white),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () async {
              await Geolocator.openAppSettings();
              if (mounted) _start();
            },
            style: FilledButton.styleFrom(backgroundColor: Brand.emeraldBright),
            icon: const Icon(Icons.settings_outlined),
            label: const Text('Open settings'),
          ),
        ]);
      case _Status.failed:
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          big('The scan didn\'t work'),
          const SizedBox(height: 8),
          Text('Make sure your face is well lit and try again.', textAlign: TextAlign.center, style: white),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () async {
              await _stopCamera();
              _start();
            },
            style: FilledButton.styleFrom(backgroundColor: Brand.emeraldBright),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ]);
    }
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.done});
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? Brand.emeraldBright : Colors.transparent,
            border: Border.all(color: done ? Brand.emeraldBright : Colors.white54, width: 1.6),
          ),
          child: done ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
        ),
        const SizedBox(width: 7),
        Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white)),
      ]);
}

/// Darkens everything outside a face-shaped oval and draws its ring.
class _OvalMask extends CustomPainter {
  const _OvalMask({required this.ring, required this.dim});
  final Color ring;
  final double dim;

  static Rect ovalFor(Size size) {
    final w = size.width * 0.68;
    final h = w * 1.3;
    return Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.42), width: w, height: h);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final oval = ovalFor(size);
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(oval);
    canvas.drawPath(mask, Paint()..color = Brand.navyDeep.withValues(alpha: dim));
    canvas.drawOval(oval, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = ring);
  }

  @override
  bool shouldRepaint(_OvalMask old) => old.ring != ring || old.dim != dim;
}
