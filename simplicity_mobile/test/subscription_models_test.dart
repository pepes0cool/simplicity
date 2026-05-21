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
          'description': 'Great for consistent training',
          'display_order': 2,
          'highlight_badge': 'Popular',
          'is_active': true,
          'status': 'INACTIVE',
          'currency': 'USD',
          'latest_subscription_status': 'PENDING',
          'payment': {'status': 'PENDING', 'currency': 'VND'},
        });

        expect(plan.isActive, isFalse);
        expect(plan.description, 'Great for consistent training');
        expect(plan.displayOrder, 2);
        expect(plan.highlightBadge, 'Popular');
        expect(plan.isAvailable, isTrue);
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

  group('CheckoutSession', () {
    test('parses checkout pricing when backend returns discount details', () {
      final session = CheckoutSession.fromMap({
        'payment_id': 91,
        'subscription_id': 12,
        'payment_provider': 'PAYOS',
        'payment_url': 'https://pay.payos.vn/example',
        'amount': 199000,
        'currency': 'VND',
        'status': 'PENDING',
        'pricing': {
          'catalog_amount': 299000,
          'discount_amount': 100000,
          'discount_percent': 33,
          'final_amount': 199000,
          'catalog_currency': 'VND',
          'billing_currency': 'VND',
          'voucher_applied': true,
          'voucher_code': 'SAVE33',
        },
      });

      expect(session.paymentProvider, 'PAYOS');
      expect(session.pricing.catalogAmount, 299000);
      expect(session.pricing.discountAmount, 100000);
      expect(session.pricing.discountPercent, 33);
      expect(session.pricing.finalAmount, 199000);
      expect(session.pricing.voucherApplied, isTrue);
      expect(session.pricing.voucherCode, 'SAVE33');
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

    test(
      'active Plus subscription grants premium feature access even if feature map is missing',
      () {
        final snapshot = EntitlementsSnapshot.fromMap({
          'consumer_tier': 'PLUS',
          'role': 'USER',
          'subscription': {
            'has_active_subscription': true,
            'tier': 'PLUS',
            'status': 'ACTIVE',
            'auto_renew': true,
          },
          'features': <String, dynamic>{},
        });

        expect(snapshot.hasFeatureAccess('ai_meal_generation'), isTrue);
      },
    );

    test('free users do not have AI personalization apply by default', () {
      final snapshot = EntitlementsSnapshot.fromMap({
        'consumer_tier': 'FREE',
        'role': 'USER',
        'subscription': {
          'has_active_subscription': false,
          'tier': 'FREE',
          'status': 'INACTIVE',
          'auto_renew': false,
        },
        'features': <String, dynamic>{},
      });

      expect(snapshot.hasFeatureAccess('ai_personalization_apply'), isFalse);
    });
  });
}
