import 'package:easyfleet_driver/src/background/tracking_background.dart';
import 'package:easyfleet_sync/easyfleet_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('tracking reads trip switches from another isolate', () async {
    SharedPreferences.setMockInitialValues({activeTripPreferenceKey: 'A'});
    final writer = await SharedPreferences.getInstance();
    SharedPreferences.resetStatic();
    expect(await TripTrackingBackground.activeTripId(), 'A');
    await writer.setString(activeTripPreferenceKey, 'B');
    expect(await TripTrackingBackground.activeTripId(), 'B');
    await writer.remove(activeTripPreferenceKey);
    expect(await TripTrackingBackground.activeTripId(), isNull);
  });
  group('trip id and status guards', () {
    test('normalizeTripId trims blanks and rejects empty ids', () {
      expect(normalizeTripId('  trip-42  '), 'trip-42');
      expect(normalizeTripId(''), isNull);
      expect(normalizeTripId('   '), isNull);
      expect(normalizeTripId(null), isNull);
    });

    test('only active stages are allowed to capture', () {
      expect(isTrackableTripStatus('ASSIGNED'), isTrue);
      expect(isTrackableTripStatus('IN_TRANSIT'), isTrue);
      expect(isTrackableTripStatus('COMPLETED'), isFalse);
      expect(isTrackableTripStatus('CANCELLED'), isFalse);
      expect(isTrackableTripStatus(null), isFalse);
    });
  });

  group('trackingStartBlocker', () {
    test('requires fine location and an enabled location service', () {
      expect(
        trackingStartBlocker(
          isAndroid: true,
          fineLocationGranted: false,
          locationServiceEnabled: true,
          notificationGranted: true,
        ),
        contains('Fine location'),
      );
      expect(
        trackingStartBlocker(
          isAndroid: true,
          fineLocationGranted: true,
          locationServiceEnabled: false,
          notificationGranted: true,
        ),
        contains('Location services'),
      );
    });

    test('POST_NOTIFICATIONS is mandatory on Android only', () {
      expect(
        trackingStartBlocker(
          isAndroid: true,
          fineLocationGranted: true,
          locationServiceEnabled: true,
          notificationGranted: false,
        ),
        contains('Android 13+'),
      );
      expect(
        trackingStartBlocker(
          isAndroid: false,
          fineLocationGranted: true,
          locationServiceEnabled: true,
          notificationGranted: false,
        ),
        isNull,
      );
    });

    test('all mandatory permissions granted produces no blocker', () {
      expect(
        trackingStartBlocker(
          isAndroid: true,
          fineLocationGranted: true,
          locationServiceEnabled: true,
          notificationGranted: true,
        ),
        isNull,
      );
    });
  });

  group('TripTrackingStatus parsing', () {
    const uuidLike =
        '^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\$';

    test('tracking requires both service running and a persisted trip', () {
      const runningWithTrip = TripTrackingStatus(
        isServiceRunning: true,
        tripId: 'trip-1',
      );
      expect(runningWithTrip.isTracking, isTrue);
      expect(runningWithTrip.stateText, contains('trip-1'));

      const runningWithoutTrip = TripTrackingStatus(isServiceRunning: true);
      expect(runningWithoutTrip.isTracking, isFalse);
      expect(runningWithoutTrip.stateText, contains('no active trip'));

      const storedButStopped = TripTrackingStatus(tripId: 'trip-1');
      expect(storedButStopped.isTracking, isFalse);
      expect(storedButStopped.stateText, contains('not running'));

      const off = TripTrackingStatus();
      expect(off.isTracking, isFalse);
      expect(off.stateText, contains('off'));
    });

    test('stable breadcrumb ids replay identically for the same fix', () {
      final at = DateTime.utc(2026, 11, 29, 10, 30, 15, 123, 456);
      final first = stableBreadcrumbIds(
        tripId: 'trip-1',
        recordedAt: at,
        latitude: 19.07609,
        longitude: 72.877426,
      );
      final replay = stableBreadcrumbIds(
        tripId: 'trip-1',
        recordedAt: at.toLocal(),
        latitude: 19.07609,
        longitude: 72.877426,
      );
      expect(first.breadcrumbId, replay.breadcrumbId);
      expect(first.idempotencyKey, replay.idempotencyKey);
      expect(first.breadcrumbId, matches(RegExp(uuidLike)));
      expect(first.idempotencyKey, matches(RegExp(uuidLike)));
      expect(first.breadcrumbId, isNot(first.idempotencyKey));
    });

    test('different fixes produce different keys', () {
      final at = DateTime.utc(2026, 11, 29, 10, 30, 15);
      final base = stableBreadcrumbIds(
        tripId: 'trip-1',
        recordedAt: at,
        latitude: 19.07609,
        longitude: 72.877426,
      );
      final moved = stableBreadcrumbIds(
        tripId: 'trip-1',
        recordedAt: at,
        latitude: 19.07610,
        longitude: 72.877426,
      );
      final otherTrip = stableBreadcrumbIds(
        tripId: 'trip-2',
        recordedAt: at,
        latitude: 19.07609,
        longitude: 72.877426,
      );
      final later = stableBreadcrumbIds(
        tripId: 'trip-1',
        recordedAt: at.add(const Duration(seconds: 15)),
        latitude: 19.07609,
        longitude: 72.877426,
      );
      expect(moved.breadcrumbId, isNot(base.breadcrumbId));
      expect(otherTrip.breadcrumbId, isNot(base.breadcrumbId));
      expect(later.idempotencyKey, isNot(base.idempotencyKey));
    });
  });
}
