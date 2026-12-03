import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../theme/brand.dart';

/// Full-screen front camera with an oval face guide. Pops with the photo's file path,
/// or null if the officer closes it.
class SelfieCameraScreen extends StatefulWidget {
  const SelfieCameraScreen({super.key, required this.title});
  final String title;

  static Future<String?> open(BuildContext context, {required String title}) =>
      Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => SelfieCameraScreen(title: title)));

  @override
  State<SelfieCameraScreen> createState() => _SelfieCameraScreenState();
}

class _SelfieCameraScreenState extends State<SelfieCameraScreen> with WidgetsBindingObserver {
  CameraController? _camera;
  String? _error;
  String? _photo;
  bool _taking = false;
  bool _starting = false;

  // Automatic capture: the photo is taken once one face sits in the oval and stays still.
  // The phone's own face detection: ML Kit on Android, Apple Vision on iPhone (see MainActivity / AppDelegate).
  static const _faces = MethodChannel('cadre/faces');
  bool _detecting = false;
  bool _streaming = false;
  DateTime _lastCheck = DateTime.fromMillisecondsSinceEpoch(0);
  Offset? _lastCentre;
  DateTime? _steadySince;
  double _progress = 0;
  String _hint = 'Position your face in the oval';
  static const _holdFor = Duration(milliseconds: 1100);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The camera is released when the app goes to the background and started again on return.
    final camera = _camera;
    if (state == AppLifecycleState.inactive) {
      _camera = null;
      _streaming = false;
      camera?.dispose();
    } else if (state == AppLifecycleState.resumed && camera == null && _photo == null && !_starting) {
      _start();
    }
  }

  Future<void> _start() async {
    // The camera permission prompt pauses the app; don't start a second camera when it resumes.
    if (_starting) return;
    _starting = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'No camera');
      final front = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cameras.first);
      // Face detection reads the live frames in the format each platform's detector expects.
      final controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _error = null;
      });
      await _watch();
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code.contains('Denied') || e.code.contains('denied')
          ? 'CADRE needs the camera to take your selfie. Allow it in Settings.'
          : 'The camera couldn\'t start.');
    } catch (_) {
      // Anything else (e.g. the app was hot-reloaded without the camera plugin): use the phone's camera instead.
      if (mounted) setState(() => _error = 'The camera couldn\'t start.');
    } finally {
      _starting = false;
    }
  }

  Future<void> _take() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _taking) return;
    setState(() => _taking = true);
    try {
      await _stopWatching();
      final file = await camera.takePicture();
      HapticFeedback.lightImpact();
      final mirrored = await _mirror(file.path);
      if (mounted) setState(() => _photo = mirrored);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Couldn\'t take the photo. Try again.')));
      await _watch();
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  /// Starts reading live frames for the face check. If this phone can't, the shutter button still works.
  Future<void> _watch() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _streaming) return;
    _lastCentre = null;
    _steadySince = null;
    try {
      await camera.startImageStream(_onFrame);
      _streaming = true;
      if (mounted) setState(() => _progress = 0);
    } catch (_) {
      _streaming = false;
    }
  }

  Future<void> _stopWatching() async {
    final camera = _camera;
    if (camera == null || !_streaming) return;
    _streaming = false;
    try {
      await camera.stopImageStream();
    } catch (_) {}
  }

  Future<void> _onFrame(CameraImage frame) async {
    // A few checks a second is plenty, and keeps the phone cool.
    final now = DateTime.now();
    if (_detecting || _taking || _photo != null || frame.planes.isEmpty || now.difference(_lastCheck) < const Duration(milliseconds: 150)) return;
    final camera = _camera;
    if (camera == null) return;
    _detecting = true;
    _lastCheck = now;
    try {
      final plane = frame.planes.first;
      final found = await _faces.invokeListMethod<Map<Object?, Object?>>('detect', {
        'bytes': plane.bytes,
        'width': frame.width,
        'height': frame.height,
        'bytesPerRow': plane.bytesPerRow,
        'rotation': camera.description.sensorOrientation,
      });
      if (!mounted || _photo != null || _taking) return;
      _judge([
        for (final f in found ?? const <Map<Object?, Object?>>[])
          Rect.fromLTWH(
            (f['left'] as num).toDouble(),
            (f['top'] as num).toDouble(),
            (f['width'] as num).toDouble(),
            (f['height'] as num).toDouble(),
          ),
      ]);
    } catch (_) {
      // This phone can't check faces; the shutter button still works.
      await _stopWatching();
    } finally {
      _detecting = false;
    }
  }

  /// Is there one face (boxes from 0 to 1 in the upright picture), centred in the oval, close enough and holding still?
  void _judge(List<Rect> faces) {
    String hint;
    var ready = false;
    if (faces.isEmpty) {
      hint = 'Position your face in the oval';
    } else if (faces.length > 1) {
      hint = 'Only one person in the picture';
    } else {
      final box = faces.first;
      final centre = box.center;
      final size = box.width;
      if (size < 0.28) {
        hint = 'Move closer';
      } else if (size > 0.85) {
        hint = 'Move back a little';
      } else if ((centre.dx - 0.5).abs() > 0.16 || (centre.dy - 0.46).abs() > 0.18) {
        hint = 'Centre your face in the oval';
      } else {
        final moved = _lastCentre == null ? 1.0 : (centre - _lastCentre!).distance;
        _lastCentre = centre;
        if (moved > 0.035) {
          _steadySince = null;
          hint = 'Hold still';
        } else {
          _steadySince ??= DateTime.now();
          hint = 'Hold still…';
          ready = true;
        }
      }
    }
    if (!ready) {
      _steadySince = null;
      if (faces.length != 1) _lastCentre = null;
    }
    final held = _steadySince == null ? Duration.zero : DateTime.now().difference(_steadySince!);
    final progress = (held.inMilliseconds / _holdFor.inMilliseconds).clamp(0.0, 1.0);
    setState(() {
      _hint = hint;
      _progress = progress;
    });
    if (progress >= 1) _take();
  }

  /// Flips the photo left-to-right so it matches what the officer saw, like a normal selfie.
  /// If flipping fails, the original photo is used.
  static Future<String> _mirror(String path) async {
    try {
      final codec = await ui.instantiateImageCodec(await File(path).readAsBytes(), targetWidth: 640);
      final image = (await codec.getNextFrame()).image;
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..translate(image.width.toDouble(), 0)
        ..scale(-1, 1)
        ..drawImage(image, Offset.zero, Paint());
      final flipped = await recorder.endRecording().toImage(image.width, image.height);
      final png = await flipped.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) return path;
      final out = File('${path}_selfie.png');
      await out.writeAsBytes(png.buffer.asUint8List());
      return out.path;
    } catch (_) {
      return path;
    }
  }

  /// If the in-app camera can't start, the phone's own camera still works.
  Future<void> _useSystemCamera() async {
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, preferredCameraDevice: CameraDevice.front, maxWidth: 720, imageQuality: 70);
    if (photo != null && mounted) Navigator.pop(context, photo.path);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final camera = _camera;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
        title: Text(widget.title),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 40),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: Colors.white)),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                          onPressed: _useSystemCamera,
                          child: const Text('Use the phone\'s camera'),
                        ),
                      ]),
                    ),
                  )
                : _photo != null
                    ? _Framed(child: Image.file(File(_photo!), fit: BoxFit.cover))
                    : camera == null || !camera.value.isInitialized
                        ? const Center(child: CircularProgressIndicator(color: Colors.white))
                        : _Framed(progress: _progress, child: _Preview(camera)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(children: [
              Text(
                _photo == null ? _hint : 'Is your face clear?',
                style: t.titleMedium?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 16),
              if (_photo == null)
                Semantics(
                  button: true,
                  label: 'Take photo',
                  child: GestureDetector(
                    onTap: _error == null ? _take : null,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                      padding: const EdgeInsets.all(5),
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, color: _taking ? Colors.white54 : Colors.white),
                      ),
                    ),
                  ),
                )
              else
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                      onPressed: () {
                        setState(() {
                          _photo = null;
                          _progress = 0;
                          _hint = 'Position your face in the oval';
                        });
                        _watch();
                      },
                      child: const Text('Retake'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Brand.navy),
                      onPressed: () => Navigator.pop(context, _photo),
                      child: const Text('Use photo'),
                    ),
                  ),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The live front camera, filling its box without stretching.
