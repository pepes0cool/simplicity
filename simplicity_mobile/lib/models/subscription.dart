library;

class SubscriptionPaymentInfo {
  final int? paymentId;
  final String? paymentProvider;
  final double? amount;
  final String currency;
  final String? status;
  final DateTime? expiresAt;

  const SubscriptionPaymentInfo({
    this.paymentId,
    this.paymentProvider,
    this.amount,
    required this.currency,
    this.status,
    this.expiresAt,
  });

  factory SubscriptionPaymentInfo.fromMap(Map<String, dynamic> map) {
    return SubscriptionPaymentInfo(
      paymentId: _parseInt(map['payment_id']),
      paymentProvider: _parseString(map['payment_provider']),
      amount: _parseDouble(map['amount']),
      currency: _parseString(map['currency']) ?? '',
      status: _parseString(map['status']),
      expiresAt: _parseDateTime(map['expires_at']),
    );
  }
}

class SubscriptionPlan {
  final int id;
  final String name;
  final double price;
  final String billingCycle;
  final List<String> features;
  final String description;
  final int displayOrder;
  final String highlightBadge;
  final bool isAvailable;
  final String status;
  final String currentState;
  final DateTime? endDate;
  final String currency;
  final int? subscriptionId;
  final String? latestSubscriptionStatus;
  final bool autoRenew;
  final bool hasPendingRenewal;
  final bool canRenew;
  final bool renewalRecommended;
  final SubscriptionPaymentInfo? payment;

  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.billingCycle,
    required this.features,
    required this.description,
    required this.displayOrder,
    required this.highlightBadge,
    required this.isAvailable,
    required this.status,
    required this.currentState,
    this.endDate,
    required this.currency,
    this.subscriptionId,
    this.latestSubscriptionStatus,
    required this.autoRenew,
    required this.hasPendingRenewal,
    required this.canRenew,
    required this.renewalRecommended,
    this.payment,
  });

  factory SubscriptionPlan.fromMap(Map<String, dynamic> map) {
    return SubscriptionPlan(
      id: _parseInt(map['id']) ?? 0,
      name: _parseString(map['name']) ?? '',
      price: _parseDouble(map['price']) ?? 0,
      billingCycle: _parseString(map['billing_cycle']) ?? '',
      features: _parseStringList(map['features']),
      description: _parseString(map['description']) ?? '',
      displayOrder: _parseInt(map['display_order']) ?? 0,
      highlightBadge: _parseString(map['highlight_badge']) ?? '',
      isAvailable: map['is_active'] != false,
      status: _parseString(map['status']) ?? 'INACTIVE',
      currentState: _parseString(map['current_state']) ?? 'INACTIVE',
      endDate: _parseDateTime(map['end_date']),
      currency: _parseString(map['currency']) ?? '',
      subscriptionId: _parseInt(map['subscription_id']),
      latestSubscriptionStatus: _parseString(map['latest_subscription_status']),
      autoRenew: map['auto_renew'] == true,
      hasPendingRenewal: map['has_pending_renewal'] == true,
      canRenew: map['can_renew'] == true,
      renewalRecommended: map['renewal_recommended'] == true,
      payment: _parseMap(map['payment']) == null
          ? null
          : SubscriptionPaymentInfo.fromMap(_parseMap(map['payment'])!),
    );
  }

  bool get isActive => status.toUpperCase() == 'ACTIVE';

  bool get hasPendingCheckout {
    final latest = (latestSubscriptionStatus ?? '').toUpperCase();
    final paymentStatus = (payment?.status ?? '').toUpperCase();
    return latest == 'PENDING' && paymentStatus == 'PENDING';
  }
}

class CheckoutSessionCreateRequest {
  final int planId;
  final String paymentProvider;
  final String? voucherCode;

  const CheckoutSessionCreateRequest({
    required this.planId,
    this.paymentProvider = 'VNPAY',
    this.voucherCode,
  });

  Map<String, dynamic> toMap() {
    final data = <String, dynamic>{
      'plan_id': planId,
      'payment_provider': paymentProvider,
    };
    final code = voucherCode?.trim();
    if (code != null && code.isNotEmpty) {
      data['voucher_code'] = code;
    }
    return data;
  }
}

class CheckoutSession {
  final int paymentId;
  final int subscriptionId;
  final String paymentProvider;
  final String paymentUrl;
  final double amount;
  final String currency;
  final String status;
  final CheckoutPricing pricing;
  final DateTime? expiresAt;
  final bool reused;

  const CheckoutSession({
    required this.paymentId,
    required this.subscriptionId,
    required this.paymentProvider,
    required this.paymentUrl,
    required this.amount,
    required this.currency,
    required this.status,
    required this.pricing,
    this.expiresAt,
    required this.reused,
  });

