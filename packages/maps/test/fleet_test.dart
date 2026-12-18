import 'dart:async';

import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:easyfleet_maps/easyfleet_maps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('changing company streams immediately clears the old fleet', (
    tester,
  ) async {
    final first = StreamController<List<VehiclePosition>>.broadcast();
    final second = StreamController<List<VehiclePosition>>.broadcast();
    Widget view(StreamController<List<VehiclePosition>> data) => MaterialApp(
      home: Scaffold(body: LiveFleetMap(positions: data.stream)),
    );
    await tester.pumpWidget(view(first));
    first.add([
      VehiclePosition(
        vehicleId: '1',
        vehicleNumber: 'OLD',
        latitude: 20,
        longitude: 79,
        updatedAt: DateTime.utc(2026),
      ),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('OLD'), findsOneWidget);
    await tester.pumpWidget(view(second));
    expect(find.byTooltip('OLD'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await first.close();
    await second.close();
  });
}
