import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter/material.dart';

import 'app_scaffold.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = uiLocalizations(context);
    final label = message ?? l10n?.loading ?? 'Loading…';
    return Semantics(
      container: true,
      liveRegion: true,
      // With a visible message the Text supplies the label; otherwise the
      // spinner alone still needs an announceable name.
      label: message == null ? label : null,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: scheme.primary,
                  backgroundColor: scheme.primaryContainer,
                ),
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.md),
              Flexible(
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
