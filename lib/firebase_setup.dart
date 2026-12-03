import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// CADRE's Firebase project (shiftlink-f0380). The values are public client settings, not
/// secrets. Replace [_options] with `DefaultFirebaseOptions.currentPlatform` after running
/// `flutterfire configure` (it registers the Android app and gives it its own app id).
const _options = FirebaseOptions(
  apiKey: String.fromEnvironment('FIREBASE_API_KEY', defaultValue: 'AIzaSyC1MIsT5JcCsCO-soPEWVWfZwZoaCp6g5o'),
  appId: String.fromEnvironment('FIREBASE_APP_ID', defaultValue: '1:367465987321:web:8660229730572ebfff7628'),
  messagingSenderId: '367465987321',
  projectId: 'shiftlink-f0380',
  databaseURL: 'https://shiftlink-f0380-default-rtdb.firebaseio.com',
  storageBucket: 'shiftlink-f0380.firebasestorage.app',
);

/// Local testing against `firebase emulators:start`: `--dart-define=USE_EMULATORS=true`
/// (the Android emulator reaches the computer at 10.0.2.2).
const useEmulators = bool.fromEnvironment('USE_EMULATORS');
const emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: '10.0.2.2');

Future<void> setUpFirebase() async {
  await Firebase.initializeApp(options: _options);
  final db = FirebaseDatabase.instance;
  if (useEmulators) {
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    db.useDatabaseEmulator(emulatorHost, 9000);
  }
  // Scans are written straight away and kept on the phone until they reach CADRE, even if the
  // app is closed in between, in the order they were made.
  if (!kIsWeb) db.setPersistenceEnabled(true);
}
