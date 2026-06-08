import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:url_launcher/url_launcher.dart';

enum SubscriptionCheckoutResult { keepCurrent, createAiPlan }

@visibleForTesting
bool debugShouldShowConfirmedAccessFlow({
  required bool allowConfirmedAccessFlow,
  required bool hasActionInSession,
  required SubscriptionStatus status,
}) {
  return _shouldShowConfirmedAccessFlow(
    allowConfirmedAccessFlow: allowConfirmedAccessFlow,
    hasActionInSession: hasActionInSession,
    status: status,
  );
}

bool _shouldShowConfirmedAccessFlow({
  required bool allowConfirmedAccessFlow,
  required bool hasActionInSession,
  required SubscriptionStatus status,
}) {
  return allowConfirmedAccessFlow &&
      hasActionInSession &&
      status.hasActiveSubscription &&
      !status.hasPendingRenewal;
}

class SubscriptionCheckoutScreen extends StatefulWidget {
  final MembershipOverview overview;
  final SubscriptionPlan plan;
  final String? requiredFeatureKey;
  final String? sourceLabel;
  final bool autoCloseOnSuccess;

  const SubscriptionCheckoutScreen({
    super.key,
    required this.overview,
    required this.plan,
    this.requiredFeatureKey,
    this.sourceLabel,
    this.autoCloseOnSuccess = false,
  });

  @override
  State<SubscriptionCheckoutScreen> createState() =>
      _SubscriptionCheckoutScreenState();
}