class _Preview extends StatelessWidget {
  const _Preview(this.camera);
  final CameraController camera;

  @override
  Widget build(BuildContext context) {
    final size = camera.value.previewSize;
    if (size == null) return CameraPreview(camera);
    // previewSize is reported landscape; the phone is held upright.
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(width: size.height, height: size.width, child: CameraPreview(camera)),
    );
  }
}

/// Clips the picture to the screen area and darkens everything outside the face oval.
class _Framed extends StatelessWidget {
  const _Framed({required this.child, this.progress = 0});
  final Widget child;

  /// How far through holding still the officer is (0 to 1), drawn around the oval.
  final double progress;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          child,
          IgnorePointer(child: CustomPaint(painter: _OvalMask(progress))),
        ]),
      );
}

class _OvalMask extends CustomPainter {
  const _OvalMask(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.68;
    final h = w * 1.3;
    final oval = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.46), width: w, height: h.clamp(0, size.height * 0.85));
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(oval);
    canvas.drawPath(mask, Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawOval(oval, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white);
    // Fills around the oval while the officer holds still; the photo is taken when it's full.
    if (progress > 0) {
      canvas.drawArc(
        oval.inflate(6),
        -1.5708,
        6.2832 * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..color = Brand.emeraldBright,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OvalMask oldDelegate) => oldDelegate.progress != progress;
}
