import 'package:easyfleet_domain/easyfleet_domain.dart';
import 'package:easyfleet_network/easyfleet_network.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('pricing RPC contract', () {
    test('uses the exact backend RPC names', () {
      expect(
        RpcNames.isPlatformPricingAdmin,
        'easyfleet_is_platform_pricing_admin',
      );
      expect(
        RpcNames.getSubscriptionPricing,
        'easyfleet_get_subscription_pricing',
      );
      expect(
        RpcNames.setSubscriptionPricing,
        'easyfleet_set_subscription_pricing',
      );
      expect(
        RpcNames.listSubscriptionPricingHistory,
        'easyfleet_list_subscription_pricing_history',
      );
      expect(
        RpcNames.requestSubscriptionPayment,
        'easyfleet_request_subscription_payment',
      );
      expect(
        RpcNames.approveSubscriptionPayment,
        'easyfleet_approve_subscription_payment',
      );
      expect(RpcNames.listAdminPayments, 'easyfleet_list_admin_payments');
    });

    test('price change params carry integer minor units and UTC date', () {
      final params = AdminPricingService.setPriceParams(
        planId: 'TRANSPORTER_MONTHLY',
        amountMinor: 150000,
        currency: 'INR',
        effectiveFrom: DateTime.utc(2026, 12, 1, 5, 30),
        idempotencyKey: 'key-1',
        note: 'Board approved',
      );

      expect(params, {
        'p_plan_id': 'TRANSPORTER_MONTHLY',
        'p_amount_minor': 150000,
        'p_currency': 'INR',
        'p_effective_from': '2026-12-01T05:30:00.000Z',
        'p_idempotency_key': 'key-1',
        'p_note': 'Board approved',
      });
      expect(params['p_amount_minor'], isA<int>());
    });

    test('approval params send the server-derived expected amount', () {
      final params = AdminPricingService.approvePaymentParams(
        paymentId: 'payment-1',
        providerReference: 'UPI-123',
        expectedAmountMinor: 150000,
        currency: 'INR',
        idempotencyKey: 'key-2',
      );

      expect(params['p_payment_id'], 'payment-1');
      expect(params['p_provider_reference'], 'UPI-123');
      expect(params['p_expected_amount_minor'], 150000);
      expect(params['p_currency'], 'INR');
      expect(params['p_idempotency_key'], 'key-2');
    });

    test('payment request params never contain a client amount', () {
      final params = SubscriptionService.paymentRequestParams(
        companyId: 'company-1',
        planId: 'TRANSPORTER_MONTHLY',
        method: 'UPI',
        providerReference: 'UPI-123',
        notes: null,
        idempotencyKey: 'key-3',
      );

      expect(params['p_company_id'], 'company-1');
      expect(params['p_plan_id'], 'TRANSPORTER_MONTHLY');
      expect(params['p_method'], 'UPI');
      expect(params['p_provider_reference'], 'UPI-123');
      expect(params['p_idempotency_key'], 'key-3');
      for (final forbidden in [
        'amount',
        'amount_minor',
        'p_amount',
        'p_amount_minor',
        'p_currency',
      ]) {
        expect(params.containsKey(forbidden), isFalse, reason: forbidden);
      }
    });

    test('list params use the documented defaults', () {
      expect(
        AdminPricingService.historyParams(
          planId: 'TRANSPORTER_MONTHLY',
          limit: 50,
        ),
        {'p_plan_id': 'TRANSPORTER_MONTHLY', 'p_limit': 50},
      );
      expect(AdminPricingService.paymentsParams(status: 'PENDING', limit: 20), {
        'p_status': 'PENDING',
        'p_limit': 20,
      });
    });
  });

  group('marketplace location sanitization', () {
    test('escapes PostgREST and LIKE metacharacters', () {
      expect(
        sanitizePostgrestLike(r'Chennai,%_,().:'),
        r'Chennai\,\%\_\,\(\)\.\:',
      );
      expect(sanitizePostgrestLike('  Kochi  '), 'Kochi');
      expect(postgrestLikeContains('Kerala'), '%Kerala%');
      expect(postgrestLikeContains(r'a,b'), r'%a\,b%');
    });

    test('wildcards in input cannot become query conditions', () {
      final pattern = postgrestLikeContains('x.or(id.gt.0)');
      expect(pattern, isNot(contains('.or(')));
      expect(pattern, contains(r'\(id\.gt\.0\)'));
    });
  });

  group('minor-unit money helpers', () {
    test('formats without locale assumptions', () {
      expect(formatMoneyMinor(150000), '1,500.00 INR');
      expect(formatMoneyMinor(4999, 'USD'), '49.99 USD');
      expect(formatMoneyMinor(0), '0.00 INR');
      expect(formatMoneyMinor(-150050), '-1,500.50 INR');
      expect(formatMoneyMinor(123456789), '1,234,567.89 INR');
    });

    test('converts rupee strings to integer paise', () {
      expect(parseRupeesToMinor('1500'), 150000);
      expect(parseRupeesToMinor('1500.5'), 150050);
      expect(() => parseRupeesToMinor(' 1,500.00 '), throwsFormatException);
      expect(() => parseRupeesToMinor('12.345'), throwsFormatException);
      expect(() => parseRupeesToMinor('-10'), throwsFormatException);
    });
  });

  group('defensive admin row parsing', () {
    test('SubscriptionPrice tolerates string amounts and upcoming price', () {
      final price = SubscriptionPrice.fromJson({
        'plan_id': 'TRANSPORTER_MONTHLY',
        'amount_minor': '150000',
        'currency': 'inr',
        'effective_from': '2026-11-01T00:00:00Z',
        'duration_days': '30',
        'next_amount_minor': '175000',
        'next_currency': 'INR',
        'next_effective_from': '2026-12-01T00:00:00Z',
      });
      expect(price.amountMinor, 150000);
      expect(price.currency, 'INR');
      expect(price.formattedAmount, '1,500.00 INR');
      expect(price.hasUpcomingPrice, isTrue);
      expect(price.formattedNextAmount, '1,750.00 INR');
    });

    test('payment rows retain the server price snapshot', () {
      final payment = PaymentTransaction.fromJson({
        'id': 'p1',
        'company_id': 'c1',
        'purpose': 'SUBSCRIPTION',
        'amount_inr': '1500',
        'amount_minor': '150000',
        'currency': 'inr',
        'plan_id': 'TRANSPORTER_MONTHLY',
        'status': 'PENDING',
        'price_effective_from': '2026-11-01T00:00:00Z',
      });
      expect(payment.amountMinor, 150000);
      expect(payment.currency, 'INR');
      expect(payment.planId, 'TRANSPORTER_MONTHLY');
      expect(payment.isPending, isTrue);
      expect(payment.formattedAmount, '1,500.00 INR');
      expect(payment.priceEffectiveFrom, isNotNull);
    });

    test('admin payments and history rows parse joined/string fields', () {
      final payment = AdminPaymentRecord.fromJson({
        'id': 'pay-1',
        'company_id': 'c1',
        'companies': {'name': 'Test Co'},
        'amount_minor': '150000',
        'status': 'pending',
        'method': 'UPI',
        'provider_reference': 'UPI-42',
        'created_at': '2026-11-01T00:00:00Z',
      });
      expect(payment.companyName, 'Test Co');
      expect(payment.isPending, isTrue);
      expect(payment.formattedAmount, '1,500.00 INR');

      final change = SubscriptionPriceChange.fromJson({
        'id': 'h1',
        'amount_minor': 175000,
        'previous_amount_minor': 150000,
        'changed_by': 'user-1',
        'changed_by_name': 'Office Admin',
        'effective_from': '2026-12-01T00:00:00Z',
        'created_at': '2026-11-29T10:00:00Z',
      });
      expect(change.actor, 'Office Admin');
      expect(change.formattedPreviousAmount, '1,500.00 INR');
    });
  });
}