class _SubscriptionCheckoutScreenState extends State<SubscriptionCheckoutScreen>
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
  static const List<String> _paymentProviders = <String>['VNPAY', 'PAYOS'];

  final TextEditingController _voucherCodeController = TextEditingController();
  String _selectedPaymentProvider = _paymentProviders.first;
  SubscriptionStatus? _status;
  bool _refreshing = false;
  bool _buying = false;
  bool _renewing = false;
  bool _cancelling = false;
  bool _showingActivationFlow = false;
  bool _hasBillingActionInSession = false;
  String? _errorMessage;
  _CheckoutFeedback? _feedback;

  SubscriptionPlan get _plan => widget.plan;

  int? get _subscriptionId => _status?.subscriptionId ?? _plan.subscriptionId;

  bool get _usesRenewalFlow =>
      _subscriptionId != null &&
      ((_status?.hasPendingRenewal ?? _plan.hasPendingRenewal) ||
          (_status?.canRenew ?? _plan.canRenew));

  bool get _hasPendingPayment =>
      (_status?.hasPendingCheckout ?? _plan.hasPendingCheckout) ||
      (_status?.hasPendingRenewal ?? _plan.hasPendingRenewal);

  bool get _canDisableAutoRenew =>
      (_status?.hasActiveSubscription ?? _plan.isActive) &&
      _subscriptionId != null &&
      (_status?.autoRenew ?? _plan.autoRenew);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_usesRenewalFlow || _hasPendingPayment) {
      unawaited(_refreshStatus(allowConfirmedAccessFlow: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _voucherCodeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (_hasPendingPayment || _hasBillingActionInSession)) {
      unawaited(_refreshStatus(allowConfirmedAccessFlow: true));
    }
  }

  Future<void> _refreshStatus({bool allowConfirmedAccessFlow = false}) async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _errorMessage = null;
    });
    try {
      final status = await ApiService.getSubscriptionStatus(planId: _plan.id);
      if (!mounted) return;
      setState(() {
        _status = status;
        _refreshing = false;
        _feedback = _buildCheckoutFeedback(status);
      });
      if (_shouldShowConfirmedAccessFlow(
        allowConfirmedAccessFlow: allowConfirmedAccessFlow,
        hasActionInSession: _hasBillingActionInSession,
        status: status,
      )) {
        setState(() => _hasBillingActionInSession = false);
        await _handleConfirmedAccess();
      }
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

  Future<void> _handleConfirmedAccess() async {
    if (_showingActivationFlow || !mounted) return;
    _showingActivationFlow = true;
    if (widget.autoCloseOnSuccess && widget.requiredFeatureKey != null) {
      Navigator.of(context).pop(SubscriptionCheckoutResult.keepCurrent);
      return;
    }
    final action = await _showActivationSheet();
    if (!mounted) return;
    if (action == _ActivationAction.createAiPlan) {
      Navigator.of(context).pop(SubscriptionCheckoutResult.createAiPlan);
      return;
    }
    Navigator.of(context).pop(SubscriptionCheckoutResult.keepCurrent);
  }

  Future<_ActivationAction?> _showActivationSheet() {
    return showModalBottomSheet<_ActivationAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (context) => const _ActivationSheet(),
    );
  }

  _CheckoutFeedback _buildCheckoutFeedback(SubscriptionStatus status) {
    if (status.hasPendingRenewal) {
      return const _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.pending,
        title: 'Renewal is still pending',
        message:
            'Finish the renewal payment in your browser, then return here to refresh status.',
      );
    }
    if (status.hasActiveSubscription) {
      return const _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.success,
        title: 'Plus is active now',
        message: 'Your Plus membership is active. Enjoy your premium access.',
      );
    }
    if (status.hasPendingCheckout) {
      return const _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.pending,
        title: 'Checkout is still pending',
        message:
            'The payment is still waiting for confirmation. Finish it in your browser, then refresh here.',
      );
    }

    final normalizedStatus = status.status.toUpperCase();
    final paymentStatus = (status.payment.status ?? '').toUpperCase();
    if (normalizedStatus == 'EXPIRED') {
      return const _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.failure,
        title: 'Checkout session expired',
        message:
            'That payment session expired before completion. Start a new checkout when you are ready.',
      );
    }
    if (paymentStatus == 'FAILED' ||
        normalizedStatus == 'FAILED' ||
        normalizedStatus == 'CANCELED' ||
        normalizedStatus == 'INACTIVE') {
      return const _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.failure,
        title: 'Payment not completed',
        message:
            'We haven\'t received a completed payment yet. You can start a fresh checkout now.',
      );
    }

    return const _CheckoutFeedback(
      tone: _CheckoutFeedbackTone.pending,
      title: 'Waiting for confirmation',
      message: 'Refresh after you complete payment in the browser.',
    );
  }

  Future<void> _startBillingFlow() async {
    if (_buying || _renewing || _cancelling) return;
    if (_usesRenewalFlow) {
      await _startRenewal();
      return;
    }
    await _startCheckout();
  }

  Future<void> _startCheckout() async {
    setState(() {
      _buying = true;
      _errorMessage = null;
      _feedback = null;
    });

    try {
      final voucherCode = _voucherCodeController.text.trim();
      final session = await ApiService.createCheckoutSession(
        CheckoutSessionCreateRequest(
          planId: _plan.id,
          paymentProvider: _selectedPaymentProvider,
          voucherCode: voucherCode.isEmpty ? null : voucherCode,
        ),
      );
      setState(() => _hasBillingActionInSession = true);
      await _handleBillingSessionResult(
        session,
        'Finish payment in your browser',
        'Complete checkout in the payment page, then return here to refresh your Plus status.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _buying = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _buying = false;
        _errorMessage = 'Unable to start checkout. $error';
      });
    }
  }

  Future<void> _startRenewal() async {
    final subscriptionId = _subscriptionId;
    if (subscriptionId == null) return;

    setState(() {
      _renewing = true;
      _errorMessage = null;
      _feedback = null;
    });

    try {
      final voucherCode = _voucherCodeController.text.trim();
      final session = await ApiService.renewSubscription(
        subscriptionId: subscriptionId,
        request: CheckoutSessionCreateRequest(
          planId: _plan.id,
          paymentProvider: _selectedPaymentProvider,
          voucherCode: voucherCode.isEmpty ? null : voucherCode,
        ),
      );
      setState(() => _hasBillingActionInSession = true);
      await _handleBillingSessionResult(
        session,
        'Finish renewal in your browser',
        'Your renewal checkout is ready. Complete payment in the browser, then return here to refresh plan status.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _renewing = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _renewing = false;
        _errorMessage = 'Unable to start renewal. $error';
      });
    }
  }

  Future<void> _handleBillingSessionResult(
    CheckoutSession session,
    String pendingTitle,
    String fallbackMessage,
  ) async {
    if (session.status.toUpperCase() == 'COMPLETED' ||
        session.paymentUrl.trim().isEmpty) {
      await _refreshStatus(allowConfirmedAccessFlow: true);
      if (!mounted) return;
      setState(() {
        _buying = false;
        _renewing = false;
      });
      return;
    }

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
      _buying = false;
      _renewing = false;
      _feedback = _CheckoutFeedback(
        tone: _CheckoutFeedbackTone.pending,
        title: pendingTitle,
        message:
            '$fallbackMessage\n\n${_buildCheckoutAmountSummary(session.pricing)}\nGateway: ${_paymentProviderLabel(session.paymentProvider)}.',
      );
    });
  }

  Future<void> _cancelOrDisable() async {
    final subscriptionId = _subscriptionId;
    if (subscriptionId == null || _buying || _renewing || _cancelling) return;

    setState(() {
      _cancelling = true;
      _errorMessage = null;
    });

    try {
      await ApiService.cancelSubscription(subscriptionId: subscriptionId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _cancelling = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _cancelling = false;
        _errorMessage = 'Unable to update subscription. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final latestStatus = _status;
    final isBusy = _buying || _renewing || _cancelling;
    final checkoutPending =
        latestStatus?.hasPendingCheckout ?? _plan.hasPendingCheckout;
    final renewalPending =
        latestStatus?.hasPendingRenewal ?? _plan.hasPendingRenewal;
    final canDisableAutoRenew = _canDisableAutoRenew;
    final buttonLabel = _usesRenewalFlow
        ? renewalPending
              ? 'Continue renewal'
              : (latestStatus?.canRenew ?? _plan.canRenew)
              ? 'Renew now'
              : 'Manage plan'
        : checkoutPending
        ? 'Continue checkout'
        : 'Continue to payment';

    return Scaffold(
      backgroundColor: const Color(0xFF0B0D0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Checkout',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (widget.sourceLabel != null) _buildLockedFeatureCard(),
            _buildPlanSummaryCard(),
            if (_refreshing) ...[
              const SizedBox(height: AppSpacing.sm),
              const LinearProgressIndicator(
                minHeight: 3,
                color: AppColors.primary,
                backgroundColor: Colors.white12,
              ),
            ],
            if (_feedback != null) ...[
              const SizedBox(height: AppSpacing.sm),
              _buildCheckoutFeedbackCard(_feedback!),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              _buildInlineError(_errorMessage!),
            ],
            const SizedBox(height: AppSpacing.lg),
            _buildCheckoutControlsCard(),
            const SizedBox(height: AppSpacing.lg),
            _buildSectionTitle('Included features'),
            const SizedBox(height: AppSpacing.sm),
            ..._plan.features.map(_buildFeatureCard),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isBusy ? null : _startBillingFlow,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: Colors.white10,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                child: isBusy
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
            if (_subscriptionId != null &&
                (_hasPendingPayment || canDisableAutoRenew)) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: isBusy ? null : _cancelOrDisable,
                child: Text(
                  _hasPendingPayment
                      ? 'Cancel pending checkout'
                      : 'Turn off auto-renew',
                ),
              ),
            ],
          ],
        ),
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
            '$sourceLabel uses premium AI access. Complete checkout to unlock this plan.',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanSummaryCard() {
    final latestStatus = _status;
    final isCurrentPlan =
        widget.overview.entitlements.subscription.planId == _plan.id ||
        latestStatus?.hasActiveSubscription == true ||
        _plan.isActive;
    final stateDescription = _planStateDescription(
      latestStatus?.currentState ?? _plan.currentState,
      latestStatus?.endDate ?? _plan.endDate,
      latestStatus?.autoRenew ?? _plan.autoRenew,
      isCurrentPlan,
    );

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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _plan.name,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    if (_plan.highlightBadge.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      _buildStatusChip(
                        label: _plan.highlightBadge.trim(),
                        color: const Color(0xFFE49822),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      _billingLabel(_plan.billingCycle),
                      style: AppTextStyles.body.copyWith(color: Colors.white70),
                    ),
                    if (_plan.description.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        _plan.description.trim(),
                        style: AppTextStyles.body.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isCurrentPlan)
                _buildStatusChip(label: 'Current', color: AppColors.primary),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _formatPlanPrice(_plan),
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w800,
              fontSize: 30,
              color: Colors.white,
            ),
          ),
          if (_plan.currency.toUpperCase() == 'USD') ...[
            const SizedBox(height: 2),
            Text(
              'Charged in VND at checkout.',
              style: AppTextStyles.caption.copyWith(color: Colors.white54),
            ),
          ],
          if (stateDescription != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              stateDescription,
              style: AppTextStyles.body.copyWith(color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCheckoutControlsCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF121417),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Voucher code',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Use a discount voucher here. If the final amount becomes 0 VND, checkout completes immediately.',
            style: AppTextStyles.body.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _voucherCodeController,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter voucher code',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.lg),
                borderSide: const BorderSide(color: Colors.white12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.lg),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Payment gateway',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: _paymentProviders
                .map((provider) {
                  final selected = provider == _selectedPaymentProvider;
                  return ChoiceChip(
                    label: Text(_paymentProviderLabel(provider)),
                    selected: selected,
                    onSelected: (_buying || _renewing || _cancelling)
                        ? null
                        : (_) {
                            setState(() {
                              _selectedPaymentProvider = provider;
                            });
                          },
                    selectedColor: AppColors.primary.withValues(alpha: 0.24),
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                    ),
                    side: BorderSide(
                      color: selected ? AppColors.primary : Colors.white12,
                    ),
                  );
                })
                .toList(growable: false),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCard(String featureKey) {
    final featureInfo = widget.overview.entitlements.feature(featureKey);
    final title = featureInfo?.displayName ?? _fallbackFeatureName(featureKey);
    final description = featureInfo?.description;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white10),
      ),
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
                if (description != null && description.trim().isNotEmpty)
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
          if (feedback.tone != _CheckoutFeedbackTone.success) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _refreshStatus,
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

  String _buildCheckoutAmountSummary(CheckoutPricing pricing) {
    final finalAmount = _formatMoney(
      pricing.finalAmount,
      pricing.billingCurrency,
    );
    if (!pricing.voucherApplied) {
      return 'Payable now: $finalAmount.';
    }

    final catalogAmount = _formatMoney(
      pricing.catalogAmount,
      pricing.billingCurrency,
    );
    final discountAmount = _formatMoney(
      pricing.discountAmount,
      pricing.billingCurrency,
    );
    final voucherLabel = pricing.voucherCode?.trim().isNotEmpty == true
        ? pricing.voucherCode!.trim().toUpperCase()
        : 'your voucher';
    return 'Voucher $voucherLabel saved $discountAmount (${pricing.discountPercent}%). Payable now: $finalAmount instead of $catalogAmount.';
  }

  String _paymentProviderLabel(String provider) {
    switch (provider.toUpperCase()) {
      case 'PAYOS':
        return 'PayOS';
      case 'VNPAY':
        return 'VNPay';
      default:
        return provider;
    }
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
    String currentState,
    DateTime? endDate,
    bool autoRenew,
    bool isCurrentPlan,
  ) {
    switch (currentState.toUpperCase()) {
      case 'RENEWAL_PENDING':
        return 'A renewal payment is open for this plan. Continue it before the checkout window expires.';
      case 'ACTIVE_RENEWAL_DUE':
        if (endDate != null) {
          return 'Your current plan ends on ${_formatDateTime(endDate)}. Renew now to avoid interruption.';
        }
        return 'Your current plan is due for renewal soon.';
      case 'EXPIRED_RENEWABLE':
        return 'This plan has expired. Renew it to restore access.';
      case 'ACTIVE':
        if (isCurrentPlan && endDate != null) {
          return autoRenew
              ? 'This is your current recurring plan. Access is active until ${_formatDateTime(endDate)}.'
              : 'This is your current plan. Auto-renew is off and access ends on ${_formatDateTime(endDate)}.';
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

  String _formatMoney(double amount, String currency) {
    final normalizedCurrency = currency.toUpperCase();
    if (normalizedCurrency == 'VND') {
      return '${_formatWholeNumber(amount)} VND';
    }
    if (normalizedCurrency == 'USD') {
      return '\$${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2)}';
    }
    return amount.truncateToDouble() == amount
        ? '${amount.toStringAsFixed(0)} $normalizedCurrency'
        : '${amount.toStringAsFixed(2)} $normalizedCurrency';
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

enum _ActivationAction { createAiPlan, keepCurrent }

class _ActivationSheet extends StatefulWidget {
  const _ActivationSheet();

  @override
  State<_ActivationSheet> createState() => _ActivationSheetState();
}

class _ActivationSheetState extends State<_ActivationSheet> {
  int _step = 1;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_step == 1) _buildSuccessStep() else _buildAiPlanStep(),
        ],
      ),
    );
  }

  Widget _buildSuccessStep() {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.success.withValues(alpha: 0.15),
            border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
          ),
          child: const Center(
            child: Icon(
              Icons.stars_rounded,
              color: AppColors.success,
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'PRO ACTIVATED',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w900,
            fontSize: 24,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Plus is ready.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 15,
            color: Colors.white70,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: () => setState(() => _step = 2),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.lg),
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Let\'s Start',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              SizedBox(width: AppSpacing.xs),
              Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAiPlanStep() {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withValues(alpha: 0.15),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: const Center(
            child: Icon(
              Icons.psychology_rounded,
              color: AppColors.primary,
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'CUSTOM AI PLAN',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w900,
            fontSize: 22,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Create a personalized AI plan now?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 15,
            color: Colors.white70,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(AppRadii.r18),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: () =>
                    Navigator.of(context).pop(_ActivationAction.createAiPlan),
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text(
                  'Create AI Plan',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).pop(_ActivationAction.keepCurrent),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                ),
                child: const Text(
                  'Keep Current Plan',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
