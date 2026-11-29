import 'package:easyfleet_auth/easyfleet_auth.dart';
import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_sync/easyfleet_sync.dart';
import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../background/tracking_background.dart';

/// Settings: account, security, sync diagnostics and sign-out.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, required this.appName});

  final String appName;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _changingPassword = false;

  Future<void> _changePassword() async {
    final existing = TextEditingController();
    final current = TextEditingController();
    final next = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: existing,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: current,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      existing.dispose();
      current.dispose();
      next.dispose();
      return;
    }
    if (existing.text.isEmpty ||
        next.text.length < 6 ||
        next.text != current.text) {
      existing.dispose();
      current.dispose();
      next.dispose();
      if (mounted) {
        showErrorSnack(
          context,
          'Enter your current password; new passwords must match and be 6+ characters',
        );
      }
      return;
    }
    setState(() => _changingPassword = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .changePassword(next.text, currentPassword: existing.text);
      if (mounted) showSuccessSnack(context, 'Password updated');
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    } finally {
      existing.dispose();
      current.dispose();
      next.dispose();
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final environment = ref.watch(environmentProvider);
    final version = ref.watch(currentAppVersionProvider);

    return AppScaffold(
      title: 'Settings',
      body: ListView(
        children: [
          AppSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  auth.displayName ?? 'Driver account',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  auth.email ?? 'No email on this session',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  '${widget.appName} • ${environment.flavor.name}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'Your account'),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('DL profile & documents'),
            subtitle: const Text('Driving licence, verification and history'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.driverProfile),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            subtitle: const Text('Assignment and trip updates'),
            onTap: () => context.push(AppRoutes.notifications),
          ),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: const Text('Wallet & earnings'),
            onTap: () => context.push(AppRoutes.wallet),
          ),
          ListTile(
            leading: const Icon(Icons.work_outline),
            title: const Text('My applications'),
            onTap: () => context.push(AppRoutes.myApplications),
          ),
          ListTile(
            leading: const Icon(Icons.handshake_outlined),
            title: const Text('Company assignments'),
            onTap: () => context.push(AppRoutes.assignments),
          ),
          const SectionHeader(title: 'Security'),
          ListTile(
            leading: const Icon(Icons.password),
            title: const Text('Change password'),
            subtitle: const Text('Requires your current password'),
            trailing: _changingPassword
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _changingPassword ? null : _changePassword,
          ),
          const SectionHeader(title: 'Offline sync'),
          AppSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Queued items: ${syncState.pending}'),
                Text('Failed permanently: ${syncState.deadLetters}'),
                if (syncState.lastSyncedAt != null)
                  Text(
                    'Last sync: ${syncState.lastSyncedAt!.toLocal().toString().split('.').first}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    FilledButton.tonal(
                      onPressed: () =>
                          ref.read(syncControllerProvider.notifier).flushNow(),
                      child: const Text('Sync now'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (syncState.deadLetters > 0)
                      OutlinedButton(
                        onPressed: () => ref
                            .read(syncControllerProvider.notifier)
                            .retryDeadLetters(),
                        child: const Text('Retry failed'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'App info'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Version'),
            trailing: Text('$version (${environment.flavor.name})'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () async {
                final confirmed = await confirmDialog(
                  context,
                  title: 'Sign out?',
                  message: 'Queued offline items stay on this device.',
                  confirmLabel: 'Sign out',
                  destructive: true,
                );
                if (!confirmed) return;
                // Stop GPS before dropping the session; the isolate also
                // self-stops on its next auth check as a safety net.
                try {
                  await TripTrackingBackground.stop();
                } catch (_) {
                  // Sign-out must still proceed if the FGS is unavailable.
                }
                await ref.read(authControllerProvider.notifier).signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