  factory CheckoutSession.fromMap(Map<String, dynamic> map) {
    final amount = _parseDouble(map['amount']) ?? 0;
    final currency = _parseString(map['currency']) ?? '';
    return CheckoutSession(
      paymentId: _parseInt(map['payment_id']) ?? 0,
      subscriptionId: _parseInt(map['subscription_id']) ?? 0,
      paymentProvider: _parseString(map['payment_provider']) ?? '',
      paymentUrl: _parseString(map['payment_url']) ?? '',
      amount: amount,
      currency: currency,
      status: _parseString(map['status']) ?? '',
      pricing: CheckoutPricing.fromMap(
        _parseMap(map['pricing']),
        amount,
        currency,
      ),
      expiresAt: _parseDateTime(map['expires_at']),
      reused: map['reused'] == true,
    );
  }
}

class CheckoutPricing {
  final double catalogAmount;
  final double discountAmount;
  final int discountPercent;
  final double finalAmount;
  final String catalogCurrency;
  final String billingCurrency;
  final bool voucherApplied;
  final String? voucherCode;

  const CheckoutPricing({
    required this.catalogAmount,
    required this.discountAmount,
    required this.discountPercent,
    required this.finalAmount,
    required this.catalogCurrency,
    required this.billingCurrency,
    required this.voucherApplied,
    required this.voucherCode,
  });

  factory CheckoutPricing.fromMap(
    Map<String, dynamic>? map,
    double fallbackAmount,
    String fallbackCurrency,
  ) {
    final source = map ?? const <String, dynamic>{};
    return CheckoutPricing(
      catalogAmount: _parseDouble(source['catalog_amount']) ?? fallbackAmount,
      discountAmount: _parseDouble(source['discount_amount']) ?? 0,
      discountPercent: _parseInt(source['discount_percent']) ?? 0,
      finalAmount: _parseDouble(source['final_amount']) ?? fallbackAmount,
      catalogCurrency: _parseString(source['catalog_currency']) ?? 'USD',
      billingCurrency:
          _parseString(source['billing_currency']) ?? fallbackCurrency,
      voucherApplied: source['voucher_applied'] == true,
      voucherCode: _parseString(source['voucher_code']),
    );
  }
}

class SubscriptionStatus {
  final int planId;
  final String planName;
  final String billingCycle;
  final int? subscriptionId;
  final String subscriptionStatus;
  final SubscriptionPaymentInfo payment;
  final DateTime? endDate;
  final bool autoRenew;
  final String status;
  final String currentState;
  final bool hasActiveSubscription;
  final bool hasPendingCheckout;
  final bool hasPendingRenewal;
  final bool canRenew;
  final bool renewalRecommended;

  const SubscriptionStatus({
    required this.planId,
    required this.planName,
    required this.billingCycle,
    this.subscriptionId,
    required this.subscriptionStatus,
    required this.payment,
    this.endDate,
    required this.autoRenew,
    required this.status,
    required this.currentState,
    required this.hasActiveSubscription,
    required this.hasPendingCheckout,
    required this.hasPendingRenewal,
    required this.canRenew,
    required this.renewalRecommended,
  });

  factory SubscriptionStatus.fromMap(Map<String, dynamic> map) {
    return SubscriptionStatus(
      planId: _parseInt(map['plan_id']) ?? 0,
      planName: _parseString(map['plan_name']) ?? '',
      billingCycle: _parseString(map['billing_cycle']) ?? '',
      subscriptionId: _parseInt(map['subscription_id']),
      subscriptionStatus: _parseString(map['subscription_status']) ?? '',
      payment: SubscriptionPaymentInfo.fromMap(
        _parseMap(map['payment']) ?? const <String, dynamic>{},
      ),
      endDate: _parseDateTime(map['end_date']),
      autoRenew: map['auto_renew'] == true,
      status: _parseString(map['status']) ?? '',
      currentState: _parseString(map['current_state']) ?? 'INACTIVE',
      hasActiveSubscription: map['has_active_subscription'] == true,
      hasPendingCheckout: map['has_pending_checkout'] == true,
      hasPendingRenewal: map['has_pending_renewal'] == true,
      canRenew: map['can_renew'] == true,
      renewalRecommended: map['renewal_recommended'] == true,
    );
  }
}

class EntitlementFeature {
  final String machineName;
  final String displayName;
  final String description;
  final bool enabled;
  final List<String> sourceTypes;
  final DateTime? temporaryUnlockExpiresAt;
  final int remainingCredits;

  const EntitlementFeature({
    required this.machineName,
    required this.displayName,
    required this.description,
    required this.enabled,
    required this.sourceTypes,
    this.temporaryUnlockExpiresAt,
    required this.remainingCredits,
  });

  factory EntitlementFeature.fromMap(
    String machineName,
    Map<String, dynamic> map,
  ) {
    return EntitlementFeature(
      machineName: machineName,
      displayName: _parseString(map['display_name']) ?? machineName,
      description: _parseString(map['description']) ?? '',
      enabled: map['enabled'] == true,
      sourceTypes: _parseStringList(map['source_types']),
      temporaryUnlockExpiresAt: _parseDateTime(
        map['temporary_unlock_expires_at'],
      ),
      remainingCredits: _parseInt(map['remaining_credits']) ?? 0,
    );
  }

  bool get hasTemporaryUnlock => temporaryUnlockExpiresAt != null;

