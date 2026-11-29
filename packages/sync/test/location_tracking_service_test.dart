import 'package:easyfleet_sync/easyfleet_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('trip status guard', () {
    test('only ASSIGNED and IN_TRANSIT are trackable', () {
      expect(isTrackableTripStatus('ASSIGNED'), isTrue);
      expect(isTrackableTripStatus('IN_TRANSIT'), isTrue);
      expect(isTrackableTripStatus('CLOSURE_PENDING'), isFalse);
      expect(isTrackableTripStatus('COMPLETED'), isFalse);
      expect(isTrackableTripStatus('CANCELLED'), isFalse);
      expect(isTrackableTripStatus(null), isFalse);
    });
  });

  group('locationTrackingServiceProvider lifecycle', () {
    test(
      'creates an idle service and disposes without an active stream',
      () async {
        final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
        addTearDown(db.close);
        final repository = OutboxRepository(db);
        final container = ProviderContainer(
          overrides: [
            outboxRepositoryProvider.overrideWith((ref) async => repository),
          ],
        );
        addTearDown(container.dispose);

        final service = await container.read(
          locationTrackingServiceProvider.future,
        );
        expect(service.isTracking, isFalse);
        expect(service.activeTripId, isNull);

        // No device/geolocator channel is available in a unit test, so start()
        // cannot be exercised here; dispose must still be safe with no stream.
        await service.stop();
        expect(service.isTracking, isFalse);
        container.dispose();
        expect(service.isTracking, isFalse);
      },
    );
  });
}
