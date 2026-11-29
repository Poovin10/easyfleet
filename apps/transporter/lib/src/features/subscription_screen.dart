import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:easyfleet_network/easyfleet_network.dart';
import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'accounting_screen.dart';
import 'company_gate.dart';
import 'dashboard_screen.dart';

final _plansProvider = FutureProvider<List<SubscriptionPlan>>((ref) {
  return ref.watch(subscriptionServiceProvider).plans();
});

/// The price shown to the user always comes from the server-side pricing RPC,
/// never from the legacy plan row or a client-calculated value.
final _effectivePriceProvider = FutureProvider<SubscriptionPrice?>((ref) {
  return ref.watch(subscriptionServiceProvider).effectivePrice();
});

/// Subscription status, payment/renewal (₹1,500 / 30 days) and billing.
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  String _method = 'MANUAL';
  final _referenceController = TextEditingController();
  bool _paying = false;

  @override
  void dispose() {
    _referenceController.dispose();
    super.dispose();
  }

  Future<void> _pay(SubscriptionPlan plan, SubscriptionPrice? price) async {
    final l10n = AppLocalizations.of(context);
    final membership = ref.read(companyContextProvider).value;
    if (membership == null) return;
    if (price == null) {
      showErrorSnack(context, l10n.authoritativePriceUnavailable);
      return;
    }
    if ((_method == 'UPI' || _method == 'RAZORPAY') &&
        _referenceController.text.trim().isEmpty) {
      showErrorSnack(context, '${l10n.paymentReference}: $_method');
      return;
    }
    final confirmed = await confirmDialog(
      context,
      title: l10n.confirmPaymentRequest,
      message:
          '${plan.name} • ${price.formattedAmount} '
          '(${price.durationDays} ${l10n.daysRemaining}) • '
          '${l10n.paymentMethod}: $_method. ${l10n.paymentPending}.',
      confirmLabel: l10n.recordRequest,
    );
    if (!confirmed || !mounted) return;
    setState(() => _paying = true);
    try {
      // Returns the PENDING payment id. No amount is sent and nothing is
      // activated locally; the server snapshots the authoritative price.
      final paymentId = await ref
          .read(subscriptionServiceProvider)
          .pay(
            companyId: membership.companyId,
            planId: plan.id,
            method: _method,
            providerReference: _method == 'MANUAL'
                ? null
                : _referenceController.text.trim(),
          );
      ref.invalidate(subscriptionStatusProvider);
      ref.invalidate(billingHistoryProvider);
      if (mounted) {
        showSuccessSnack(context, '${l10n.requestRecorded}: $paymentId');
      }
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subscription = ref.watch(subscriptionStatusProvider);
    final plans = ref.watch(_plansProvider);
    final priceAsync = ref.watch(_effectivePriceProvider);
    final price = priceAsync.value;
    final billing = ref.watch(billingHistoryProvider);

    return AppScaffold(
      title: l10n.subscription,
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          AsyncView(
            value: subscription,
            onRetry: () => ref.invalidate(subscriptionStatusProvider),
            builder: (sub) => AppSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Current plan',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (sub != null) StatusChip(status: sub.status),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (sub == null)
                    Text(l10n.noSubscription)
                  else ...[
                    Text(
                      sub.isTrial
                          ? '${l10n.freeTrial} — ${sub.daysRemaining} ${l10n.daysRemaining}'
                          : sub.isValid
                          ? '${l10n.active} — ${sub.daysRemaining} ${l10n.daysRemaining}'
                          : '${l10n.expiredOn} '
                                '${sub.validUntil.toLocal().toString().split(' ').first}',
                    ),
                    Text(
                      '${l10n.validUntil}: '
                      '${sub.validUntil.toLocal().toString().split('.').first}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          SectionHeader(title: l10n.price),
          AsyncView(
            value: priceAsync,
            onRetry: () => ref.invalidate(_effectivePriceProvider),
            builder: (authoritative) => AppSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l10n.applicablePrice} / ${authoritative?.durationDays ?? 30} days',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (authoritative == null)
                    Text(l10n.authorizationRequired)
                  else ...[
                    Text(
                      authoritative.formattedAmount,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      '${l10n.effectiveDate}: '
                      '${authoritative.effectiveFrom.toLocal().toString().split('.').first}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (authoritative.hasUpcomingPrice)
                      Text(
                        '${l10n.nextPrice}: ${authoritative.formattedNextAmount} '
                        'from ${authoritative.nextEffectiveFrom?.toLocal().toString().split('.').first ?? '-'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ],
              ),
            ),
          ),
          SectionHeader(title: l10n.plan),
          AsyncView(
            value: plans,
            onRetry: () => ref.invalidate(_plansProvider),
            builder: (list) => Column(
              children: [
                for (final plan in list)
                  AppSectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          price == null
                              ? l10n.currentPrice
                              : '${price.formattedAmount} / ${price.durationDays} days',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.unlimitedFeatures,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          initialValue: _method,
                          decoration: InputDecoration(
                            labelText: l10n.paymentMethod,
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'MANUAL',
                              child: Text(l10n.manualBankTransfer),
                            ),
                            const DropdownMenuItem(
                              value: 'UPI',
                              child: Text('UPI'),
                            ),
                            DropdownMenuItem(
                              value: 'RAZORPAY',
                              child: Text(l10n.razorpay),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _method = v ?? 'MANUAL'),
                        ),
                        if (_method == 'UPI' || _method == 'RAZORPAY') ...[
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _referenceController,
                            decoration: InputDecoration(
                              labelText: l10n.paymentReference,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          '${l10n.requestRecorded} — ${l10n.paymentPending}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        FilledButton.icon(
                          onPressed: _paying || price == null
                              ? null
                              : () => _pay(plan, price),
                          icon: _paying
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.payment),
                          label: Text(
                            _paying
                                ? l10n.processing
                                : '${price == null ? l10n.currentPrice : price.formattedAmount} / '
                                      '${l10n.renew.toLowerCase()}',
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SectionHeader(title: l10n.billingHistory),
          AsyncView(
            value: billing,
            isEmpty: (list) => list.isEmpty,
            emptyMessage: l10n.noData,
            builder: (list) => Column(
              children: [
                for (final payment in list)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.receipt_outlined),
                    title: Text(
                      '${StatusChip.label(payment.purpose)} • ${payment.formattedAmount}',
                    ),
                    subtitle: Text(
                      [
                        payment.method,
                        if (payment.isPending) l10n.paymentPending,
                        if (payment.createdAt != null)
                          payment.createdAt!
                              .toLocal()
                              .toString()
                              .split('.')
                              .first,
                      ].join(' • '),
                    ),
                    trailing: StatusChip(status: payment.status, dense: true),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
