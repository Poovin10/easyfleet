import 'dart:async';
import 'dart:convert';

import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:easyfleet_network/easyfleet_network.dart';
import 'package:easyfleet_sync/easyfleet_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Key used by both isolates to remember the trip being tracked.
const activeTripPreferenceKey = 'easyfleet.active_trip_id';

/// Real Android notification channel used by the foreground service. It must
/// be created before `FlutterBackgroundService.configure()` in the main
/// isolate, and again in the service isolate, so the FGS notification has a
/// channel on every process start.
const trackingNotificationChannelId = 'easyfleet_tracking';
const trackingNotificationId = 112234;
const trackingNotificationTitle = 'EasyFleet trip tracking';
const Duration trackingTickInterval = Duration(seconds: 15);

/// Initializes local notifications and creates the tracking channel.
///
/// Must run before configuring/starting the foreground service. It is safe to
/// call more than once: Android channel creation is idempotent.
Future<void> initializeTrackingNotifications() async {
  // The FGS/notification channel is Android-only. iOS has no background GPS
  // capture path, so avoid initializing a platform plugin there.
  if (defaultTargetPlatform != TargetPlatform.android) return;
  final notifications = FlutterLocalNotificationsPlugin();
  await notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
  const channel = AndroidNotificationChannel(
    trackingNotificationChannelId,
    'Trip tracking',
    description: 'Persistent notification for active trip GPS capture',
    importance: Importance.low,
    playSound: false,
    enableVibration: false,
  );
  await notifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);
}

/// Permissions required to start tracking. Android 11+ background location is
/// advisory: foreground tracking can start without it, but capture may be
/// throttled once the app is backgrounded.
class TrackingPermissionSnapshot {
  const TrackingPermissionSnapshot({
    required this.fineLocationGranted,
    required this.locationServiceEnabled,
    required this.notificationGranted,
    required this.backgroundLocationGranted,
  });

  final bool fineLocationGranted;
  final bool locationServiceEnabled;
  final bool notificationGranted;
  final bool backgroundLocationGranted;
}

/// Pure guard used by startup, the UI and the tests. While-in-use (fine)
/// location and the device location switch are mandatory. POST_NOTIFICATIONS
/// is mandatory on Android 13+ so the FGS notification can be displayed.
String? trackingStartBlocker({
  required bool isAndroid,
  required bool fineLocationGranted,
  required bool locationServiceEnabled,
  required bool notificationGranted,
}) {
  if (!fineLocationGranted) {
    return 'Fine location permission is required for trip tracking.';
  }
  if (!locationServiceEnabled) {
    return 'Location services are disabled on this device.';
  }
  if (isAndroid && !notificationGranted) {
    return 'Notification permission is required on Android 13+ to show the '
        'trip tracking foreground service. Enable it in app settings.';
  }
  return null;
}

/// Reads the permissions needed for tracking. When [prompt] is true, missing
/// permissions are requested; startup resume uses false so it never shows a
/// permission dialog before the user has reached the UI.
Future<TrackingPermissionSnapshot> _trackingPermissions({
  required bool prompt,
}) async {
  final isAndroid = defaultTargetPlatform == TargetPlatform.android;

  var notificationGranted = !isAndroid;
  if (isAndroid) {
    var status = await Permission.notification.status;
    if (prompt && !status.isGranted) {
      status = await Permission.notification.request();
    }
    notificationGranted = status.isGranted;
  }

  var fineLocationGranted = (await Permission.location.status).isGranted;
  if (prompt && !fineLocationGranted) {
    fineLocationGranted = (await Permission.location.request()).isGranted;
  }
  final locationServiceEnabled = await Geolocator.isLocationServiceEnabled();

  // Android 11+/API 30+ requires ACCESS_BACKGROUND_LOCATION for reliable
  // capture while the app is not visible. Request it after while-in-use
  // permission, but do not block foreground tracking when the user declines.
  var backgroundLocationGranted = false;
  if (isAndroid) {
    var background = await Permission.locationAlways.status;
    if (prompt && !background.isGranted) {
      background = await Permission.locationAlways.request();
    }
    backgroundLocationGranted = background.isGranted;
  }

  final blocker = trackingStartBlocker(
    isAndroid: isAndroid,
    fineLocationGranted: fineLocationGranted,
    locationServiceEnabled: locationServiceEnabled,
    notificationGranted: notificationGranted,
  );
  if (blocker != null) throw StateError(blocker);

  return TrackingPermissionSnapshot(
    fineLocationGranted: fineLocationGranted,
    locationServiceEnabled: locationServiceEnabled,
    notificationGranted: notificationGranted,
    backgroundLocationGranted: backgroundLocationGranted,
  );
}

