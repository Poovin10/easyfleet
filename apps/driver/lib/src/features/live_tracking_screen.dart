import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:easyfleet_maps/easyfleet_maps.dart';
import 'package:easyfleet_network/easyfleet_network.dart';
import 'package:easyfleet_sync/easyfleet_sync.dart';
import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../background/tracking_background.dart';

final _trackableTripsProvider = FutureProvider<List<FleetTrip>>((ref) async {
  ref.watch(driverAccountProvider);
  final trips = await ref.watch(fleetServiceProvider).myDriverTrips();
  return trips.where((t) => isTrackableTripStatus(t.status)).toList();
});

/// Live tracking: starts/stops the Android foreground service and displays
/// the trip route. GPS capture happens only in the FGS isolate; this screen
/// reads breadcrumbs from Supabase and never opens a Geolocator stream.
class LiveTrackingScreen extends ConsumerStatefulWidget {
  const LiveTrackingScreen({super.key});

  @override
  ConsumerState<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends ConsumerState<LiveTrackingScreen> {
  String? _selectedTripId;
  bool _starting = false;
  Stream<List<LocationBreadcrumb>>? _trailStream;
  String? _trailTripId;

  Stream<List<LocationBreadcrumb>> _trailFor(String tripId) {
    if (_trailTripId != tripId || _trailStream == null) {
      _trailTripId = tripId;
      _trailStream = ref
          .read(fleetServiceProvider)
          .watchTripLocations(tripId)
          .map(
            (points) => points
                .map(
                  (p) => LocationBreadcrumb(
                    idempotencyKey: p.id,
                    tripId: p.tripId,
                    latitude: p.latitude,
                    longitude: p.longitude,
                    accuracy: p.accuracyMeters,
                    recordedAt: p.recordedAt,
                  ),
                )
                .toList(),
          );
    }
    return _trailStream!;
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(_trackableTripsProvider);
    final syncState = ref.watch(syncControllerProvider);
    final statusAsync = ref.watch(tripTrackingStatusProvider);
    final status = statusAsync.value ?? const TripTrackingStatus();
    final isTracking = status.isTracking;
    final activeTripId = status.tripId ?? _selectedTripId;

    return AppScaffold(
      title: 'Live tracking',
      body: Column(
        children: [
          AppSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AsyncView(
                  value: trips,
                  onRetry: () => ref.invalidate(_trackableTripsProvider),
                  isEmpty: (list) => list.isEmpty,
                  emptyMessage:
                      'No active trip to track. Start an assigned trip first.',
                  builder: (list) => DropdownButtonFormField<String>(
                    initialValue: list.any((t) => t.id == _selectedTripId)
                        ? _selectedTripId
                        : (list.isNotEmpty ? list.first.id : null),
                    decoration: const InputDecoration(
                      labelText: 'Trip to track',
                    ),
                    items: [
                      for (final trip in list)
                        DropdownMenuItem(
                          value: trip.id,
                          child: Text(
                            '${trip.origin} → ${trip.destination}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: isTracking
                        ? null
                        : (value) => setState(() => _selectedTripId = value),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _starting
                            ? null
                            : () async {
                                if (isTracking) {
                                  setState(() => _starting = true);
                                  try {
                                    await TripTrackingBackground.stop();
                                    ref.invalidate(tripTrackingStatusProvider);
                                    if (mounted) setState(() {});
                                  } catch (error) {
                                    if (context.mounted) {
                                      showErrorSnack(context, error);
                                    }
                                  } finally {
                                    if (mounted) {
                                      setState(() => _starting = false);
                                    }
                                  }
                                  return;
                                }
                                final tripId =
                                    _selectedTripId ??
                                    (trips.value?.isNotEmpty == true
                                        ? trips.value!.first.id
                                        : null);
                                if (tripId == null) {
                                  showErrorSnack(
                                    context,
                                    'Select a trip first',
                                  );
                                  return;
                                }
                                final canTrack =
                                    trips.value?.any(
                                      (t) =>
                                          t.id == tripId &&
                                          isTrackableTripStatus(t.status),
                                    ) ??
                                    false;
                                if (!canTrack) {
                                  showErrorSnack(
                                    context,
                                    'Start an assigned trip before tracking it',
                                  );
                                  return;
                                }
                                setState(() => _starting = true);
                                try {
                                  // Validates status, ownership, permissions
                                  // and auth inside the helper.
                                  await TripTrackingBackground.start(tripId);
                                  ref.invalidate(tripTrackingStatusProvider);
                                  setState(() => _selectedTripId = tripId);
                                  if (context.mounted) {
                                    showSuccessSnack(
                                      context,
                                      'Tracking started',
                                    );
                                  }
                                } catch (error) {
                                  if (context.mounted) {
                                    showErrorSnack(context, error);
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _starting = false);
                                  }
                                }
                              },
                        icon: Icon(isTracking ? Icons.stop : Icons.gps_fixed),
                        label: Text(
                          isTracking
                              ? 'Stop tracking'
                              : (_starting ? 'Starting…' : 'Start tracking'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${status.stateText} '
                  '${syncState.pending} item(s) queued for sync.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Expanded(
            child: activeTripId == null
                ? const EmptyView(
                    message: 'Select a trip to see its route',
                    icon: Icons.map_outlined,
                  )
                : TripRouteMap(breadcrumbs: _trailFor(activeTripId)),
          ),
        ],
      ),
    );
  }
}
