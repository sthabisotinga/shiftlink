import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/firebase_repository.dart';
import 'data/officer_repository.dart';
import 'data/sample_repository.dart';
import 'firebase_setup.dart';
import 'state/app_controller.dart';

/// Run on sample data with --dart-define=SAMPLE=true; CADRE (Firebase) otherwise.
const useSample = bool.fromEnvironment('SAMPLE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_ZA');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();

  // CADRE (Firebase) by default; sample data with --dart-define=SAMPLE=true.
  final OfficerRepository repository;
  if (useSample) {
    repository = SampleOfficerRepository(prefs);
  } else {
    await setUpFirebase();
    repository = FirebaseOfficerRepository(prefs);
  }
  final controller = AppController(repository: repository, prefs: prefs);
  runApp(ShiftLinkOfficerApp(controller: controller));
  controller.bootstrap();
}
