import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'src/background/tracking_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configuration is validated before Supabase is initialized: a missing or
  // invalid dart-define is a build/configuration error, not a runtime default.
  final environment = EnvironmentConfig.instance;
  await Supabase.initialize(
    url: environment.supabaseUrl,
    anonKey: environment.supabaseAnonKey,
  );

  // GPS/FGS startup is best-effort and must never prevent the app from opening.
  try {
    await configureTripTrackingBackgroundService();
  } catch (error, stack) {
    debugPrint('Trip tracking service configuration failed: $error\n$stack');
  }

  try {
    // Resumes only for a persisted trip that is still owned by the signed-in
    // driver, still ASSIGNED/IN_TRANSIT, and has all required permissions.
    await TripTrackingBackground.resumeIfEligible(Supabase.instance.client);
  } catch (error, stack) {
    debugPrint('Trip tracking auto-start skipped: $error\n$stack');
  }

  runApp(const ProviderScope(child: DriverApp()));
}
