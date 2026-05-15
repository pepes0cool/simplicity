import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:url_launcher/url_launcher.dart';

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

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with WidgetsBindingObserver {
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
  static const _checkoutProvider = 'VNPAY';

  MembershipOverview? _overview;
  bool _loading = true;
  bool _refreshing = false;
  String? _errorMessage;
  int? _buyingPlanId;
  int? _pendingCheckoutPlanId;
  SubscriptionStatus? _pendingCheckoutStatus;
  _CheckoutFeedback? _checkoutFeedback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadOverview());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingCheckoutPlanId != null) {
      unawaited(_refreshCheckoutStatus());
    }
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
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Unable to load subscription details. $error';
      });
    }
  }

  Future<void> _refreshCheckoutStatus() async {
    final planId = _pendingCheckoutPlanId;
    if (planId == null || _refreshing) return;

    setState(() {
      _refreshing = true;
      _errorMessage = null;
    });
    try {
      final status = await ApiService.getSubscriptionStatus(planId: planId);
      final overview = await ApiService.getMembershipOverview(
        forceRefresh: true,
      );
      if (!mounted) return;

      final accessConfirmed = widget.requiredFeatureKey == null
          ? overview.isPlus
          : overview.entitlements.hasFeatureAccess(widget.requiredFeatureKey!);

      setState(() {
        _overview = overview;
        _pendingCheckoutStatus = status;
        _refreshing = false;
        _loading = false;
        _checkoutFeedback = _buildCheckoutFeedback(
          status: status,
          accessConfirmed: accessConfirmed,
        );
        if (status.hasActiveSubscription || accessConfirmed) {
          _pendingCheckoutPlanId = null;
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _errorMessage = 'Unable to refresh payment status. $error';
      });
    }
  }

  _CheckoutFeedback _buildCheckoutFeedback({
    required SubscriptionStatus status,
    required bool accessConfirmed,
  }) {
    if (status.hasActiveSubscription || accessConfirmed) {
      return _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.success,
        title: 'Plus is active now',
        message:
            'Your backend status now shows Plus access. Premium AI features are ready.',
      );
    }

    if (status.hasPendingCheckout) {
      return _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.pending,
        title: 'Checkout is still pending',
        message:
            'We found your checkout, but payment is not confirmed yet. Finish payment in your browser, then return here again.',
      );
    }

    final normalizedStatus = status.status.toUpperCase();
    if (normalizedStatus == 'EXPIRED') {
      return _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.failure,
        title: 'Checkout session expired',
        message:
            'That payment session expired before completion. Start a new checkout when you are ready.',
      );
    }

    final paymentStatus = (status.payment.status ?? '').toUpperCase();
    if (paymentStatus == 'FAILED' ||
        normalizedStatus == 'FAILED' ||
        normalizedStatus == 'CANCELED' ||
        normalizedStatus == 'INACTIVE') {
      return _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.failure,
        title: 'Payment not completed',
        message:
            'The backend does not show a completed Plus payment yet. You can try checkout again at any time.',
      );
    }

    return _CheckoutFeedback(
      tone: _CheckoutFeedbackTone.pending,
      title: 'Waiting for confirmation',
      message:
          'We refreshed your status, but the backend has not confirmed Plus access yet.',
    );
  }

  Future<void> _startCheckout(SubscriptionPlan plan) async {
    if (_buyingPlanId != null) return;

    setState(() {
      _buyingPlanId = plan.id;
      _errorMessage = null;
      _checkoutFeedback = null;
    });

    try {
      final session = await ApiService.createCheckoutSession(
        CheckoutSessionCreateRequest(
          planId: plan.id,
          paymentProvider: _checkoutProvider,
        ),
      );

      final paymentUri = Uri.tryParse(session.paymentUrl);
      if (paymentUri == null) {
        throw const ApiException(
          500,
          'The payment page could not be opened because the checkout URL was invalid.',
        );
      }

      final launched = await launchUrl(
        paymentUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const ApiException(
          500,
          'We could not open the payment page. Please try again.',
        );
      }

      if (!mounted) return;
      setState(() {
        _buyingPlanId = null;
        _pendingCheckoutPlanId = plan.id;
        _pendingCheckoutStatus = null;
        _checkoutFeedback = _CheckoutFeedback(
          tone: _CheckoutFeedbackTone.pending,
          title: 'Finish payment in your browser',
          message:
              'Complete checkout in the payment page, then return to the app. We will refresh your Plus status from the backend.',
        );
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _buyingPlanId = null;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _buyingPlanId = null;
        _errorMessage = 'Unable to start checkout. $error';
      });
    }
  }

  Future<void> _handleRefresh() async {
    if (_pendingCheckoutPlanId != null) {
      await _refreshCheckoutStatus();
      return;
    }
    await _loadOverview(forceRefresh: true);
  }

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
          if (_refreshing) ...[
            const SizedBox(height: AppSpacing.sm),
            const LinearProgressIndicator(
              minHeight: 3,
              color: AppColors.primary,
              backgroundColor: Colors.white12,
            ),
          ],
          if (_checkoutFeedback != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _buildCheckoutFeedbackCard(_checkoutFeedback!),
          ],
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
          const SizedBox(height: AppSpacing.sm),
          ...overview.plans.map((plan) => _buildPlanCard(overview, plan)),
          const SizedBox(height: AppSpacing.lg),
          _buildFooterNote(),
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
            '$sourceLabel uses premium AI access. Plus gives stable access, and temporary unlocks or credits also work when your backend entitlements include them. Completing eligible challenges can also unlock premium AI temporarily.',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildMembershipHero(MembershipOverview overview) {
    final statusLabel = overview.isPlus ? 'Plus' : 'Free';
    final subscription = overview.entitlements.subscription;
    final statusLine = subscription.hasActiveSubscription
        ? subscription.planName == null
              ? 'Active Plus membership'
              : 'Active on ${subscription.planName}'
        : 'No active Plus subscription';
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
          const SizedBox(height: AppSpacing.xs),
          Text(
            roleLine,
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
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

  Widget _buildCheckoutFeedbackCard(_CheckoutFeedback feedback) {
    final background = switch (feedback.tone) {
      _CheckoutFeedbackTone.success => AppColors.success.withValues(
        alpha: 0.14,
      ),
      _CheckoutFeedbackTone.pending => AppColors.primary.withValues(
        alpha: 0.12,
      ),
      _CheckoutFeedbackTone.failure => AppColors.danger.withValues(alpha: 0.14),
    };
    final border = switch (feedback.tone) {
      _CheckoutFeedbackTone.success => AppColors.success.withValues(
        alpha: 0.45,
      ),
      _CheckoutFeedbackTone.pending => AppColors.primary.withValues(
        alpha: 0.45,
      ),
      _CheckoutFeedbackTone.failure => AppColors.danger.withValues(alpha: 0.45),
    };
    final icon = switch (feedback.tone) {
      _CheckoutFeedbackTone.success => Icons.check_circle_outline,
      _CheckoutFeedbackTone.pending => Icons.hourglass_top_rounded,
      _CheckoutFeedbackTone.failure => Icons.error_outline,
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  feedback.title,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            feedback.message,
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
          if (feedback.tone == _CheckoutFeedbackTone.success &&
              widget.autoCloseOnSuccess) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.black,
                ),
                child: const Text('Continue'),
              ),
            ),
          ] else if (feedback.tone != _CheckoutFeedbackTone.success) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _handleRefresh,
                child: const Text('Refresh status'),
              ),
            ),
          ],
        ],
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
    final pendingStatus = _pendingCheckoutPlanId == plan.id
        ? _pendingCheckoutStatus
        : null;
    final checkoutPending =
        pendingStatus?.hasPendingCheckout ?? plan.hasPendingCheckout;

    final buttonLabel = isCurrentPlan
        ? 'Current plan'
        : checkoutPending
        ? 'Checkout pending'
        : 'Continue to checkout';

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
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      _billingLabel(plan.billingCycle),
                      style: AppTextStyles.body.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              if (isCurrentPlan)
                _buildStatusChip(label: 'Active', color: AppColors.primary)
              else if (checkoutPending)
                _buildStatusChip(
                  label: 'Pending',
                  color: const Color(0xFFE49822),
                ),
            ],
          ),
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
              onPressed:
                  isCurrentPlan || checkoutPending || _buyingPlanId != null
                  ? null
                  : () => _startCheckout(plan),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: Colors.white10,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
              child: _buyingPlanId == plan.id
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

  Widget _buildFooterNote() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF111317),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Text(
        'Payment success is never faked on the client. This screen only trusts the backend subscription and entitlement status after you return from checkout.',
        style: AppTextStyles.body.copyWith(color: Colors.white70),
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

enum _CheckoutFeedbackTone { success, pending, failure }

class _CheckoutFeedback {
  final _CheckoutFeedbackTone tone;
  final String title;
  final String message;

  const _CheckoutFeedback({
    required this.tone,
    required this.title,
    required this.message,
  });
}
