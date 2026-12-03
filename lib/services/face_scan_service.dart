import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../screens/attendance/face_scan_screen.dart';

/// Opens the face scan used to clock in and out.
///
/// Returns null if the officer closed the scan without finishing it.
/// Tests replace this with a fake that returns a scan straight away.
class FaceScanService {
  const FaceScanService({this.findCameras = availableCameras});

  /// Lists the device cameras. Replaced in tests.
  final Future<List<CameraDescription>> Function() findCameras;

  Future<FaceScan?> scan(BuildContext context, {required String title, required bool allowSample}) =>
      Navigator.of(context).push<FaceScan>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => FaceScanScreen(title: title, allowSample: allowSample, findCameras: findCameras)),
      );
}
