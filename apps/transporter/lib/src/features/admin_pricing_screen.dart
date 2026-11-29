import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:easyfleet_network/easyfleet_network.dart';
import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Platform-admin route. Deliberately outside CompanyGate: a pricing admin is
/// not necessarily a member of any transporter company.
const String adminPricingRoute = '/admin/pricing';

/// Server-checked authorization. Any failure resolves to false (fail closed).
final pricingAdminProvider = FutureProvider<bool>((ref) async {
  try {
    return await ref.watch(adminPricingServiceProvider).isAdmin();
  } on Object {
    return false;
  }
});

final _currentPriceProvider = FutureProvider<SubscriptionPrice?>((ref) {
  return ref.watch(adminPricingServiceProvider).currentPrice();
});

final _priceHistoryProvider = FutureProvider<List<SubscriptionPriceChange>>((
  ref,
) {
  return ref.watch(adminPricingServiceProvider).history();
});

final _pendingPaymentsProvider = FutureProvider<List<AdminPaymentRecord>>((
  ref,
) {
  return ref.watch(adminPricingServiceProvider).payments(status: 'PENDING');
});

final _recentPaymentsProvider = FutureProvider<List<AdminPaymentRecord>>((ref) {
  return ref.watch(adminPricingServiceProvider).payments();
});

/// Wraps admin-only content. Route-level redirect in the router sends
/// non-admins home; this gate never renders privileged data when denied.
class AdminGate extends ConsumerWidget {
  const AdminGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final allowed = ref.watch(pricingAdminProvider);
    return allowed.when(
      loading: () => LoadingView(message: l10n.checkingAuthorization),
      error: (error, _) => _AuthorizationDenied(error: error),
      data: (isAdmin) => isAdmin ? child : const _AuthorizationDenied(),
    );
  }
}

class _AuthorizationDenied extends ConsumerWidget {
  const _AuthorizationDenied({this.error});

  final Object? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminPricing)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.pricingAdminOnly,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.authorizationRequired, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => context.go(AppRoutes.home),
                icon: const Icon(Icons.home_outlined),
                label: Text(l10n.navHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Administrator-controlled subscription pricing, price history and payment
/// approvals. Uses the Depot component library and never activates a
/// subscription locally.
class AdminPricingScreen extends ConsumerWidget {
  const AdminPricingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const AdminGate(child: _AdminPricingBody());
  }
}

class _AdminPricingBody extends ConsumerStatefulWidget {
  const _AdminPricingBody();

  @override
  ConsumerState<_AdminPricingBody> createState() => _AdminPricingBodyState();
}

