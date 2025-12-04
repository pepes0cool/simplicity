import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signup_2_screen.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/animated_input_field.dart';

class Signup1Screen extends StatefulWidget {
  const Signup1Screen({super.key});

  @override
  State<Signup1Screen> createState() => _Signup1ScreenState();
}

class _Signup1ScreenState extends State<Signup1Screen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final RegExp _letters = RegExp(r'[A-Za-z]');
  final RegExp _numbers = RegExp(r'[0-9]');
  final RegExp _special = RegExp(r'[!@#\$%^&*(),.?":{}|<>]');
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  bool _hasLetter = false;
  bool _hasNumber = false;
  bool _hasSpecial = false;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
  }

  @override
  void dispose() {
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
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF4B0000),
              Color(0xFF000000),
            ],
            stops: [0.0, 0.7],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 200),
                _buildHeaderSection(),
                const SizedBox(height: 24),
                _buildProgressIndicator(),
                const SizedBox(height: 24),
                _buildEmailField(),
                const SizedBox(height: 12),
                _buildPasswordField(),
                const SizedBox(height: 12),
                _buildConfirmPasswordField(),
                const SizedBox(height: 24),
                _buildActionButtons(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ACCOUNT SETUP',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 10),
        Text(
          'Enter your information to begin your fitness journey.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.white,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          '1/3',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.white,
            height: 1.5,
          ),
        ),
        SizedBox(height: 8),
        SignupProgressBar(progress: 1 / 3),
      ],
    );
  }

  Widget _buildEmailField() {
    return AnimatedInputField(
      controller: _emailController,
      label: 'Email',
      keyboardType: TextInputType.emailAddress,
      errorText: _emailError,
      inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
      onChanged: (_) {
        if (_emailError != null) {
          setState(() => _emailError = null);
        }
      },
    );
  }

  Widget _buildPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedInputField(
          controller: _passwordController,
          label: 'Password',
          obscureText: !_isPasswordVisible,
          errorText: _passwordError,
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          onChanged: _updatePasswordCriteria,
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
        const SizedBox(height: 8),
        _buildCriteriaRow('Contains a letter', _hasLetter),
        _buildCriteriaRow('Contains a number', _hasNumber),
        _buildCriteriaRow('Contains a special character', _hasSpecial),
      ],
    );
  }

  Widget _buildConfirmPasswordField() {
    return AnimatedInputField(
      controller: _confirmPasswordController,
      label: 'Confirm Password',
      obscureText: !_isConfirmPasswordVisible,
      errorText: _confirmError,
      inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
      onChanged: (_) {
        if (_confirmError != null) {
          setState(() => _confirmError = null);
        }
      },
      suffix: GestureDetector(
        onTap: () {
          setState(() {
            _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
          });
        },
        child: Icon(
          _isConfirmPasswordVisible ? Icons.visibility : Icons.visibility_off,
          color: const Color(0xFF9EA4AA),
          size: 22,
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () {
              Navigator.pop(context);
            },
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF454C53),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Center(
                child: Text(
                  'Back',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: GestureDetector(
            onTap: _handleNext,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFDD0426),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Center(
                child: Text(
                  'Next',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  bool get _isPasswordValid => _hasLetter && _hasNumber && _hasSpecial;

  void _updatePasswordCriteria(String value) {
    setState(() {
      _hasLetter = _letters.hasMatch(value);
      _hasNumber = _numbers.hasMatch(value);
      _hasSpecial = _special.hasMatch(value);
      if (_passwordError != null) {
        _passwordError = null;
      }
    });
  }

  Widget _buildCriteriaRow(String text, bool met) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 16,
            color: met ? const Color(0xFF66D167) : Colors.white38,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              color: met ? Colors.white : Colors.white60,
            ),
          ),
        ],
      ),
    );
  }

  void _handleNext() {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    setState(() {
      _emailError = email.contains(' ')
          ? 'Email cannot contain spaces.'
          : (_emailRegex.hasMatch(email) ? null : 'Please enter a valid email.');
      _passwordError = password.contains(' ')
          ? 'Password cannot contain spaces.'
          : (_isPasswordValid ? null : 'Password must meet all requirements.');
      _confirmError = confirm.contains(' ')
          ? 'Password cannot contain spaces.'
          : (password == confirm && confirm.isNotEmpty
              ? null
              : 'Passwords do not match.');
    });

    if (_emailError != null || _passwordError != null || _confirmError != null) {
      return;
    }

    final signupData = SignupData(email: email, password: password);
    Navigator.of(context)
        .push(softFadeSlideRoute(Signup2Screen(signupData: signupData)));
  }
}
