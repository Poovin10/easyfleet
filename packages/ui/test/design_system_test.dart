import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  double luminance(Color color) {
    double linear(double value) {
      if (value <= 0.04045) return value / 12.92;
      final shifted = (value + 0.055) / 1.055;
      return shifted * shifted * shifted * shifted * shifted * shifted;
    }

    return 0.2126 * linear(color.r) +
        0.7152 * linear(color.g) +
        0.0722 * linear(color.b);
  }

  final first = luminance(a);
  final second = luminance(b);
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}

/// The chip tints the semantic hue at 13% over the theme surface.
Color tinted(Color semantic, Color surface) => Color.fromARGB(
  255,
  ((semantic.r * 255) * 0.13 + (surface.r * 255) * 0.87).round(),
  ((semantic.g * 255) * 0.13 + (surface.g * 255) * 0.87).round(),
  ((semantic.b * 255) * 0.13 + (surface.b * 255) * 0.87).round(),
);

void main() {
  test('light theme uses the depot instrument palette and Plex type', () {
    final theme = AppTheme.light();

    expect(theme.colorScheme.primary, AppColors.signal);
    expect(theme.colorScheme.secondary, AppColors.verified);
    expect(theme.scaffoldBackgroundColor, AppColors.paper);
    expect(theme.textTheme.bodyMedium?.fontFamily, 'IBMPlexSans');
    expect(theme.textTheme.bodyMedium?.fontFeatures, isNotEmpty);
    expect(
      theme.pageTransitionsTheme.builders[TargetPlatform.android],
      isA<AppPageTransition>(),
    );
    expect(theme.appBarTheme.titleTextStyle?.fontWeight, FontWeight.w600);
  });

  test('dark theme uses the petrol surface with readable containers', () {
    final theme = AppTheme.dark();

    expect(theme.colorScheme.surface, AppColors.ink);
    expect(theme.colorScheme.onSurface, AppColors.paper);
    expect(theme.colorScheme.primaryContainer, AppColors.signalPale);
    expect(theme.textTheme.titleLarge?.fontFamily, 'IBMPlexSans');
  });

  test('status chip foregrounds meet AA on their tinted light surfaces', () {
    final foregrounds = <Color, Color>{
      AppColors.signal: AppColors.signalInk,
      AppColors.verified: AppColors.verifiedInk,
      AppColors.danger: AppColors.dangerInk,
    };
    for (final entry in foregrounds.entries) {
      expect(
        contrast(entry.value, tinted(entry.key, AppColors.paper)),
        greaterThanOrEqualTo(4.5),
        reason: 'status foreground ${entry.value} on ${entry.key} tint',
      );
    }
    expect(
      StatusChip.readableForeground(AppColors.verified, Brightness.light),
      AppColors.verifiedInk,
    );
    expect(
      StatusChip.readableForeground(AppColors.danger, Brightness.light),
      AppColors.dangerInk,
    );
    // Bright amber remains a bar/icon colour; text uses the dark token.
    expect(
      StatusChip.readableForeground(AppColors.signal, Brightness.light),
      AppColors.signalInk,
    );
  });

  test('success snack uses teal ink, never amber with paper text', () {
    expect(AppColors.verifiedInk, isNot(AppColors.signal));
    expect(
      contrast(AppColors.onStatusSurface, AppColors.verifiedInk),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(AppColors.onStatusSurface, AppColors.dangerInk),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('selected rail label uses an accessible amber token', () {
    expect(
      contrast(AppColors.signalInk, AppColors.paper),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(AppColors.signalOnInk, AppColors.ink),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('selected rail label paints with the dark amber token', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppNavigationBar(
            currentIndex: 1,
            onDestinationSelected: (_) {},
            items: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.work_outline),
                label: 'Jobs',
              ),
            ],
          ),
        ),
      ),
    );

    final animatedStyles = tester
        .widgetList<AnimatedDefaultTextStyle>(
          find.byType(AnimatedDefaultTextStyle),
        )
        .where((style) => style.style.fontFamily == 'IBMPlexSans')
        .toList();
    expect(animatedStyles, hasLength(2));
    expect(
      animatedStyles.where((style) => style.style.color == AppColors.signalInk),
      hasLength(1),
    );
    expect(
      animatedStyles.map((style) => style.style.color),
      contains(isNot(AppColors.signalInk)),
    );
  });

  testWidgets('depot rail exposes the selected destination to a11y', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          bottomNavigationBar: AppNavigationBar(
            currentIndex: 1,
            onDestinationSelected: (_) {},
            items: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.work_outline),
                label: 'Jobs',
              ),
            ],
          ),
        ),
      ),
    );

    final selected = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.button == true &&
          widget.properties.selected == true,
    );
    expect(selected, findsOneWidget);
    expect(
      find.descendant(of: selected, matching: find.text('Jobs')),
      findsOneWidget,
    );
  });
}