/// Requests and verifies the permissions needed before an explicit user start.
/// Throws a clear [StateError] when a mandatory permission is denied.
Future<TrackingPermissionSnapshot> ensureTrackingPermissions() =>
    _trackingPermissions(prompt: true);

/// Checks already-granted permissions without prompting. Used at startup.
Future<TrackingPermissionSnapshot> checkTrackingPermissions() =>
    _trackingPermissions(prompt: false);

/// Configures the Android foreground service once, at app startup. The
/// notification channel is created first so configure() can reference it.
Future<void> configureTripTrackingBackgroundService() async {
  await initializeTrackingNotifications();
  final service = FlutterBackgroundService();
  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: driverTrackingBackgroundEntry,
      autoStart: false,
      autoStartOnBoot: false,
      isForegroundMode: true,
      notificationChannelId: trackingNotificationChannelId,
      initialNotificationTitle: trackingNotificationTitle,
      initialNotificationContent: 'Preparing GPS tracking…',
      foregroundServiceNotificationId: trackingNotificationId,
      foregroundServiceTypes: const [AndroidForegroundType.location],
    ),
    iosConfiguration: IosConfiguration(autoStart: false),
  );
}

/// Trims a persisted/selected trip id; blank ids are never tracked.
String? normalizeTripId(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Snapshot of the real foreground-service state plus the persisted trip id.
/// Both values are read fresh so the UI cannot diverge from the service.
class TripTrackingStatus {
  const TripTrackingStatus({this.isServiceRunning = false, this.tripId});

  final bool isServiceRunning;
  final String? tripId;

  bool get isTracking => isServiceRunning && tripId != null;

  String get stateText {
    if (isTracking) return 'Tracking trip $tripId in the foreground service.';
    if (isServiceRunning) {
      return 'Tracking service is running but no active trip is recorded.';
    }
    if (tripId != null) {
      return 'A trip is stored but the tracking service is not running.';
    }
    return 'Tracking is off.';
  }
}

/// Periodically re-reads the plugin and SharedPreferences. Riverpod cancels
/// the periodic stream when the last listener goes away.
final tripTrackingStatusProvider = StreamProvider<TripTrackingStatus>((
  ref,
) async* {
  Future<TripTrackingStatus> read() async {
    try {
      return await TripTrackingBackground.readStatus();
    } catch (error) {
      debugPrint('Trip tracking status read failed: $error');
      return const TripTrackingStatus();
    }
  }

  yield await read();
  await for (final _ in Stream<void>.periodic(const Duration(seconds: 2))) {
    yield await read();
  }
});

/// Main-isolate helper used by the tracking screen and lifecycle hooks.
class TripTrackingBackground {
  static final FlutterBackgroundService _service = FlutterBackgroundService();

  static Future<bool> isRunning() => _service.isRunning();

  static Future<String?> activeTripId() async {
    final prefs = await SharedPreferences.getInstance();
    // Service and UI isolates have separate shared_preferences caches.
    await prefs.reload();
    return normalizeTripId(prefs.getString(activeTripPreferenceKey));
  }

  static Future<void> clearActiveTrip() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(activeTripPreferenceKey);
  }

  static Future<TripTrackingStatus> readStatus() async {
    final running = await _service.isRunning();
    final tripId = await activeTripId();
    return TripTrackingStatus(isServiceRunning: running, tripId: tripId);
  }

  /// Validates the trip id, permissions, signed-in user and live trip status
  /// BEFORE persisting the id or starting the foreground service.
  static Future<void> start(
    String tripId, {
    SupabaseClient? client,
    bool promptForPermissions = true,
  }) async {
    final id = normalizeTripId(tripId);
    if (id == null) {
      throw StateError('Select a valid trip before starting tracking');
    }
    final resolvedClient = client ?? Supabase.instance.client;
    if (resolvedClient.auth.currentUser == null) {
      throw StateError('Sign in before starting trip tracking');
    }
    if (promptForPermissions) {
      await ensureTrackingPermissions();
    } else {
      await checkTrackingPermissions();
    }

    final trips = await FleetService(resolvedClient).myDriverTrips();
    FleetTrip? match;
    for (final candidate in trips) {
      if (candidate.id == id) {
        match = candidate;
        break;
      }
    }
    if (match == null || !isTrackableTripStatus(match.status)) {
      await clearActiveTrip();
      throw StateError(
        'Trip $id is no longer active or is not assigned to this driver',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(activeTripPreferenceKey, id);
    if (!await _service.isRunning()) await _service.startService();
  }

  /// Stops the service and only then clears the persisted trip id.
  static Future<void> stop() async {
    if (await _service.isRunning()) {
      // `invoke` is fire-and-forget in flutter_background_service; dispatch it
      // before removing the id so the isolate never sees a stale/blank trip.
      final dispatched = Completer<void>();
      scheduleMicrotask(() {
        try {
          _service.invoke('stopService');
        } catch (error) {
          debugPrint('Trip tracking stop invocation failed: $error');
        } finally {
          if (!dispatched.isCompleted) dispatched.complete();
        }
      });
      await dispatched.future;
    }
    await clearActiveTrip();
  }

  /// Lifecycle hook: stops only when the persisted trip matches [tripId].
  static Future<void> stopForTrip(String tripId) async {
    final id = normalizeTripId(tripId);
    if (id == null) return;
    final active = await activeTripId();
    if (active == id) await stop();
  }

  /// Startup resume: never throws. Clears stale ids and skips when signed out,
  /// unauthorised or offline; a GPS/FGS failure must not abort runApp().
  static Future<void> resumeIfEligible(SupabaseClient client) async {
    final tripId = await activeTripId();
    if (tripId == null) return;
    if (client.auth.currentUser == null) {
      await clearActiveTrip();
      return;
    }
    try {
      await start(tripId, client: client, promptForPermissions: false);
    } catch (error) {
      debugPrint('Skipping trip tracking auto-start: $error');
    }
  }
}

/// Stable, UUID-shaped ids derived from the same GPS fix. Replaying a fix
/// (process restart, retried tick, duplicated queue row) yields identical
/// ids, so both the local outbox and the server RPC remain idempotent.
class StableBreadcrumbIds {
  const StableBreadcrumbIds({
    required this.breadcrumbId,
    required this.idempotencyKey,
  });

  final String breadcrumbId;
  final String idempotencyKey;
}

@visibleForTesting
StableBreadcrumbIds stableBreadcrumbIds({
  required String tripId,
  required DateTime recordedAt,
  required double latitude,
  required double longitude,
}) {
  final core = [
    tripId,
    recordedAt.toUtc().microsecondsSinceEpoch,
    latitude.toStringAsFixed(6),
    longitude.toStringAsFixed(6),
  ].join('|');
  return StableBreadcrumbIds(
    breadcrumbId: _deterministicUuid('breadcrumb:$core'),
    idempotencyKey: _deterministicUuid('idempotency:$core'),
  );
}

String _deterministicUuid(String input) {
  final bytes = utf8.encode(input);
  final first = _fnv1a64(bytes);
  final second = _fnv1a64(bytes.reversed.toList());
  // Dart's 64-bit ints cannot represent values >= 2^63, so `toUnsigned(64)`
  // still prints a leading '-'. Build the hex from two explicit 32-bit words.
  final hex =
      '${_hex32(first >>> 32)}${_hex32(first)}'
      '${_hex32(second >>> 32)}${_hex32(second)}';
  final variant = ((int.parse(hex[16], radix: 16) & 0x3) | 0x8).toRadixString(
    16,
  );
  // UUID v5-shaped: version nibble 5, RFC 4122 variant bits set.
  final body =
      '${hex.substring(0, 12)}5${hex.substring(13, 16)}'
      '$variant${hex.substring(17)}';
  return '${body.substring(0, 8)}-${body.substring(8, 12)}-'
      '${body.substring(12, 16)}-${body.substring(16, 20)}-'
      '${body.substring(20)}';
}

String _hex32(int value) =>
    (value & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');

int _fnv1a64(List<int> bytes) {
  // Signed representation of the 64-bit FNV-1a offset basis.
  var hash = -3750763034362895579;
  const prime = 1099511628211;
  for (final byte in bytes) {
    hash ^= byte;
    hash *= prime;
  }
  return hash;
}

/// Background isolate entry point. This is the ONLY GPS capture path in the
/// driver app: the UI no longer runs a foreground Geolocator stream. It takes
/// one fix every 15 seconds for the active trip and uses the same idempotent
/// SQLite outbox contract as every other offline write.
@pragma('vm:entry-point')
Future<void> driverTrackingBackgroundEntry(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeTrackingNotifications();

  final environment = EnvironmentConfig.instance;
  await Supabase.initialize(
    url: environment.supabaseUrl,
    anonKey: environment.supabaseAnonKey,
  );
  final client = Supabase.instance.client;
  final repository = await OutboxRepository.create();
  var online = await isDeviceOnline();
  final sync = SyncService(repository, client, () => online);
  final prefs = await SharedPreferences.getInstance();

  if (service is AndroidServiceInstance) {
    await service.setAsForegroundService();
    await service.setForegroundNotificationInfo(
      title: trackingNotificationTitle,
      content: 'Waiting for an active trip…',
    );
  }

  Timer? ticker;
  var stopping = false;
  var capturing = false;

  Future<bool> stillTracking(String id) async {
    final active = await TripTrackingBackground.activeTripId();
    return !stopping && active == id && client.auth.currentUser != null;
  }

  Future<void> stopFromIsolate({String? reason}) async {
    if (stopping) return;
    stopping = true;
    ticker?.cancel();
    if (service is AndroidServiceInstance && reason != null) {
      await service.setForegroundNotificationInfo(
        title: trackingNotificationTitle,
        content: reason,
      );
    }
    await service.stopSelf();
  }

  service.on('stopService').listen((_) => stopFromIsolate());

  ticker = Timer.periodic(trackingTickInterval, (_) async {
    if (stopping || capturing) return;
    capturing = true;
    try {
      final tripId = await TripTrackingBackground.activeTripId();
      if (tripId == null) {
        await stopFromIsolate(reason: 'No active trip — tracking stopped');
        return;
      }

      // Auth and trip status are rechecked every tick: sign-out, completion
      // and cancellation stop capture even if the UI never sent a stop event.
      if (client.auth.currentUser == null) {
        await prefs.remove(activeTripPreferenceKey);
        await stopFromIsolate(reason: 'Signed out — tracking stopped');
        return;
      }
      final trips = await FleetService(client).myDriverTrips();
      if (!await stillTracking(tripId)) return;
      FleetTrip? active;
      for (final candidate in trips) {
        if (candidate.id == tripId) {
          active = candidate;
          break;
        }
      }
      if (active == null || !isTrackableTripStatus(active.status)) {
        await prefs.remove(activeTripPreferenceKey);
        await stopFromIsolate(
          reason: 'Trip no longer active — tracking stopped',
        );
        return;
      }

      online = await isDeviceOnline();
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!await stillTracking(tripId)) return;
      final ids = stableBreadcrumbIds(
        tripId: tripId,
        recordedAt: position.timestamp,
        latitude: position.latitude,
        longitude: position.longitude,
      );
      await repository.enqueueBreadcrumb(
        breadcrumbId: ids.breadcrumbId,
        tripId: tripId,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        recordedAt: position.timestamp,
        idempotencyKey: ids.idempotencyKey,
      );
      // Never attempt a flush while offline; the queue is safe on device.
      if (!await stillTracking(tripId)) return;
      final synced = online ? await sync.flush() : 0;
      final pending = await repository.pendingBreadcrumbCount();
      if (service is AndroidServiceInstance) {
        await service.setForegroundNotificationInfo(
          title: trackingNotificationTitle,
          content: !online
              ? 'Offline · $pending GPS point(s) queued'
              : pending > 0
              ? '$pending GPS point(s) queued · $synced synced just now'
              : 'GPS tracking active · trip $tripId',
        );
      }
    } catch (error) {
      // The queue is intact; the next tick or the UI sync loop retries.
      debugPrint('Background capture tick failed: $error');
      if (service is AndroidServiceInstance && !stopping) {
        await service.setForegroundNotificationInfo(
          title: trackingNotificationTitle,
          content: 'Waiting for location permission or network…',
        );
      }
    } finally {
      capturing = false;
    }
  });
}
