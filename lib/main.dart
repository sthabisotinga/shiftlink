import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/sample_repository.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_ZA');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();

  // Swap SampleOfficerRepository for a Firebase-backed OfficerRepository once
  // officer accounts are enabled for the company (see README.md).
  final controller = AppController(repository: SampleOfficerRepository(prefs), prefs: prefs);
  runApp(ShiftLinkOfficerApp(controller: controller));
  controller.bootstrap();
}
