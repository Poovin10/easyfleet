import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DeepLinks.tripIdFromUri', () {
    test('parses the Flutter route path', () {
      expect(
        DeepLinks.tripIdFromUri(
          Uri.parse('https://app.easyfleet.in/trips/trip-42'),
        ),
        'trip-42',
      );
    });

    test('parses the legacy Android App Link path', () {
      expect(
        DeepLinks.tripIdFromUri(
          Uri.parse('https://app.easyfleet.in/trip/trip-42'),
        ),
        'trip-42',
      );
    });

    test('accepts localhost for local verification', () {
      expect(
        DeepLinks.tripIdFromUri(Uri.parse('http://localhost/trips/abc')),
        'abc',
      );
    });

    test('decodes escaped trip ids', () {
      expect(
        DeepLinks.tripIdFromUri(
          Uri.parse('https://app.easyfleet.in/trips/trip%202024'),
        ),
        'trip 2024',
      );
    });

    test('rejects unknown hosts, missing ids and nested paths', () {
      expect(
        DeepLinks.tripIdFromUri(Uri.parse('https://example.com/trips/42')),
        isNull,
      );
      expect(
        DeepLinks.tripIdFromUri(Uri.parse('https://app.easyfleet.in/trips')),
        isNull,
      );
      expect(
        DeepLinks.tripIdFromUri(
          Uri.parse('https://app.easyfleet.in/trips/42/extra'),
        ),
        isNull,
      );
    });
  });
}
