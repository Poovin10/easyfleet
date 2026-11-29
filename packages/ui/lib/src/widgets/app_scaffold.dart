import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter/material.dart';

/// Localizations may be absent in isolated widget tests; shared widgets keep
/// their existing copy in that case instead of throwing.
AppLocalizations? uiLocalizations(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations);

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    // Let the toolbar grow with the system text scale instead of clipping a
    // wrapped title at the fixed 64dp depot height.
    final toolbarHeight = MediaQuery.textScalerOf(context)
        .scale(64)
        .clamp(64.0, 128.0);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: toolbarHeight,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(title, softWrap: true)),
          ],
        ),
        actions: actions,
      ),
      body: SafeArea(child: body),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

/// Bottom navigation styled as a depot rail: the selected destination gets a
/// short amber wayfinding bar that animates between tabs.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onDestinationSelected,
  });

  final int currentIndex;
  final List<NavigationDestination> items;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      // A minimum, not a fixed height: large text can wrap without overflow.
      constraints: BoxConstraints(minHeight: 76 + bottom),
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _NavigationItem(
                destination: items[i],
                selected: i == currentIndex,
                onTap: () => onDestinationSelected(i),
              ),
            ),
        ],
      ),
    );
  }
}

/// The shells pass the canonical English rail labels; resolve them through
/// AppLocalizations so both apps share the same translated destinations.
String localizedNavLabel(BuildContext context, String label) {
  final l10n = uiLocalizations(context);
  if (l10n == null) return label;
  switch (label) {
    case 'Home':
      return l10n.navHome;
    case 'Hire':
      return l10n.navHire;
    case 'Jobs':
      return l10n.navJobs;
    case 'Drivers':
      return l10n.navDrivers;
    case 'Fleet':
      return l10n.navFleet;
    case 'Map':
      return l10n.navMap;
    case 'Settings':
      return l10n.navSettings;
    case 'Trips':
      return l10n.trips;
    default:
      return label;
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = localizedNavLabel(context, destination.label);
    // Amber is kept for the wayfinding bar and icon on dark; text on paper
    // uses the accessible dark amber token.
    final color = selected
        ? (theme.brightness == Brightness.light
              ? AppColors.signalInk
              : AppColors.signalOnInk)
        : scheme.onSurfaceVariant;
    final duration = AppMotion.resolved(context, AppMotion.quick);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 44,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.expressive,
                  width: 34,
                  height: 3,
                  decoration: BoxDecoration(
                    color: selected ? scheme.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              ExcludeSemantics(
                child: AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: duration,
                  curve: AppMotion.expressive,
                  child: IconTheme(
                    data: IconThemeData(color: color, size: 23),
                    child: destination.icon,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: AppMotion.expressive,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    fontFamily: 'IBMPlexSans',
                  ),
                  child: Text(label, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppSectionCard extends StatelessWidget {
  const AppSectionCard({
    super.key,
    required this.child,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Optional explicit accessible name; otherwise the card's visible text is
  /// collected as the button label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final card = Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: child,
      ),
    );
    if (onTap == null) return card;
    final explicit = semanticLabel?.trim();
    final label = (explicit != null && explicit.isNotEmpty)
        ? explicit
        : _labelFromChild(child);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: card,
        ),
      ),
    );
  }
}

/// Best-effort accessible name for a card built from the shared layout widgets.
/// Anything exotic can supply [AppSectionCard.semanticLabel] explicitly.
String? _labelFromChild(Widget? child) {
  if (child == null) return null;
  if (child is Text && child.data != null && child.data!.trim().isNotEmpty) {
    return _trim(child.data!);
  }
  if (child is RichText) return _trim(child.text.toPlainText());
  if (child is Row) return _labelFromChildren(child.children);
  if (child is Column) return _labelFromChildren(child.children);
  if (child is Flex) return _labelFromChildren(child.children);
  if (child is ListTile) {
    return _labelFromChildren(
      [child.title, child.subtitle].whereType<Widget>().toList(),
    );
  }
  if (child is Padding) return _labelFromChild(child.child);
  if (child is Expanded) return _labelFromChild(child.child);
  if (child is Flexible) return _labelFromChild(child.child);
  if (child is SizedBox) return _labelFromChild(child.child);
  if (child is ConstrainedBox) return _labelFromChild(child.child);
  if (child is Container) return _labelFromChild(child.child);
  if (child is DecoratedBox) return _labelFromChild(child.child);
  if (child is Card) return _labelFromChild(child.child);
  if (child is InkWell) return _labelFromChild(child.child);
  if (child is GestureDetector) return _labelFromChild(child.child);
  return null;
}

String? _labelFromChildren(List<Widget> children) {
  final parts = children
      .map(_labelFromChild)
      .whereType<String>()
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return null;
  return _trim(parts.join(' '));
}

String _trim(String value) {
  final trimmed = value.trim();
  return trimmed.length > 140 ? '${trimmed.substring(0, 137)}…' : trimmed;
}
