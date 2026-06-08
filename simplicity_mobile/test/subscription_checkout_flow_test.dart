import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/screens/subscription_checkout_screen.dart';

void main() {
  group('subscription checkout activation flow trigger', () {
    test(
      'does not show activation flow when opening an already active plan',
      () {
        final status = _activeStatus();

        expect(
          debugShouldShowConfirmedAccessFlow(
            allowConfirmedAccessFlow: true,
            hasActionInSession: false,
            status: status,
          ),
          isFalse,
        );
      },
    );

    test(
      'shows activation flow when active and checkout/renewal was started in this session',
      () {
        final status = _activeStatus();

        expect(
          debugShouldShowConfirmedAccessFlow(
            allowConfirmedAccessFlow: true,
            hasActionInSession: true,
            status: status,
          ),
          isTrue,
        );
      },
    );

    test('does not show activation flow while payment remains pending', () {
      final status = _pendingStatus();

      expect(
        debugShouldShowConfirmedAccessFlow(
          allowConfirmedAccessFlow: true,
          hasActionInSession: true,
          status: status,
        ),
        isFalse,
      );
    });

    test(
      'does not show activation flow while renewal is still pending on an active plan',
      () {
        final status = _activePendingRenewalStatus();

        expect(
          debugShouldShowConfirmedAccessFlow(
            allowConfirmedAccessFlow: true,
            hasActionInSession: true,
            status: status,
          ),
          isFalse,
        );
      },
    );
  });
}

SubscriptionStatus _activeStatus() {
  return const SubscriptionStatus(
    planId: 1,
    planName: 'Pro',
    billingCycle: 'MONTHLY',
    subscriptionId: 10,
    subscriptionStatus: 'ACTIVE',
    payment: SubscriptionPaymentInfo(currency: 'VND', status: 'COMPLETED'),
    autoRenew: false,
    status: 'ACTIVE',
    currentState: 'ACTIVE',
    hasActiveSubscription: true,
    hasPendingCheckout: false,
    hasPendingRenewal: false,
    canRenew: true,
    renewalRecommended: false,
  );
}

SubscriptionStatus _pendingStatus() {
  return const SubscriptionStatus(
    planId: 1,
    planName: 'Pro',
    billingCycle: 'MONTHLY',
    subscriptionId: 10,
    subscriptionStatus: 'PENDING',
    payment: SubscriptionPaymentInfo(currency: 'VND', status: 'PENDING'),
    autoRenew: true,
    status: 'PENDING',
    currentState: 'PENDING_CHECKOUT',
    hasActiveSubscription: false,
    hasPendingCheckout: true,
    hasPendingRenewal: false,
    canRenew: false,
    renewalRecommended: false,
  );
}

SubscriptionStatus _activePendingRenewalStatus() {
  return const SubscriptionStatus(
    planId: 1,
    planName: 'Pro',
    billingCycle: 'MONTHLY',
    subscriptionId: 10,
    subscriptionStatus: 'ACTIVE',
    payment: SubscriptionPaymentInfo(currency: 'VND', status: 'PENDING'),
    autoRenew: true,
    status: 'ACTIVE',
    currentState: 'RENEWAL_PENDING',
    hasActiveSubscription: true,
    hasPendingCheckout: false,
    hasPendingRenewal: true,
    canRenew: true,
    renewalRecommended: false,
  );
}
