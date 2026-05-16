import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/subscription.dart';

void main() {
  group('SubscriptionPlan', () {
    test(
      'detects pending checkout from latest subscription and payment state',
      () {
        final plan = SubscriptionPlan.fromMap({
          'id': 1,
          'name': 'Plus Monthly',
          'price': 19.99,
          'billing_cycle': 'MONTHLY',
          'features': ['ai_plan_generation'],
          'status': 'INACTIVE',
          'currency': 'USD',
          'latest_subscription_status': 'PENDING',
          'payment': {'status': 'PENDING', 'currency': 'VND'},
        });

        expect(plan.isActive, isFalse);
        expect(plan.hasPendingCheckout, isTrue);
      },
    );

    test('does not mark expired subscription as pending checkout', () {
      final plan = SubscriptionPlan.fromMap({
        'id': 1,
        'name': 'Plus Monthly',
        'price': 19.99,
        'billing_cycle': 'MONTHLY',
        'features': ['ai_plan_generation'],
        'status': 'INACTIVE',
        'currency': 'USD',
        'latest_subscription_status': 'ACTIVE',
        'payment': {'status': 'COMPLETED', 'currency': 'VND'},
      });

      expect(plan.hasPendingCheckout, isFalse);
    });
  });

  group('CheckoutSessionCreateRequest', () {
    test('includes voucher code only when provided', () {
      expect(const CheckoutSessionCreateRequest(planId: 7).toMap(), {
        'plan_id': 7,
        'payment_provider': 'VNPAY',
      });

      expect(
        const CheckoutSessionCreateRequest(
          planId: 7,
          voucherCode: ' ADMIN100 ',
        ).toMap(),
        {'plan_id': 7, 'payment_provider': 'VNPAY', 'voucher_code': 'ADMIN100'},
      );
    });
  });

  group('EntitlementsSnapshot', () {
    test('credits still grant feature access', () {
      final snapshot = EntitlementsSnapshot.fromMap({
        'consumer_tier': 'FREE',
        'role': 'USER',
        'subscription': {
          'has_active_subscription': false,
          'tier': 'FREE',
          'status': 'INACTIVE',
          'auto_renew': false,
        },
        'features': {
          'ai_plan_generation': {
            'display_name': 'AI Plan Generation',
            'description': 'Generate AI plans',
            'enabled': false,
            'source_types': ['VOUCHER'],
            'remaining_credits': 2,
          },
        },
      });

      expect(snapshot.isPlus, isFalse);
      expect(snapshot.hasFeatureAccess('ai_plan_generation'), isTrue);
      expect(snapshot.creditFeatures, hasLength(1));
      expect(snapshot.creditFeatures.first.remainingCredits, 2);
    });
  });
}
