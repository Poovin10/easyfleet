import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'company_service.dart';
import 'supabase_data_source.dart';
import 'supabase_tables.dart';

final adminPricingServiceProvider = Provider<AdminPricingService>((ref) {
  return AdminPricingService(ref.watch(supabaseClientProvider));
});

/// Platform-admin pricing and payment approval. Every mutation carries a
/// client-generated idempotency key; the server owns the authoritative price
/// snapshot, so the app never proposes an amount for a payment request.
class AdminPricingService {
  AdminPricingService(this._client);

  final SupabaseClient _client;

  /// Fail closed: only an explicit server-side `true` grants admin UI access.
  Future<bool> isAdmin() async {
    final result = await _client.rpc<dynamic>(RpcNames.isPlatformPricingAdmin);
    return boolean(result);
  }

  Future<SubscriptionPrice?> currentPrice({
    String planId = defaultSubscriptionPlanId,
  }) async {
    final result = await _client.rpc<dynamic>(
      RpcNames.getSubscriptionPricing,
      params: {'p_plan_id': planId},
    );
    final row = _firstRow(result);
    return row == null ? null : SubscriptionPrice.fromJson(row);
  }

  /// Returns the id of the created pricing-history row.
  Future<String> setPrice({
    required String planId,
    required int amountMinor,
    required String currency,
    required DateTime effectiveFrom,
    String? idempotencyKey,
    String? note,
  }) async {
    final result = await _client.rpc<dynamic>(
      RpcNames.setSubscriptionPricing,
      params: setPriceParams(
        planId: planId,
        amountMinor: amountMinor,
        currency: currency,
        effectiveFrom: effectiveFrom,
        idempotencyKey: idempotencyKey ?? newId(),
        note: note,
      ),
    );
    return result.toString();
  }

  Future<List<SubscriptionPriceChange>> history({
    String planId = defaultSubscriptionPlanId,
    int limit = 50,
  }) async {
    final result = await _client.rpc<dynamic>(
      RpcNames.listSubscriptionPricingHistory,
      params: historyParams(planId: planId, limit: limit),
    );
    return _rows(result).map(SubscriptionPriceChange.fromJson).toList();
  }

  Future<List<AdminPaymentRecord>> payments({
    String? status,
    int limit = 50,
  }) async {
    final result = await _client.rpc<dynamic>(
      RpcNames.listAdminPayments,
      params: paymentsParams(status: status, limit: limit),
    );
    return _rows(result).map(AdminPaymentRecord.fromJson).toList();
  }

  /// Approves a PENDING payment. [expectedAmountMinor] is read from the
  /// authoritative server price, never from a user-entered amount.
  /// Returns the activated subscription id.
  Future<String> approvePayment({
    required String paymentId,
    required String providerReference,
    required int expectedAmountMinor,
    required String currency,
    String? idempotencyKey,
    String? notes,
  }) async {
    final result = await _client.rpc<dynamic>(
      RpcNames.approveSubscriptionPayment,
      params: approvePaymentParams(
        paymentId: paymentId,
        providerReference: providerReference,
        expectedAmountMinor: expectedAmountMinor,
        currency: currency,
        idempotencyKey: idempotencyKey ?? newId(),
        notes: notes,
      ),
    );
    return result.toString();
  }

  /// Pure builders so RPC payloads can be asserted in unit tests.
  static Map<String, dynamic> setPriceParams({
    required String planId,
    required int amountMinor,
    required String currency,
    required DateTime effectiveFrom,
    required String idempotencyKey,
    String? note,
  }) {
    return <String, dynamic>{
      'p_plan_id': planId,
      'p_amount_minor': amountMinor,
      'p_currency': currency,
      'p_effective_from': effectiveFrom.toUtc().toIso8601String(),
      'p_idempotency_key': idempotencyKey,
      'p_note': note,
    };
  }

  static Map<String, dynamic> approvePaymentParams({
    required String paymentId,
    required String providerReference,
    required int expectedAmountMinor,
    required String currency,
    required String idempotencyKey,
    String? notes,
  }) {
    return <String, dynamic>{
      'p_payment_id': paymentId,
      'p_provider_reference': providerReference,
      'p_expected_amount_minor': expectedAmountMinor,
      'p_currency': currency,
      'p_idempotency_key': idempotencyKey,
      'p_notes': notes,
    };
  }

  static Map<String, dynamic> historyParams({
    required String planId,
    required int limit,
  }) {
    return <String, dynamic>{'p_plan_id': planId, 'p_limit': limit};
  }

  static Map<String, dynamic> paymentsParams({
    required String? status,
    required int limit,
  }) {
    return <String, dynamic>{'p_status': status, 'p_limit': limit};
  }

  static List<Map<String, dynamic>> _rows(Object? value) {
    if (value is List) {
      return value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }
    if (value is Map) {
      return [Map<String, dynamic>.from(value)];
    }
    return const [];
  }

  static Map<String, dynamic>? _firstRow(Object? value) {
    final rows = _rows(value);
    return rows.isEmpty ? null : rows.first;
  }
}
