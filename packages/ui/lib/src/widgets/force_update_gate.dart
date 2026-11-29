import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

/// Wraps the app and blocks usage when the minimum supported version is not met.
class ForceUpdateGate extends StatefulWidget {
  const ForceUpdateGate({
    super.key,
    required this.currentVersion,
    required this.minimumVersion,
    required this.child,
    this.storeUrl,
  });

  final String currentVersion;
  final String minimumVersion;
  final Widget child;

  /// Optional Play Store listing used when in-app update is unavailable,
  /// fails, or reports that no update is available.
  final String? storeUrl;

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> {
  bool? _updateRequired;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _updateRequired = _isOutdated(widget.currentVersion, widget.minimumVersion);
  }

  static bool _isOutdated(String current, String minimum) {
    final a = current.split('.').map(int.tryParse).whereType<int>().toList();
    final b = minimum.split('.').map(int.tryParse).whereType<int>().toList();
    for (var i = 0; i < 3; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av < bv;
    }
    return false;
  }

  Future<void> _requestUpdate() async {
    if (_working) return;
    setState(() => _working = true);
    var updateStarted = false;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        await InAppUpdate.performImmediateUpdate();
        updateStarted = true;
      }
    } on Object catch (_) {
      // Play Store unavailable (e.g. debug build) — fall back to store URL.
    }
    if (!mounted) return;
    setState(() => _working = false);
    if (!updateStarted) await _openPlayStore();
  }

  Future<void> _openPlayStore() async {
    final raw = widget.storeUrl?.trim() ?? '';
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No Play Store URL is configured for this build.'),
          ),
        );
      }
      return;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open the Play Store on this device.'),
          ),
        );
      }
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open the Play Store on this device.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_updateRequired == false) return widget.child;

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.system_update, size: 56),
              const SizedBox(height: 16),
              Text(
                'A new version is required',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Install version ${widget.minimumVersion} or newer to continue.',
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _working ? null : _requestUpdate,
                child: const Text('Update'),
              ),
              if (widget.storeUrl != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _working ? null : _openPlayStore,
                  icon: const Icon(Icons.storefront_outlined),
                  label: Text(
                    Localizations.of<AppLocalizations>(
                          context,
                          AppLocalizations,
                        )?.openPlayStore ??
                        'Open Play Store',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
