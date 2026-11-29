import 'package:easyfleet_auth/easyfleet_auth.dart';
import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_transporter/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

/// Device-level smoke test for the transporter app.
///
/// This test only runs against a connected device or emulator. It requires the
/// publishable Supabase key at build time; no key is baked into the source:
///
///   flutter test integration_test/app_test.dart -d DEVICE_ID \
///     --dart-define=SUPABASE_ANON_KEY=PUBLISHABLE_KEY
///
/// Use a fresh signed-out profile: an existing session redirects to /home
/// instead of the login screen. Device/emulator execution is still required —
/// the local verify.sh gate only type-checks this file.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late final EnvironmentConfig environment;

  setUpAll(() {
    environment = EnvironmentConfig.instance;
    const runCommand =
        'flutter test integration_test/app_test.dart -d <device-id> '
        "--dart-define=SUPABASE_ANON_KEY='<publishable-key>'";
    expect(
      environment.supabaseAnonKey.isNotEmpty,
      isTrue,
      reason: 'SUPABASE_ANON_KEY dart-define is required. Run: $runCommand',
    );
    expect(
      environment.supabaseUrl.isNotEmpty,
      isTrue,
      reason: 'SUPABASE_URL must resolve from dart-define or build config.',
    );
    expect(
      environment.deepLinkHost.isNotEmpty,
      isTrue,
      reason: 'DEEP_LINK_HOST must resolve for App Link verification.',
    );
  });

  testWidgets('trip deep links parse both supported path shapes', (
    tester,
  ) async {
    // https://app.easyfleet.in/trip/:id — the App Link parsed by DeepLinks.
    final link = Uri.parse('https://${environment.deepLinkHost}/trip/trip-42');
    expect(DeepLinks.tripIdFromUri(link), 'trip-42');
    expect(
      DeepLinks.tripIdFromUri(
        Uri.parse('https://${environment.deepLinkHost}/trip/trip%2D42'),
      ),
      'trip-42',
      reason: 'Percent-encoded ids must be decoded once.',
    );
    expect(
      DeepLinks.tripIdFromUri(Uri.parse('https://example.com/trip/trip-42')),
      isNull,
      reason: 'Unrecognised hosts must not open trip links.',
    );

    // /trips/:tripId — the in-app go_router detail route used by this app.
    expect(AppRoutes.tripDetail, '/trips/:tripId');
    final tripRoute = GoRoute(
      path: AppRoutes.tripDetail,
      builder: (context, state) => const SizedBox.shrink(),
    );
    final match = tripRoute.matchPatternAsPrefix('trips/trip-42');
    expect(match, isNotNull);
    expect(tripRoute.extractPathParams(match!), {'tripId': 'trip-42'});
  });

  testWidgets('transporter app launches to the login screen', (tester) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(seconds: 10));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('EasyFleet Transporter'), findsWidgets);

    // Basic login-screen semantics: identity fields, obscured password and a
    // signed-in action. Do not submit — that would use a real account.
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Email'), findsWidgets);
    expect(find.text('Password'), findsWidgets);
    final passwordField = find.byType(TextFormField).at(1);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: passwordField,
              matching: find.byType(TextField),
            ),
          )
          .obscureText,
      isTrue,
    );
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(
      find.widgetWithText(TextButton, "Don't have an account? Sign up"),
      findsOneWidget,
    );
  });
}
