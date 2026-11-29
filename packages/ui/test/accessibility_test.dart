import 'dart:async';

import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget harness(
  Widget child, {
  Locale locale = const Locale('en'),
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  Iterable<NavigationDestination> destinations = const [],
  int selected = 0,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(800, 600),
        textScaler: textScaler,
        disableAnimations: disableAnimations,
      ),
      child: Scaffold(
        body: child,
        bottomNavigationBar: destinations.isEmpty
            ? null
            : AppNavigationBar(
                currentIndex: selected,
                onDestinationSelected: (_) {},
                items: destinations.toList(),
              ),
      ),
    ),
  );
}

Finder liveRegion([String? label]) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.liveRegion == true &&
      (label == null || widget.properties.label == label),
);

void main() {
  group('state transitions announce through live regions', () {
    testWidgets('loading uses a localized live region', (tester) async {
      await tester.pumpWidget(harness(const LoadingView()));

      expect(liveRegion('Loading…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error announces its message and labels retry', (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        harness(
          ErrorView(message: 'Unable to load trips', onRetry: () => retries++),
        ),
      );

      expect(liveRegion(), findsOneWidget);
      expect(find.text('Unable to load trips'), findsOneWidget);
      final retry = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Retry',
      );
      expect(retry, findsWidgets);
      await tester.tap(retry.first);
      expect(retries, 1);
    });

    testWidgets('empty uses the localized fallback message', (tester) async {
      await tester.pumpWidget(harness(const EmptyView()));

      expect(liveRegion(), findsOneWidget);
      expect(find.text('Nothing here yet'), findsOneWidget);
    });

    testWidgets('offline banner is a live region', (tester) async {
      final stream = StreamController<bool>.broadcast();
      addTearDown(stream.close);
      await tester.pumpWidget(
        harness(
          ConnectivityGate(
            connectivityStream: stream.stream,
            offlineMessage: 'Offline — changes are queued',
            child: const Text('cached content'),
          ),
        ),
      );
      expect(find.text('Offline — changes are queued'), findsNothing);

      stream.add(false);
      await tester.pump();
      await tester.pump();

      expect(liveRegion(), findsOneWidget);
      expect(find.text('Offline — changes are queued'), findsOneWidget);
      expect(find.text('cached content'), findsOneWidget);
    });

    testWidgets('canonical offline copy is localized', (tester) async {
      final spanish = lookupAppLocalizations(const Locale('es'));
      await tester.pumpWidget(
        harness(
          ConnectivityGate(
            connectivityStream: Stream<bool>.value(false),
            offlineMessage:
                'Offline — changes are queued and sync on reconnect.',
            child: const SizedBox.shrink(),
          ),
          locale: const Locale('es'),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text(spanish.offlineQueued), findsOneWidget);
    });

    testWidgets('AsyncView moves between announced states', (tester) async {
      Widget view(AsyncValue<int> value) => harness(
        AsyncView<int>(
          value: value,
          onRetry: () {},
          isEmpty: (data) => data == 0,
          emptyMessage: 'No trips assigned',
          builder: (data) => Text('trip $data'),
        ),
      );

      await tester.pumpWidget(view(const AsyncValue<int>.loading()));
      expect(find.byType(LoadingView), findsOneWidget);
      expect(liveRegion('Loading…'), findsOneWidget);

      await tester.pumpWidget(
        view(AsyncValue<int>.error(Exception('boom'), StackTrace.empty)),
      );
      expect(find.byType(ErrorView), findsOneWidget);
      expect(liveRegion(), findsOneWidget);

      await tester.pumpWidget(view(const AsyncValue<int>.data(0)));
      expect(find.byType(EmptyView), findsOneWidget);
      expect(find.text('No trips assigned'), findsOneWidget);

      await tester.pumpWidget(view(const AsyncValue<int>.data(7)));
      expect(find.text('trip 7'), findsOneWidget);
    });
  });

  group('interactive semantics', () {
    testWidgets('tappable section cards expose a button label', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          AppSectionCard(
            onTap: () => taps++,
            semanticLabel: 'Open trip details',
            child: const Text('Inner content'),
          ),
        ),
      );

      final button = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Open trip details',
      );
      expect(button, findsOneWidget);
      expect(
        tester.getSize(find.byType(InkWell)).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(button);
      expect(taps, 1);
    });

    testWidgets('tappable cards derive a label from visible text', (
      tester,
    ) async {
      await tester.pumpWidget(
        harness(
          AppSectionCard(
            onTap: () {},
            child: const Column(
              children: [
                Row(children: [Text('DepotA → DepotB')]),
                Text('2 pallets'),
              ],
            ),
          ),
        ),
      );

      final button = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.button == true,
        ),
      );
      expect(button.properties.label, contains('DepotA → DepotB'));
      expect(button.properties.label, contains('2 pallets'));
    });

    testWidgets('validation errors are associated with the field', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        harness(
          Form(
            key: formKey,
            child: AppTextFormField(
              controller: TextEditingController(),
              label: 'Amount',
              numeric: true,
            ),
          ),
        ),
      );

      formKey.currentState!.validate();
      await tester.pump();

      expect(find.text('Amount is required'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is InputDecorator &&
              widget.decoration.errorText == 'Amount is required',
        ),
        findsOneWidget,
      );
    });
  });

  group('navigation labels', () {
    testWidgets('rail labels come from AppLocalizations', (tester) async {
      final spanish = lookupAppLocalizations(const Locale('es'));
      await tester.pumpWidget(
        harness(
          const SizedBox.shrink(),
          locale: const Locale('es'),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.work), label: 'Hire'),
            NavigationDestination(icon: Icon(Icons.people), label: 'Drivers'),
            NavigationDestination(
              icon: Icon(Icons.local_shipping),
              label: 'Fleet',
            ),
            NavigationDestination(icon: Icon(Icons.map), label: 'Map'),
            NavigationDestination(
              icon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      );

      for (final label in [
        spanish.navHome,
        spanish.navHire,
        spanish.navDrivers,
        spanish.navFleet,
        spanish.navMap,
        spanish.navSettings,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.button == true &&
                widget.properties.label == label,
          ),
          findsOneWidget,
          reason: 'semantics for $label',
        );
      }
    });

    testWidgets('2x text scale keeps rail labels and chips readable', (
      tester,
    ) async {
      await tester.pumpWidget(
        harness(
          const Column(
            children: [
              StatusChip(status: 'REVIEW_REQUIRED'),
              SizedBox(height: 8),
              Text('A long body message that should wrap at twice the size.'),
            ],
          ),
          textScaler: const TextScaler.linear(2),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'Settings'),
            NavigationDestination(icon: Icon(Icons.map), label: 'Map'),
          ],
        ),
      );

      expect(find.text('Review required'), findsOneWidget);
      expect(find.byType(Flexible), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('reduced motion', () {
    testWidgets('rail and chip transitions resolve to zero duration', (
      tester,
    ) async {
      await tester.pumpWidget(
        harness(
          const StatusChip(status: 'APPROVED'),
          disableAnimations: true,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          ],
        ),
      );

      final animated = tester.widgetList<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(animated, isNotEmpty);
      expect(
        animated.map((widget) => widget.duration),
        everyElement(Duration.zero),
      );
      final scales = tester.widgetList<AnimatedScale>(
        find.byType(AnimatedScale),
      );
      expect(
        scales.map((widget) => widget.duration),
        everyElement(Duration.zero),
      );
      final styles = tester
          .widgetList<AnimatedDefaultTextStyle>(
            find.byType(AnimatedDefaultTextStyle),
          )
          .where(
            (style) =>
                style.style.fontFamily == 'IBMPlexSans' &&
                style.style.fontSize == 11,
          )
          .toList();
      expect(styles, isNotEmpty);
      expect(
        styles.map((widget) => widget.duration),
        everyElement(Duration.zero),
      );
    });

    testWidgets('splash settles immediately with a static progress ring', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: SplashScreen(appName: 'EasyFleet'),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('EasyFleet'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(liveRegion('EasyFleet'), findsOneWidget);
    });

    testWidgets('route transition returns the child unchanged', (tester) async {
      late Widget result;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              result = const AppPageTransition().buildTransitions<void>(
                PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                context,
                const AlwaysStoppedAnimation(0),
                const AlwaysStoppedAnimation(0),
                const SizedBox(key: ValueKey('child')),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(
        result,
        isA<SizedBox>().having(
          (widget) => widget.key,
          'key',
          const ValueKey('child'),
        ),
      );
    });
  });
}
