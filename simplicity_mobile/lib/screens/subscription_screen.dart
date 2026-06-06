import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/screens/ai_onboarding_screen.dart';
import 'package:simplicity_mobile/screens/subscription_checkout_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class SubscriptionScreen extends StatefulWidget {
  final String? requiredFeatureKey;
  final String? sourceLabel;
  final bool autoCloseOnSuccess;

  const SubscriptionScreen({
    super.key,
    this.requiredFeatureKey,
    this.sourceLabel,
    this.autoCloseOnSuccess = false,
  });

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  MembershipOverview? _overview;
  bool _loading = true;
  String? _errorMessage;
  int? _openingPlanId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadOverview());
  }

  Future<void> _loadOverview({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final overview = await ApiService.getMembershipOverview(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load subscription details. Please try again.',
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load subscription details. Please try again.',
        );
      });
    }
  }

  Future<void> _openPlanCheckout(
    MembershipOverview overview,
    SubscriptionPlan plan,
  ) async {
    if (_openingPlanId != null) return;
    setState(() {
      _openingPlanId = plan.id;
      _errorMessage = null;
    });

    final result = await Navigator.of(context).push<SubscriptionCheckoutResult>(
      softFadeSlideRoute(
        SubscriptionCheckoutScreen(
          overview: overview,
          plan: plan,
          requiredFeatureKey: widget.requiredFeatureKey,
          sourceLabel: widget.sourceLabel,
          autoCloseOnSuccess: widget.autoCloseOnSuccess,
        ),
      ),
    );

    if (!mounted) return;
    setState(() => _openingPlanId = null);

    if (result == SubscriptionCheckoutResult.createAiPlan) {
      await Navigator.of(context).push(
        softFadeSlideRoute(const AiOnboardingScreen(archiveCurrentPlan: true)),
      );
      if (!mounted) return;
    } else if (result == SubscriptionCheckoutResult.keepCurrent &&
        widget.autoCloseOnSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    await _loadOverview(forceRefresh: true);
  }

  Future<void> _handleRefresh() => _loadOverview(forceRefresh: true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Plus Membership',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: SafeArea(child: _loading ? _buildLoading() : _buildContent()),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.primary),
    );
  }

  Widget _buildContent() {
    final overview = _overview;
    if (overview == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage ?? 'Unable to load membership details.',
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () => _loadOverview(forceRefresh: true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _handleRefresh,
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          if (widget.sourceLabel != null) _buildLockedFeatureCard(),
          _buildMembershipHero(overview),
          if (_errorMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _buildInlineError(_errorMessage!),
          ],
          if (overview.entitlements.temporaryUnlocks.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildSectionTitle('Temporary unlocks'),
            const SizedBox(height: AppSpacing.sm),
            ...overview.entitlements.temporaryUnlocks.map(_buildUnlockCard),
          ],
          if (overview.entitlements.creditFeatures.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildSectionTitle('Available credits'),
            const SizedBox(height: AppSpacing.sm),
            ...overview.entitlements.creditFeatures.map(_buildCreditCard),
          ],
          const SizedBox(height: AppSpacing.lg),
          _buildSectionTitle('Plans'),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Open a plan to review everything included, choose a gateway, and apply a voucher at checkout.',
            style: AppTextStyles.body.copyWith(color: Colors.white60),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...overview.plans.map((plan) => _buildPlanCard(overview, plan)),
        ],
      ),
    );
  }

  Widget _buildLockedFeatureCard() {
    final sourceLabel = widget.sourceLabel!;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF181214),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This feature is locked right now',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '$sourceLabel uses premium AI access. Choose a plan below to unlock it, or continue using temporary unlocks and credits when available.',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildMembershipHero(MembershipOverview overview) {
    final statusLabel = overview.isPlus ? 'Plus' : 'Free';
    final subscription = overview.entitlements.subscription;
    final currentPlanName = subscription.planName ?? 'Plus membership';
    final statusLine = subscription.hasActiveSubscription
        ? subscription.planName == null
              ? 'Active Plus membership'
              : 'Active on ${subscription.planName}'
        : 'No active Plus subscription';
    final renewalLine = !subscription.hasActiveSubscription
        ? null
        : subscription.autoRenew
        ? 'Auto-renew is on'
        : 'Auto-renew is off';
    final roleLine = overview.professionalRoleLabel == null
        ? 'Pro role: none'
        : 'Pro role: ${overview.professionalRoleLabel}';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.r18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7B0C1F), Color(0xFF291014), Color(0xFF141517)],
        ),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildTierPill(label: 'Free', active: !overview.isPlus),
              const SizedBox(width: AppSpacing.xs),
              _buildTierPill(label: 'Plus', active: overview.isPlus),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            statusLabel,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            statusLine,
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
          if (subscription.hasActiveSubscription) ...[
            const SizedBox(height: AppSpacing.xs),
            _buildStatusChip(
              label: renewalLine == 'Auto-renew is on'
                  ? '$currentPlanName recurring'
                  : '$currentPlanName manual renewal',
              color: renewalLine == 'Auto-renew is on'
                  ? AppColors.success
                  : const Color(0xFFE49822),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            roleLine,
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
          if (renewalLine != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              renewalLine,
              style: AppTextStyles.body.copyWith(color: Colors.white70),
            ),
          ],
          if (subscription.endsAt != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Ends ${_formatDateTime(subscription.endsAt!)}',
              style: AppTextStyles.caption.copyWith(color: Colors.white60),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTierPill({required String label, required bool active}) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: active
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: active ? Colors.white24 : Colors.white10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontWeight: FontWeight.w700,
          color: active ? Colors.white : Colors.white60,
        ),
      ),
    );
  }

  Widget _buildInlineError(String message) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Text(
        message,
        style: AppTextStyles.body.copyWith(color: Colors.white),
      ),
    );
  }

  Widget _buildUnlockCard(EntitlementFeature feature) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadii.lg),
            ),
            child: const Icon(Icons.lock_open_rounded, color: Colors.white),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.displayName,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Unlocked until ${_formatDateTime(feature.temporaryUnlockExpiresAt!)}',
                  style: AppTextStyles.body.copyWith(color: Colors.white70),
                ),
                if (_featureSourceLabel(feature) != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _featureSourceLabel(feature)!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primaryAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreditCard(EntitlementFeature feature) {
    final credits = feature.remainingCredits;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF204529),
              borderRadius: BorderRadius.circular(AppRadii.lg),
            ),
            child: const Icon(Icons.bolt_rounded, color: Colors.white),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.displayName,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '$credits credit${credits == 1 ? '' : 's'} available',
                  style: AppTextStyles.body.copyWith(color: Colors.white70),
                ),
                if (_featureSourceLabel(feature) != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _featureSourceLabel(feature)!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primaryAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(MembershipOverview overview, SubscriptionPlan plan) {
    final planFeatureInfo = plan.features
        .map((featureKey) => overview.entitlements.feature(featureKey))
        .toList(growable: false);
    final isCurrentPlan =
        overview.entitlements.subscription.planId == plan.id || plan.isActive;
    final hasActiveCurrentPlan =
        overview.entitlements.subscription.hasActiveSubscription;
    final checkoutBlockedByCurrentPlan =
        hasActiveCurrentPlan &&
        !isCurrentPlan &&
        !plan.hasPendingCheckout &&
        !plan.hasPendingRenewal;
    final latestStatus = (plan.latestSubscriptionStatus ?? '').toUpperCase();
    final buttonLabel = plan.hasPendingRenewal
        ? 'Continue renewal'
        : plan.hasPendingCheckout
        ? 'Continue checkout'
        : isCurrentPlan
        ? 'Manage plan'
        : checkoutBlockedByCurrentPlan
        ? 'Current plan active'
        : 'Open checkout';
    final stateDescription = _planStateDescription(
      plan,
      isCurrentPlan,
      checkoutBlockedByCurrentPlan: checkoutBlockedByCurrentPlan,
    );
    final isOpening = _openingPlanId == plan.id;
    final isDisabled = isOpening || checkoutBlockedByCurrentPlan;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF141618),
        borderRadius: BorderRadius.circular(AppRadii.r18),
        border: Border.all(
          color: isCurrentPlan
              ? AppColors.primary.withValues(alpha: 0.55)
              : Colors.white10,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: Colors.white,
                      ),
                    ),
                    if (plan.highlightBadge.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      _buildStatusChip(
                        label: plan.highlightBadge.trim(),
                        color: const Color(0xFFE49822),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      _billingLabel(plan.billingCycle),
                      style: AppTextStyles.body.copyWith(color: Colors.white70),
                    ),
                    if (plan.description.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        plan.description.trim(),
                        style: AppTextStyles.body.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      _formatPlanPrice(plan),
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                        color: Colors.white,
                      ),
                    ),
                    if (plan.currency.toUpperCase() == 'USD')
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Charged in VND at checkout.',
                          style: AppTextStyles.caption.copyWith(
                            color: Colors.white54,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (isCurrentPlan)
                _buildStatusChip(
                  label: plan.renewalRecommended ? 'Renew soon' : 'Current',
                  color: plan.renewalRecommended
                      ? const Color(0xFFE49822)
                      : AppColors.primary,
                )
              else if (plan.hasPendingRenewal)
                _buildStatusChip(
                  label: 'Renewal pending',
                  color: const Color(0xFFE49822),
                )
              else if (plan.hasPendingCheckout)
                _buildStatusChip(
                  label: 'Pending',
                  color: const Color(0xFFE49822),
                )
              else if (latestStatus == 'EXPIRED')
                _buildStatusChip(
                  label: 'Expired',
                  color: const Color(0xFF9AA0A6),
                )
              else if (latestStatus == 'FAILED' || latestStatus == 'CANCELED')
                _buildStatusChip(label: 'Retry', color: AppColors.danger),
            ],
          ),
          if (stateDescription != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              stateDescription,
              style: AppTextStyles.body.copyWith(color: Colors.white60),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ...plan.features.asMap().entries.map((entry) {
            final index = entry.key;
            final featureKey = entry.value;
            final featureInfo = planFeatureInfo[index];
            final title =
                featureInfo?.displayName ?? _fallbackFeatureName(featureKey);
            final description = featureInfo?.description;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (description != null &&
                            description.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              description,
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white60,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isDisabled ? null : () => _openPlanCheckout(overview, plan),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: Colors.white10,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
              child: isOpening
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Barlow',
        fontWeight: FontWeight.w700,
        fontSize: 18,
        color: Colors.white,
      ),
    );
  }

  String _billingLabel(String billingCycle) {
    switch (billingCycle.toUpperCase()) {
      case 'MONTHLY':
        return 'Billed monthly';
      case 'YEARLY':
        return 'Billed yearly';
      case 'LIFETIME':
        return 'Lifetime access';
      default:
        return billingCycle.isEmpty
            ? 'Billing provided at checkout'
            : billingCycle;
    }
  }

  String? _planStateDescription(
    SubscriptionPlan plan,
    bool isCurrentPlan, {
    bool checkoutBlockedByCurrentPlan = false,
  }) {
    if (checkoutBlockedByCurrentPlan) {
      return 'Your current plan is already active.';
    }
    switch (plan.currentState.toUpperCase()) {
      case 'RENEWAL_PENDING':
        return 'A renewal payment is open for this plan. Continue it before the checkout window expires.';
      case 'ACTIVE_RENEWAL_DUE':
        if (plan.endDate != null) {
          return 'Your current plan ends on ${_formatDateTime(plan.endDate!)}. Renew now to avoid interruption.';
        }
        return 'Your current plan is due for renewal soon.';
      case 'EXPIRED_RENEWABLE':
        return 'This plan has expired. Renew it to restore access.';
      case 'ACTIVE':
        if (isCurrentPlan && plan.endDate != null) {
          return plan.autoRenew
              ? 'This is your current recurring plan. Access is active until ${_formatDateTime(plan.endDate!)}.'
              : 'This is your current plan. Auto-renew is off and access ends on ${_formatDateTime(plan.endDate!)}.';
        }
        return null;
      default:
        return null;
    }
  }

  String _formatPlanPrice(SubscriptionPlan plan) {
    final amount = plan.price;
    final currency = plan.currency.toUpperCase();
    if (currency == 'USD') {
      return '\$${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2)}';
    }
    if (currency == 'VND') {
      return '${_formatWholeNumber(amount)} VND';
    }
    return amount.truncateToDouble() == amount
        ? '${amount.toStringAsFixed(0)} $currency'
        : '${amount.toStringAsFixed(2)} $currency';
  }

  String _formatWholeNumber(double value) {
    final raw = value.round().toString();
    final buffer = StringBuffer();
    for (var index = 0; index < raw.length; index++) {
      final reversedIndex = raw.length - index;
      buffer.write(raw[index]);
      if (reversedIndex > 1 && reversedIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  String _fallbackFeatureName(String featureKey) {
    switch (featureKey) {
      case 'plus_access':
        return 'Plus access';
      case 'ai_form_check':
        return 'AI form check';
      case 'ai_form_check_history':
        return 'AI form check history';
      case 'ai_plan_generation':
        return 'AI plan generation';
      case 'ai_meal_generation':
        return 'AI meal generation';
      case 'ai_personalization_apply':
        return 'AI personalization apply';
      case 'premium_ai_priority':
        return 'Priority AI processing';
      default:
        return featureKey
            .split('_')
            .where((part) => part.isNotEmpty)
            .map(
              (part) =>
                  '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
            )
            .join(' ');
    }
  }

  String? _featureSourceLabel(EntitlementFeature feature) {
    final sources = feature.sourceTypes
        .map((value) => value.toUpperCase())
        .toSet();
    if (sources.contains('CHALLENGE')) {
      return 'From challenge reward';
    }
    if (sources.contains('VOUCHER')) {
      return 'From voucher';
    }
    if (sources.contains('ADMIN')) {
      return 'From admin grant';
    }
    if (sources.contains('SUBSCRIPTION')) {
      return 'Included with Plus';
    }
    return null;
  }

  String _formatDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final month = _months[local.month - 1];
    final minute = local.minute.toString().padLeft(2, '0');
    final hour = local.hour == 0
        ? 12
        : local.hour > 12
        ? local.hour - 12
        : local.hour;
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$month ${local.day}, ${local.year} at $hour:$minute $period';
  }
}
