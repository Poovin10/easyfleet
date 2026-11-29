import 'billing_models.dart';
import 'parse.dart';

/// Default plan governed by the platform pricing admins.
const String defaultSubscriptionPlanId = 'TRANSPORTER_MONTHLY';

DateTime _epoch() => DateTime.fromMillisecondsSinceEpoch(0);

/// Authoritative price row returned by
/// `easyfleet_get_subscription_pricing`. Money is always integer minor units.
class SubscriptionPrice {
  const SubscriptionPrice({
    required this.planId,
    required this.planName,
    required this.currency,
    required this.amountMinor,
    required this.amount,
    required this.effectiveFrom,
    required this.durationDays,
    this.nextAmountMinor,
    this.nextCurrency,
    this.nextEffectiveFrom,
  });

  factory SubscriptionPrice.fromJson(Map<String, dynamic> j) {
    final amountMinor =
        integer(j['amount_minor']) ?? ((dbl(j['amount']) ?? 0) * 100).round();
    return SubscriptionPrice(
      planId: strReq(j['plan_id'], defaultSubscriptionPlanId),
      planName: strReq(j['plan_name'], 'Transporter Monthly'),
      currency: strReq(j['currency'], 'INR').toUpperCase(),
      amountMinor: amountMinor,
      amount: dbl(j['amount']) ?? amountMinor / 100,
      effectiveFrom: dt(j['effective_from']) ?? _epoch(),
      durationDays: integer(j['duration_days']) ?? 30,
      nextAmountMinor: integer(j['next_amount_minor']),
      nextCurrency: str(j['next_currency'])?.toUpperCase(),
      nextEffectiveFrom: dt(j['next_effective_from']),
    );
  }

  final String planId;
  final String planName;
  final String currency;
  final int amountMinor;
  final double amount;
  final DateTime effectiveFrom;
  final int durationDays;
  final int? nextAmountMinor;
  final String? nextCurrency;
  final DateTime? nextEffectiveFrom;

  bool get hasUpcomingPrice => nextAmountMinor != null;

  String get formattedAmount => formatMoneyMinor(amountMinor, currency);

  String? get formattedNextAmount => nextAmountMinor == null
      ? null
      : formatMoneyMinor(nextAmountMinor!, nextCurrency ?? currency);
}

/// A row from `easyfleet_list_subscription_pricing_history`.
class SubscriptionPriceChange {
  const SubscriptionPriceChange({
    required this.id,
    required this.planId,
    required this.amountMinor,
    this.previousAmountMinor,
    required this.currency,
    required this.effectiveFrom,
    required this.changedBy,
    this.changedByName,
    required this.changedAt,
    this.note,
  });

  factory SubscriptionPriceChange.fromJson(Map<String, dynamic> j) {
    final effectiveFrom = dt(j['effective_from']) ?? _epoch();
    return SubscriptionPriceChange(
      id: strReq(j['id']),
      planId: strReq(j['plan_id'], defaultSubscriptionPlanId),
      amountMinor:
          integer(j['amount_minor']) ?? ((dbl(j['amount']) ?? 0) * 100).round(),
      previousAmountMinor: integer(j['previous_amount_minor']),
      currency: strReq(j['currency'], 'INR').toUpperCase(),
      effectiveFrom: effectiveFrom,
      changedBy: strReq(j['changed_by']),
      changedByName:
          str(j['changed_by_name']) ?? str(j['changed_by_display_name']),
      changedAt: dt(j['created_at']) ?? dt(j['changed_at']) ?? effectiveFrom,
      note: str(j['note']),
    );
  }

  final String id;
  final String planId;
  final int amountMinor;
  final int? previousAmountMinor;
  final String currency;
  final DateTime effectiveFrom;
  final String changedBy;
  final String? changedByName;
  final DateTime changedAt;
  final String? note;

  /// Prefer a joined display name, fall back to the immutable actor id.
  String get actor => changedByName ?? changedBy;

  String get formattedAmount => formatMoneyMinor(amountMinor, currency);

  String? get formattedPreviousAmount => previousAmountMinor == null
      ? null
      : formatMoneyMinor(previousAmountMinor!, currency);
}

/// A row from `easyfleet_list_admin_payments`.
class AdminPaymentRecord {
  const AdminPaymentRecord({
    required this.id,
    required this.companyId,
    this.companyName,
    required this.planId,
    required this.amountMinor,
    required this.currency,
    required this.status,
    required this.method,
    this.providerReference,
    this.notes,
    required this.createdAt,
    this.approvedAt,
    this.subscriptionId,
  });

  factory AdminPaymentRecord.fromJson(Map<String, dynamic> j) {
    final company = j['companies'];
    final companyName =
        str(j['company_name']) ??
        (company is Map ? str(jsonMap(company)['name']) : null);
    return AdminPaymentRecord(
      id: strReq(j['id']),
      companyId: strReq(j['company_id']),
      companyName: companyName,
      planId: strReq(j['plan_id'], defaultSubscriptionPlanId),
      amountMinor:
          integer(j['amount_minor']) ?? ((dbl(j['amount']) ?? 0) * 100).round(),
      currency: strReq(j['currency'], 'INR').toUpperCase(),
      status: strReq(j['status'], 'PENDING').toUpperCase(),
      method: strReq(j['method'], 'MANUAL'),
      providerReference: str(j['provider_reference']),
      notes: str(j['notes']),
      createdAt: dt(j['created_at']) ?? _epoch(),
      approvedAt: dt(j['approved_at']),
      subscriptionId: str(j['subscription_id']),
    );
  }

  final String id;
  final String companyId;
  final String? companyName;
  final String planId;
  final int amountMinor;
  final String currency;
  final String status;
  final String method;
  final String? providerReference;
  final String? notes;
  final DateTime createdAt;
  final DateTime? approvedAt;
  final String? subscriptionId;

  bool get isPending => status == 'PENDING';

  String get formattedAmount => formatMoneyMinor(amountMinor, currency);
}
