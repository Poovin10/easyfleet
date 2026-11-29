import 'package:flutter/material.dart';

import 'app_scaffold.dart';

/// Shows a banner when offline; the wrapped content remains visible so cached
/// data can still be read (matching WonderMove's connectivity-gate behaviour).
class ConnectivityGate extends StatelessWidget {
  const ConnectivityGate({
    super.key,
    required this.connectivityStream,
    required this.offlineMessage,
    required this.child,
  });

  final Stream<bool> connectivityStream;
  final String offlineMessage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: connectivityStream,
      initialData: true,
      builder: (context, snapshot) {
        final isOnline = snapshot.data ?? true;
        // The shells pass the canonical English banner copy; use the localized
        // equivalent when it is the known string so offline state is readable
        // in every supported locale.
        final message =
            offlineMessage ==
                'Offline — changes are queued and sync on reconnect.'
            ? (uiLocalizations(context)?.offlineQueued ?? offlineMessage)
            : offlineMessage;
        return Column(
          children: [
            if (!isOnline)
              Semantics(
                container: true,
                liveRegion: true,
                child: Material(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: ListTile(
                    leading: ExcludeSemantics(
                      child: Icon(
                        Icons.cloud_off_outlined,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                    title: Text(
                      message,
                      softWrap: true,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}
