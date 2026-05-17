import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signup_2_screen.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_gradients.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/animated_input_field.dart';

final RegExp _nameInputRegex = RegExp(r"[A-Za-zÀ-ÖØ-öø-ÿĀ-žḀ-ỿ' -]");

class Signup1Screen extends StatefulWidget {
  const Signup1Screen({super.key});

  @override
  State<Signup1Screen> createState() => _Signup1ScreenState();
}

class _Signup1ScreenState extends State<Signup1Screen> {
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
    final data = context.read<SignupCubit>().state.data;
    _firstNameController.text = data.firstName ?? '';
    _lastNameController.text = data.lastName ?? '';
    _emailController.text = data.email;
    _passwordController.text = data.password;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    StatusBarHelper.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(color: AppColors.scaffold),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildTopRow(context),
                        const SizedBox(height: AppSpacing.xxl),
                        _buildHeaderSection(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildNameFields(),
                        const SizedBox(height: AppSpacing.sm),
                        _buildEmailField(),
                        const SizedBox(height: AppSpacing.sm),
                        _buildPasswordField(),
                        const SizedBox(height: AppSpacing.sm),
                        _buildConfirmPasswordField(),
                        const SizedBox(height: AppSpacing.s28),
                        _buildActionButtons(),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    ),
                  ),
                ),
              );
            },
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
        const SignupProgressBar(progress: 1 / 4),
        const Spacer(),
        const SizedBox(width: AppSpacing.s22),
      ],
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: const [
        Text('ACCOUNT SETUP', style: AppTextStyles.authHeroTitle),
        SizedBox(height: AppSpacing.s10),
        Text(
          'Enter your information to begin your personalized fitness journey today.',
          style: AppTextStyles.authBody,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildNameFields() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.firstNameError != current.firstNameError ||
          previous.lastNameError != current.lastNameError,
      builder: (context, state) {
        return Row(
          children: [
            Expanded(
              child: AnimatedInputField(
                controller: _firstNameController,
                label: 'First name',
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                errorText: state.firstNameError,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(_nameInputRegex),
                ],
                onChanged: (_) {
                  if (state.firstNameError != null) {
                    context.read<SignupCubit>().clearAccountErrors();
                  }
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AnimatedInputField(
                controller: _lastNameController,
                label: 'Last name',
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                errorText: state.lastNameError,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(_nameInputRegex),
                ],
                onChanged: (_) {
                  if (state.lastNameError != null) {
                    context.read<SignupCubit>().clearAccountErrors();
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmailField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.emailError != current.emailError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _emailController,
          label: 'Email',
          keyboardType: TextInputType.emailAddress,
          errorText: state.emailError,
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          onChanged: (value) {
            context.read<SignupCubit>().onEmailChanged(value);
          },
        );
      },
    );
  }

  Widget _buildPasswordField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.passwordError != current.passwordError ||
          previous.passwordCriteria != current.passwordCriteria ||
          previous.data.password != current.data.password,
      builder: (context, state) {
        final criteria = state.passwordCriteria;
        final showCriteria =
            state.data.password.isNotEmpty && !criteria.isValid;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedInputField(
              controller: _passwordController,
              label: 'Password',
              obscureText: !_isPasswordVisible,
              errorText: state.passwordError,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              onChanged: (value) =>
                  context.read<SignupCubit>().onPasswordChanged(value),
              suffix: GestureDetector(
                onTap: () {
                  setState(() {
                    _isPasswordVisible = !_isPasswordVisible;
                  });
                },
                child: Icon(
                  _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                  color: const Color(0xFF9EA4AA),
                  size: 22,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (showCriteria) ...[
              _buildCriteriaRow(
                'At least ${SignupCubit.minPasswordLength} characters',
                criteria.hasMinLength,
              ),
              _buildCriteriaRow('Contains a letter', criteria.hasLetter),
              _buildCriteriaRow('Contains a number', criteria.hasNumber),
              _buildCriteriaRow(
                'Contains a special character',
                criteria.hasSpecial,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildConfirmPasswordField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.confirmError != current.confirmError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _confirmPasswordController,
          label: 'Confirm Password',
          obscureText: !_isConfirmPasswordVisible,
          errorText: state.confirmError,
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          onChanged: (_) {
            if (state.confirmError != null) {
              context.read<SignupCubit>().clearAccountErrors();
            }
          },
          suffix: GestureDetector(
            onTap: () {
              setState(() {
                _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
              });
            },
            child: Icon(
              _isConfirmPasswordVisible
                  ? Icons.visibility
                  : Icons.visibility_off,
              color: const Color(0xFF9EA4AA),
              size: 22,
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionButtons() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.emailCheckStatus != current.emailCheckStatus,
      builder: (context, state) {
        final isLoading = state.isCheckingEmailAvailability;
        return GestureDetector(
          onTap: isLoading ? null : _handleNext,
          child: Opacity(
            opacity: isLoading ? 0.85 : 1,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                gradient: AppGradients.primaryButton,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Next', style: AppTextStyles.buttonLabel),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCriteriaRow(String text, bool met) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 16,
            color: met ? AppColors.success : Colors.white38,
          ),
          const SizedBox(width: AppSpacing.s6),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              color: met ? Colors.white : Colors.white60,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleNext() async {
    final cubit = context.read<SignupCubit>();
    final isValid = await cubit.validateAccountInfo(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      confirmPassword: _confirmPasswordController.text,
    );

    if (!isValid) return;
    if (!mounted) return;

    Navigator.of(context).push(
      softFadeSlideRoute(
        BlocProvider.value(value: cubit, child: const Signup2Screen()),
      ),
    );
  }
}