  bool get hasRemainingCredits => remainingCredits > 0;
}

class EntitlementSubscription {
  final bool hasActiveSubscription;
  final String tier;
  final String status;
  final int? subscriptionId;
  final int? planId;
  final String? planName;
  final DateTime? endsAt;
  final bool autoRenew;

  const EntitlementSubscription({
    required this.hasActiveSubscription,
    required this.tier,
    required this.status,
    this.subscriptionId,
    this.planId,
    this.planName,
    this.endsAt,
    required this.autoRenew,
  });

  factory EntitlementSubscription.fromMap(Map<String, dynamic> map) {
    return EntitlementSubscription(
      hasActiveSubscription: map['has_active_subscription'] == true,
      tier: _parseString(map['tier']) ?? 'FREE',
      status: _parseString(map['status']) ?? 'INACTIVE',
      subscriptionId: _parseInt(map['subscription_id']),
      planId: _parseInt(map['plan_id']),
      planName: _parseString(map['plan_name']),
      endsAt: _parseDateTime(map['ends_at']),
      autoRenew: map['auto_renew'] == true,
    );
  }
}

class EntitlementsSnapshot {
  final String consumerTier;
  final String role;
  final EntitlementSubscription subscription;
  final Map<String, EntitlementFeature> features;

  const EntitlementsSnapshot({
    required this.consumerTier,
    required this.role,
    required this.subscription,
    required this.features,
  });

  factory EntitlementsSnapshot.fromMap(Map<String, dynamic> map) {
    final rawFeatures = _parseMap(map['features']) ?? const <String, dynamic>{};
    final features = <String, EntitlementFeature>{};
    rawFeatures.forEach((key, value) {
      final featureMap = _parseMap(value);
      if (featureMap == null) return;
      features[key] = EntitlementFeature.fromMap(key, featureMap);
    });
    return EntitlementsSnapshot(
      consumerTier: _parseString(map['consumer_tier']) ?? 'FREE',
      role: _parseString(map['role']) ?? 'USER',
      subscription: EntitlementSubscription.fromMap(
        _parseMap(map['subscription']) ?? const <String, dynamic>{},
      ),
      features: features,
    );
  }

  bool get isPlus => consumerTier.toUpperCase() == 'PLUS';

  bool get hasProfessionalRole =>
      role.toUpperCase() == 'TRAINER' || role.toUpperCase() == 'NUTRITIONIST';

  String? get professionalRoleLabel {
    switch (role.toUpperCase()) {
      case 'TRAINER':
        return 'Trainer';
      case 'NUTRITIONIST':
        return 'Nutritionist';
      default:
        return null;
    }
  }

  EntitlementFeature? feature(String machineName) => features[machineName];

  bool hasFeatureAccess(String machineName) {
    if (subscription.hasActiveSubscription || isPlus) return true;
    final feature = features[machineName];
    if (feature == null) return false;
    return feature.enabled || feature.remainingCredits > 0;
  }

  List<EntitlementFeature> get temporaryUnlocks {
    final items = features.values
        .where((feature) => feature.temporaryUnlockExpiresAt != null)
        .toList();
    items.sort((left, right) {
      final leftTime = left.temporaryUnlockExpiresAt!;
      final rightTime = right.temporaryUnlockExpiresAt!;
      return leftTime.compareTo(rightTime);
    });
    return items;
  }

  List<EntitlementFeature> get creditFeatures {
    final items = features.values
        .where((feature) => feature.remainingCredits > 0)
        .toList();
    items.sort(
      (left, right) => right.remainingCredits.compareTo(left.remainingCredits),
    );
    return items;
  }
}

class MembershipOverview {
  final List<SubscriptionPlan> plans;
  final EntitlementsSnapshot entitlements;

  const MembershipOverview({required this.plans, required this.entitlements});

  bool get isPlus => entitlements.isPlus;

  String get consumerTier => entitlements.consumerTier;

  String get role => entitlements.role;

  bool get hasProfessionalRole => entitlements.hasProfessionalRole;

  String? get professionalRoleLabel => entitlements.professionalRoleLabel;

  SubscriptionPlan? get activePlan {
    final planId = entitlements.subscription.planId;
    if (planId == null) {
      for (final plan in plans) {
        if (plan.isActive) return plan;
      }
      return null;
    }
    for (final plan in plans) {
      if (plan.id == planId) return plan;
    }
    return null;
  }
}

int? _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value == null) return null;
  return int.tryParse(value.toString());
}

double? _parseDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value == null) return null;
  return double.tryParse(value.toString());
}

String? _parseString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is String) return DateTime.tryParse(value);
  if (value is Map) {
    final valid = value['Valid'] ?? value['valid'];
    if (valid is bool && !valid) return null;
    final raw =
        value['Time'] ??
        value['time'] ??
        value['String'] ??
        value['string'] ??
        value['value'];
    if (raw is String) return DateTime.tryParse(raw);
  }
  return null;
}

List<String> _parseStringList(dynamic value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList(growable: false);
}

Map<String, dynamic>? _parseMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return null;
}
