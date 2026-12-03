import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'firebase_setup.dart';
import 'state/site_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await setUpFirebase();
  final prefs = await SharedPreferences.getInstance();
  final controller = SiteController(prefs);
  runApp(ShiftLinkApp(controller: controller));
  await controller.start();
}
