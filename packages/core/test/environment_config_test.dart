// Import the config directly so this test does not compile unrelated UI/theme
// code while other workstreams are editing it.
import 'package:easyfleet_core/src/config/environment_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EnvironmentConfig fail-closed validation', () {
    test('forTest constructs a valid config without dart-defines', () {
      final config = EnvironmentConfig.forTest(
        flavor: AppFlavor.prod,
        supabaseUrl: 'https://project.supabase.co',
        supabaseAnonKey: 'anon-key-for-tests',
        storageBucket: 'easyfleet-private-documents',
        deepLinkHost: 'app.easyfleet.in',
        playStoreUrl: 'https://play.google.com/store/apps/details?id=com.x',
      );

      expect(config.flavor, AppFlavor.prod);
      expect(config.isProduction, isTrue);
      expect(config.supabaseUrl, 'https://project.supabase.co');
      expect(config.storageBucket, 'easyfleet-private-documents');
      expect(config.deepLinkHost, 'app.easyfleet.in');
      expect(
        config.playStoreUrl,
        'https://play.google.com/store/apps/details?id=com.x',
      );
      // Never leak the key into logs/UI.
      expect(config.toString(), isNot(contains('anon-key-for-tests')));
    });

    test('play store URL falls back to a safe Play Store listing', () {
      final config = EnvironmentConfig.forTest();
      expect(config.playStoreUrl, contains('https://play.google.com/store/'));
    });

    test('flavor names are strict', () {
      expect(AppFlavorX.fromName('dev'), AppFlavor.dev);
      expect(AppFlavorX.fromName('STAGING'), AppFlavor.staging);
      expect(AppFlavorX.fromName('production'), isNull);
      expect(AppFlavorX.fromName(''), isNull);
    });

    test('rejects non-https or missing Supabase URL', () {
      expect(
        () => EnvironmentConfig.forTest(supabaseUrl: ''),
        throwsFormatException,
      );
      expect(
        () => EnvironmentConfig.forTest(supabaseUrl: 'http://insecure.test'),
        throwsFormatException,
      );
      expect(
        () => EnvironmentConfig.forTest(supabaseUrl: 'supabase.co'),
        throwsFormatException,
      );
    });

    test('rejects empty anon key', () {
      expect(
        () => EnvironmentConfig.forTest(supabaseAnonKey: '   '),
        throwsFormatException,
      );
    });

    test('rejects unsafe storage bucket names', () {
      expect(
        () => EnvironmentConfig.forTest(storageBucket: ''),
        throwsFormatException,
      );
      expect(
        () => EnvironmentConfig.forTest(storageBucket: '../secrets'),
        throwsFormatException,
      );
    });

    test('rejects invalid deep link hosts', () {
      for (final host in [
        '',
        'app.easyfleet.in/evil',
        'user@app.easyfleet.in',
      ]) {
        expect(
          () => EnvironmentConfig.forTest(deepLinkHost: host),
          throwsFormatException,
        );
      }
    });

    test('rejects a Play Store URL on another host', () {
      expect(
        () => EnvironmentConfig.forTest(
          playStoreUrl: 'https://evil.example.com/app',
        ),
        throwsFormatException,
      );
    });
  });
}