class _AdminPricingBodyState extends ConsumerState<_AdminPricingBody> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime? _effectiveAt;
  bool _saving = false;
  String? _approvingId;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  static String _when(DateTime value) =>
      value.toLocal().toString().split('.').first;

  Future<void> _pickEffectiveAt() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _effectiveAt ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _effectiveAt ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null || !mounted) return;
    setState(() {
      _effectiveAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _savePrice() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_effectiveAt == null || !_effectiveAt!.isAfter(DateTime.now())) {
      showErrorSnack(context, l10n.chooseFutureEffectiveDate);
      return;
    }
    int minor;
    try {
      minor = parseRupeesToMinor(_amountController.text);
    } on FormatException {
      showErrorSnack(context, l10n.enterValidNewAmount);
      return;
    }
    final formatted = formatMoneyMinor(minor, 'INR');
    final confirmed = await confirmDialog(
      context,
      title: l10n.confirmPriceChange(formatted),
      message:
          '${l10n.newAmount}: $formatted\n'
          '${l10n.effectiveDate}: ${_when(_effectiveAt!)}',
      confirmLabel: l10n.savePrice,
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(adminPricingServiceProvider)
          .setPrice(
            planId: defaultSubscriptionPlanId,
            amountMinor: minor,
            currency: 'INR',
            effectiveFrom: _effectiveAt!,
            note: _noteController.text.trim().isEmpty
                ? null
                : _noteController.text.trim(),
          );
      ref.invalidate(_currentPriceProvider);
      ref.invalidate(_priceHistoryProvider);
      if (mounted) {
        _amountController.clear();
        _noteController.clear();
        setState(() => _effectiveAt = null);
        showSuccessSnack(context, l10n.priceUpdated);
      }
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _approve(
    AdminPaymentRecord payment,
    SubscriptionPrice? price,
  ) async {
    final l10n = AppLocalizations.of(context);
    // The authoritative amount is the immutable snapshot on this transaction,
    // not the currently displayed price. A price change never rewrites a
    // payment that was requested under the earlier terms.
    if (price == null) {
      showErrorSnack(context, l10n.authoritativePriceUnavailable);
      return;
    }
    final referenceController = TextEditingController(
      text: payment.providerReference ?? '',
    );
    final reference = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.reference),
        content: TextField(
          controller: referenceController,
          decoration: InputDecoration(labelText: l10n.reference),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext)
                    .pop(referenceController.text.trim()),
            child: Text(l10n.confirmPaymentApproval),
          ),
        ],
      ),
    );
    referenceController.dispose();
    if (reference == null || reference.isEmpty || !mounted) return;

    final confirmed = await confirmDialog(
      context,
      title: l10n.confirmPaymentApproval,
      message:
          '${l10n.company}: ${payment.companyName ?? payment.companyId}\n'
          '${l10n.amount}: ${payment.formattedAmount}\n'
          '${l10n.reference}: $reference',
      confirmLabel: l10n.approvePayment,
    );
    if (!confirmed || !mounted) return;

    setState(() => _approvingId = payment.id);
    try {
      await ref
          .read(adminPricingServiceProvider)
          .approvePayment(
            paymentId: payment.id,
            providerReference: reference,
            expectedAmountMinor: payment.amountMinor,
            currency: payment.currency,
          );
      if (mounted) showSuccessSnack(context, l10n.paymentApproved);
      ref.invalidate(_pendingPaymentsProvider);
      ref.invalidate(_recentPaymentsProvider);
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _approvingId = null);
    }
  }

  Widget _paymentTile(AdminPaymentRecord payment, SubscriptionPrice? price) {
    final l10n = AppLocalizations.of(context);
    final mismatch = price != null && payment.amountMinor != price.amountMinor;
    return AppSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l10n.company}: ${payment.companyName ?? payment.companyId}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              StatusChip(status: payment.status, dense: true),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('${l10n.amount}: ${payment.formattedAmount}'),
          Text('${l10n.plan}: ${payment.planId}'),
          Text('${l10n.method}: ${StatusChip.label(payment.method)}'),
          Text('${l10n.reference}: ${payment.providerReference ?? '-'}'),
          Text('${l10n.status}: ${StatusChip.label(payment.status)}'),
          Text('${l10n.date}: ${_when(payment.createdAt)}'),
          if (payment.isPending) Text(l10n.paymentPending),
          if (mismatch)
            Text(
              l10n.amountMismatch,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (payment.isPending) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              onPressed: _approvingId == payment.id
                  ? null
                  : () => _approve(payment, price),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(l10n.approvePayment),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final priceAsync = ref.watch(_currentPriceProvider);
    final price = priceAsync.value;

    return AppScaffold(
      title: l10n.adminPricing,
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          AsyncView(
            value: priceAsync,
            onRetry: () => ref.invalidate(_currentPriceProvider),
            builder: (current) => AppSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          current?.planName ?? l10n.plan,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      StatusChip(
                        status: current != null && current.hasUpcomingPrice
                            ? 'SCHEDULED'
                            : 'ACTIVE',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (current == null)
                    Text(l10n.authorizationRequired)
                  else ...[
                    Text(
                      '${l10n.applicablePrice} • ${l10n.date}: '
                      '${_when(current.effectiveFrom)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      current.formattedAmount,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text('${l10n.currentPrice}: ${current.formattedAmount}'),
                    Text('${l10n.currency}: ${current.currency}'),
                    if (current.hasUpcomingPrice)
                      Text(
                        '${l10n.nextPrice}: ${current.formattedNextAmount} • '
                        '${_when(current.nextEffectiveFrom!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ],
              ),
            ),
          ),
          SectionHeader(title: l10n.newAmount),
          AppSectionCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextFormField(
                    controller: _amountController,
                    label: l10n.newAmount,
                    hint: '1500.00',
                    prefixText: '₹',
                    decimal: true,
                    validator: (value) {
                      try {
                        return parseRupeesToMinor(value ?? '') <= 0
                            ? l10n.mustBeGreaterThanZero
                            : null;
                      } on FormatException catch (error) {
                        return error.message;
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: _pickEffectiveAt,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      _effectiveAt == null
                          ? l10n.effectiveDate
                          : '${l10n.effectiveDate}: ${_when(_effectiveAt!)}',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: 'INR',
                    decoration: InputDecoration(
                      labelText: l10n.currency,
                      helperText: 'Locked to INR by platform policy',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'INR', child: Text('INR')),
                    ],
                    onChanged: null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextFormField(
                    controller: _noteController,
                    label: l10n.noteOptional,
                    validator: (_) => null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _saving ? null : _savePrice,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(l10n.savePrice),
                  ),
                ],
              ),
            ),
          ),
          SectionHeader(title: l10n.priceHistory),
          AsyncView(
            value: ref.watch(_priceHistoryProvider),
            onRetry: () => ref.invalidate(_priceHistoryProvider),
            isEmpty: (list) => list.isEmpty,
            emptyMessage: l10n.noPriceHistory,
            builder: (list) => Column(
              children: [
                for (final change in list)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.history),
                    title: Text(
                      '${change.formattedAmount} • ${l10n.date}: '
                      '${_when(change.effectiveFrom)}',
                    ),
                    subtitle: Text(
                      '${l10n.previousAmount}: '
                      '${change.formattedPreviousAmount ?? '-'}\n'
                      '${l10n.updatedBy}: ${change.actor} • '
                      '${_when(change.changedAt)}',
                    ),
                    isThreeLine: true,
                  ),
              ],
            ),
          ),
          SectionHeader(
            title: l10n.pendingPayments,
            action: Text(l10n.requestRecorded),
          ),
          AsyncView(
            value: ref.watch(_pendingPaymentsProvider),
            onRetry: () => ref.invalidate(_pendingPaymentsProvider),
            isEmpty: (list) => list.isEmpty,
            emptyMessage: l10n.noPendingPayments,
            builder: (list) => Column(
              children: [
                for (final payment in list) _paymentTile(payment, price),
              ],
            ),
          ),
          SectionHeader(title: l10n.recentPayments),
          AsyncView(
            value: ref.watch(_recentPaymentsProvider),
            onRetry: () => ref.invalidate(_recentPaymentsProvider),
            isEmpty: (list) => list.isEmpty,
            emptyMessage: l10n.noPendingPayments,
            builder: (list) => Column(
              children: [
                for (final payment in list) _paymentTile(payment, price),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
