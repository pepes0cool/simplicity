import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_gradients.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/screens/signup_4_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  static const int _resendCooldownSeconds = 45;

  final TextEditingController _otpController = TextEditingController();
  final FocusNode _otpFocusNode = FocusNode();
  Timer? _countdownTimer;
  int _secondsRemaining = _resendCooldownSeconds;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
    _otpFocusNode.addListener(_handleFocusChange);
    _startCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _otpFocusNode.removeListener(_handleFocusChange);
    _otpController.dispose();
    _otpFocusNode.dispose();
    StatusBarHelper.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SignupCubit, SignupState>(
      listenWhen: (previous, current) =>
          previous.verifyOtpStatus != current.verifyOtpStatus ||
          previous.resendOtpStatus != current.resendOtpStatus,
      listener: (context, state) {
        if (!mounted) return;

        if (state.verifyOtpStatus == SignupVerifyOtpStatus.success) {
          Navigator.of(context).pushReplacement(
            softFadeSlideRoute(
              BlocProvider.value(
                value: context.read<SignupCubit>(),
                child: const Signup4Screen(),
              ),
            ),
          );
          return;
        }

        if (state.resendOtpStatus == SignupResendOtpStatus.success) {
          _otpController.clear();
          _otpFocusNode.requestFocus();
          _startCountdown();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          color: AppColors.scaffold,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
                return AutofillGroup(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      keyboardInset + AppSpacing.xxl,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTopRow(context),
                          const SizedBox(height: AppSpacing.xxl),
                          _buildHeader(
                            context.read<SignupCubit>().state.data.email,
                          ),
                          const SizedBox(height: AppSpacing.s28),
                          _buildOtpField(),
                          const SizedBox(height: AppSpacing.s18),
                          _buildStatusCard(),
                          const SizedBox(height: AppSpacing.s40),
                          _buildVerifyButton(),
                          const SizedBox(height: AppSpacing.s14),
                          _buildResendButton(),
                          const SizedBox(height: AppSpacing.xxl),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopRow(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, color: Colors.white, size: 22),
        ),
        const Spacer(),
        const SignupProgressBar(progress: 1),
        const Spacer(),
        const SizedBox(width: AppSpacing.s22),
      ],
    );
  }

  Widget _buildHeader(String email) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'VERIFY YOUR EMAIL',
          style: AppTextStyles.authHeroTitle.copyWith(height: 1.3),
        ),
        const SizedBox(height: AppSpacing.s10),
        const Text(
          'Enter the 6-digit code we sent to complete your account setup.',
          style: AppTextStyles.authBody,
        ),
        const SizedBox(height: AppSpacing.s18),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s14,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.inputBackground,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.mail_outline,
                color: AppColors.primary,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.s10),
              Expanded(
                child: Text(_maskEmail(email), style: AppTextStyles.bodyStrong),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOtpField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.otpError != current.otpError ||
          previous.verifyOtpStatus != current.verifyOtpStatus,
      builder: (context, state) {
        final hasError = state.otpError != null && state.otpError!.isNotEmpty;
        final isBusy = state.isVerifyingOtp;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Verification code',
              style: AppTextStyles.bodyStrong.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.s10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: isBusy
                  ? null
                  : () {
                      _otpFocusNode.requestFocus();
                      SystemChannels.textInput.invokeMethod('TextInput.show');
                    },
              child: SizedBox(
                height: 58,
                child: Stack(
                  children: [
                    Row(
                      children: List.generate(6, (index) {
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: index == 5 ? 0 : AppSpacing.xs,
                            ),
                            child: _buildOtpDigitBox(
                              index: index,
                              hasError: hasError,
                            ),
                          ),
                        );
                      }),
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.01,
                        child: TextField(
                          controller: _otpController,
                          focusNode: _otpFocusNode,
                          enabled: !isBusy,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          textAlign: TextAlign.center,
                          showCursor: false,
                          enableInteractiveSelection: false,
                          style: const TextStyle(
                            color: Colors.transparent,
                            fontSize: 1,
                          ),
                          cursorColor: Colors.transparent,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (_) {
                            if (state.otpError != null) {
                              context.read<SignupCubit>().clearOtpError();
                            }
                            setState(() {});
                          },
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            counterText: '',
                            isCollapsed: true,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (hasError)
              Text(
                state.otpError!,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                  color: Colors.redAccent,
                ),
              )
            else
              const Text(
                'Check your inbox and spam folder if you do not see the email.',
                style: TextStyle(
                  fontFamily: 'FS PF BeauSans Pro',
                  fontWeight: FontWeight.w400,
                  fontSize: 13,
                  height: 1.4,
                  color: Color(0xFF8A8E93),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildOtpDigitBox({required int index, required bool hasError}) {
    final otp = _otpController.text;
    final hasValue = index < otp.length;
    final isActive =
        _otpFocusNode.hasFocus && (index == otp.length || index == 5);
    final borderColor = hasError
        ? Colors.redAccent
        : (isActive ? AppColors.primary : AppColors.borderStrong);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: borderColor,
          width: isActive || hasError ? 1.6 : 1.1,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 7),
                ),
              ]
            : const [],
      ),
      child: Text(
        hasValue ? otp[index] : '0',
        style: TextStyle(
          fontFamily: 'Barlow',
          fontWeight: FontWeight.w800,
          fontSize: 24,
          height: 1,
          color: hasValue ? Colors.white : const Color(0xFF4B4F55),
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.message != current.message ||
          previous.verifyOtpStatus != current.verifyOtpStatus ||
          previous.resendOtpStatus != current.resendOtpStatus,
      builder: (context, state) {
        if (state.message == null || state.message!.isEmpty) {
          return const SizedBox.shrink();
        }

        final isError =
            state.verifyOtpStatus == SignupVerifyOtpStatus.failure ||
            state.resendOtpStatus == SignupResendOtpStatus.failure;

        final background = isError
            ? const Color(0xFF341417)
            : const Color(0xFF161E16);
        final border = isError
            ? const Color(0xFF8D2F3B)
            : const Color(0xFF2F6B41);
        final icon = isError ? Icons.error_outline : Icons.check_circle_outline;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.s14),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: isError ? Colors.redAccent : Colors.greenAccent,
              ),
              const SizedBox(width: AppSpacing.s10),
              Expanded(
                child: Text(
                  state.message!,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    height: 1.4,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVerifyButton() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.verifyOtpStatus != current.verifyOtpStatus,
      builder: (context, state) {
        final isLoading = state.isVerifyingOtp;
        final canVerify = _otpController.text.length == 6 && !isLoading;

        return GestureDetector(
          onTap: canVerify
              ? () => context.read<SignupCubit>().verifySignupOtp(
                  _otpController.text,
                )
              : null,
          child: Opacity(
            opacity: canVerify || isLoading ? 1 : 0.55,
            child: Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                gradient: AppGradients.primaryButton,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Verify',
                        style: AppTextStyles.buttonLabel.copyWith(fontSize: 16),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildResendButton() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.resendOtpStatus != current.resendOtpStatus,
      builder: (context, state) {
        final isLoading = state.isResendingOtp;
        final canResend = _secondsRemaining == 0 && !isLoading;

        return Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.inputBackground,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(
              color: canResend ? AppColors.primary : const Color(0xFF30343A),
            ),
          ),
          child: TextButton(
            onPressed: canResend
                ? () => context.read<SignupCubit>().resendSignupOtp()
                : null,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
            ),
            child: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: canResend
                              ? 'Resend OTP'
                              : 'Resend available in ',
                          style: TextStyle(
                            color: canResend
                                ? AppColors.primary
                                : Colors.white70,
                          ),
                        ),
                        if (!canResend)
                          TextSpan(
                            text: _formatSeconds(_secondsRemaining),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() => _secondsRemaining = _resendCooldownSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
        return;
      }
      setState(() => _secondsRemaining -= 1);
    });
  }

  String _maskEmail(String email) {
    String decodedEmail = email;
    try {
      decodedEmail = Uri.decodeComponent(email);
    } catch (_) {}

    final parts = decodedEmail.split('@');
    if (parts.length != 2) return decodedEmail;

    final local = parts.first;
    final domain = parts.last;
    final visibleLocal = local.length <= 2
        ? local.substring(0, 1)
        : local.substring(0, 2);
    final maskedLocal =
        '$visibleLocal${'*' * (local.length - visibleLocal.length)}';

    final domainParts = domain.split('.');
    final domainName = domainParts.first;
    final visibleDomain = domainName.length <= 2
        ? domainName.substring(0, 1)
        : domainName.substring(0, 2);
    final maskedDomain =
        '$visibleDomain${'*' * (domainName.length - visibleDomain.length)}';
    final suffix = domainParts.length > 1
        ? '.${domainParts.sublist(1).join('.')}'
        : '';

    return '$maskedLocal@$maskedDomain$suffix';
  }

  String _formatSeconds(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() {});
    }
  }
}
