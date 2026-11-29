import 'parse.dart';

/// Formats an integer amount in minor units without locale assumptions.
///
/// `formatMoneyMinor(150000, 'INR')` -> `1,500.00 INR`. Grouping is by three
/// digits and the two-decimal suffix is fixed, so the output never depends on
/// the device locale (and never goes through a floating point round-trip).
String formatMoneyMinor(int amountMinor, [String currency = 'INR']) {
  final sign = amountMinor.isNegative ? '-' : '';
  final digits = (amountMinor.abs() ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  final minor = (amountMinor.abs() % 100).toString().padLeft(2, '0');
  return '$sign$grouped.$minor ${currency.trim().toUpperCase()}';
}

/// Converts a rupee string to integer paise using string arithmetic only.
/// Client code never sends a floating point amount to a payment RPC.
int parseRupeesToMinor(String raw) {
  final match = RegExp(r'^(\d{1,12})(?:\.(\d{1,2}))?$').firstMatch(raw.trim());
  if (match == null) {
    throw const FormatException(
      'Enter an amount in rupees with at most two decimal places',
    );
  }
  final rupees = int.parse(match.group(1)!);
  final paise = int.parse((match.group(2) ?? '0').padRight(2, '0'));
  return rupees * 100 + paise;
}

/// Row from `public.subscription_plans`.
class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.priceInr,
    required this.durationDays,
    this.currency = 'INR',
    this.priceMinor,
    this.priceEffectiveFrom,
    this.nextPriceMinor,
    this.nextEffectiveFrom,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> j) {
    final priceInr = dbl(j['price_inr']) ?? 0;
    return SubscriptionPlan(
      id: strReq(j['id']),
      name: strReq(j['name']),
      priceInr: priceInr,
      durationDays: integer(j['duration_days']) ?? 30,
      currency: strReq(j['currency'], 'INR').toUpperCase(),
      priceMinor:
          integer(j['price_minor']) ??
          integer(j['amount_minor']) ??
          (priceInr * 100).round(),
      priceEffectiveFrom:
          dt(j['price_effective_from']) ?? dt(j['effective_from']),
      nextPriceMinor:
          integer(j['next_price_minor']) ?? integer(j['next_amount_minor']),
      nextEffectiveFrom: dt(j['next_effective_from']),
    );
  }

  final String id;
  final String name;
  final double priceInr;
  final int durationDays;
  final String currency;

  /// Immutable price snapshot in minor units, parsed from the authoritative
  /// pricing RPC when present. The legacy major-unit field stays untouched.
  final int? priceMinor;
  final DateTime? priceEffectiveFrom;
  final int? nextPriceMinor;
  final DateTime? nextEffectiveFrom;

  bool get hasUpcomingPrice => nextPriceMinor != null;
}

/// Row from `public.company_subscriptions`.
class CompanySubscription {
  const CompanySubscription({
    required this.id,
    required this.companyId,
    required this.planId,
    required this.status,
    required this.startedAt,
    required this.validUntil,
  });

  factory CompanySubscription.fromJson(Map<String, dynamic> j) =>
      CompanySubscription(
        id: strReq(j['id']),
        companyId: strReq(j['company_id']),
        planId: strReq(j['plan_id']),
        status: strReq(j['status'], 'TRIAL'),
        startedAt: dtReq(j['started_at']),
        validUntil: dtReq(j['valid_until']),
      );

  final String id;
  final String companyId;
  final String planId;
  final String status;
  final DateTime startedAt;
  final DateTime validUntil;

  bool get isValid =>
      (status == 'TRIAL' || status == 'ACTIVE') &&
      validUntil.isAfter(DateTime.now());

  bool get isTrial => status == 'TRIAL';

  int get daysRemaining => validUntil.difference(DateTime.now()).inDays;
}

/// Row from `public.payment_transactions`.
class PaymentTransaction {
  const PaymentTransaction({
    required this.id,
    required this.companyId,
    required this.purpose,
    required this.amountInr,
    required this.method,
    required this.status,
    this.providerReference,
    this.notes,
    this.createdAt,
    this.amountMinor,
    this.currency = 'INR',
    this.planId,
    this.priceEffectiveFrom,
  });

  factory PaymentTransaction.fromJson(Map<String, dynamic> j) {
    final amountInr = dbl(j['amount_inr']) ?? 0;
    return PaymentTransaction(
      id: strReq(j['id']),
      companyId: strReq(j['company_id']),
      purpose: strReq(j['purpose']),
      amountInr: amountInr,
      method: strReq(j['method'], 'MANUAL'),
      status: strReq(j['status'], 'CAPTURED'),
      providerReference: str(j['provider_reference']),
      notes: str(j['notes']),
      createdAt: dt(j['created_at']),
      amountMinor:
          integer(j['amount_minor']) ??
          integer(j['amount_minor_snapshot']) ??
          (amountInr * 100).round(),
      currency: strReq(j['currency'], 'INR').toUpperCase(),
      planId: str(j['plan_id']),
      priceEffectiveFrom:
          dt(j['price_effective_from']) ?? dt(j['effective_from']),
    );
  }

  final String id;
  final String companyId;
  final String purpose;
  final double amountInr;
  final String method;
  final String status;
  final String? providerReference;
  final String? notes;
  final DateTime? createdAt;

  /// Server-snapshot price in minor units. Never recomputed on the client:
  /// the amount agreed at request time is what the office verifies.
  final int? amountMinor;
  final String currency;
  final String? planId;
  final DateTime? priceEffectiveFrom;

  bool get isPending => status.toUpperCase() == 'PENDING';

  String get formattedAmount => formatMoneyMinor(amountMinor ?? 0, currency);
}

/// Row from `public.notifications`.
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.companyId,
    this.data = const {},
    this.readAt,
    required this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> j) => NotificationItem(
    id: strReq(j['id']),
    kind: strReq(j['kind']),
    title: strReq(j['title']),
    body: strReq(j['body']),
    companyId: str(j['company_id']),
    data: jsonMap(j['data']),
    readAt: dt(j['read_at']),
    createdAt: dtReq(j['created_at']),
  );

  final String id;
  final String kind;
  final String title;
  final String body;
  final String? companyId;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;
}
