import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_scaffold.dart';
import 'empty_view.dart';
import 'error_view.dart';
import 'loading_view.dart';

/// Renders an [AsyncValue] with consistent loading, error and empty states.
/// Each state owns a live region so transitions are announced to screen
/// readers without moving focus.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.builder,
    this.onRetry,
    this.emptyMessage,
    this.isEmpty,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;
  final String? emptyMessage;
  final bool Function(T data)? isEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = uiLocalizations(context);
    return value.when(
      loading: () => const LoadingView(),
      error: (error, _) =>
          ErrorView(message: friendlyError(error, l10n), onRetry: onRetry),
      data: (data) {
        if (isEmpty != null && isEmpty!(data)) {
          return EmptyView(message: emptyMessage ?? l10n?.noData);
        }
        return builder(data);
      },
    );
  }
}

/// Converts backend/SDK exceptions into user-readable messages.
String friendlyError(Object error, [AppLocalizations? l10n]) {
  var text = error.toString();
  const prefixes = [
    'PostgrestException(message: ',
    'AuthException(message: ',
    'Exception: ',
    'StateError: ',
    'UnsupportedError: ',
  ];
  for (final prefix in prefixes) {
    if (text.startsWith(prefix)) {
      text = text.substring(prefix.length);
      final comma = text.indexOf(', code:');
      if (comma > 0) text = text.substring(0, comma);
      break;
    }
  }
  if (text.contains('SUBSCRIPTION_REQUIRED')) {
    return l10n?.subscriptionRequired ??
        'An active EasyFleet subscription is required. Open Subscription to renew.';
  }
  if (text.contains('Failed host lookup') || text.contains('SocketException')) {
    return l10n?.offlineQueued ??
        'No internet connection. Changes are saved and will sync when you are back online.';
  }
  if (text.length > 220) text = '${text.substring(0, 220)}…';
  return text;
}

void showSuccessSnack(BuildContext context, String message) {
  // Signal amber is a wayfinding colour, never a snackbar background with
  // paper text. Deep teal keeps the verified meaning with readable contrast.
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Semantics(
          liveRegion: true,
          label: message,
          child: Text(
            message,
            style: const TextStyle(color: AppColors.onStatusSurface),
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.verifiedInk,
      ),
    );
}

void showErrorSnack(BuildContext context, Object error) {
  final message = friendlyError(error, uiLocalizations(context));
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Semantics(
          liveRegion: true,
          label: message,
          child: Text(
            message,
            style: const TextStyle(color: AppColors.onStatusSurface),
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.dangerInk,
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  bool destructive = false,
}) async {
  final l10n = uiLocalizations(context);
  final positive = confirmLabel ?? l10n?.confirm ?? 'Confirm';
  final negative =
      l10n?.cancel ?? MaterialLocalizations.of(context).cancelButtonLabel;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(negative),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: AppColors.dangerInk,
                  foregroundColor: AppColors.onStatusSurface,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(positive),
        ),
      ],
    ),
  );
  return result ?? false;
}
