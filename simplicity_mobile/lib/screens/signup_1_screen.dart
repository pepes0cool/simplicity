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
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final RegExp _nameRegex = RegExp(r'^[A-Za-z]+$');
  final RegExp _letters = RegExp(r'[A-Za-z]');
  final RegExp _numbers = RegExp(r'[0-9]');
  final RegExp _special = RegExp(r'[!@#\$%^&*(),.?":{}|<>]');
  String? _firstNameError;
  String? _lastNameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  bool _hasLetter = false;
  bool _hasNumber = false;
  bool _hasSpecial = false;

  static const TextStyle _bigTitleStyle = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w900,
    fontSize: 32,
    height: 1.5,
    letterSpacing: 0,
    color: Colors.white,
  );

  static const TextStyle _smallTextStyle = TextStyle(
    fontFamily: 'FS PF BeauSans Pro',
    fontWeight: FontWeight.w400,
    fontSize: 16,
    height: 1.5,
    letterSpacing: 0,
    color: Color(0xFFA5A5A5),
  );
  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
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
        decoration: const BoxDecoration(color: Color(0xFF121213)),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildTopRow(context),
                        const SizedBox(height: 32),
                        _buildHeaderSection(),
                        const SizedBox(height: 20),
                        _buildNameFields(),
                        const SizedBox(height: 12),
                        _buildEmailField(),
                        const SizedBox(height: 12),
                        _buildPasswordField(),
                        const SizedBox(height: 12),
                        _buildConfirmPasswordField(),
                        const SizedBox(height: 28),
                        _buildActionButtons(),
                        const SizedBox(height: 20),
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
        const SignupProgressBar(progress: 1 / 3),
        const Spacer(),
        const SizedBox(width: 22),
      ],
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: const [
        Text(
          'ACCOUNT SETUP',
          style: _bigTitleStyle,
        ),
        SizedBox(height: 10),
        Text(
          'Enter your information to begin your personalized fitness journey today.',
          style: _smallTextStyle,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildNameFields() {
    return Row(
      children: [
        Expanded(
          child: AnimatedInputField(
            controller: _firstNameController,
            label: 'First name',
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            errorText: _firstNameError,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]'))],
            onChanged: (_) {
              if (_firstNameError != null) setState(() => _firstNameError = null);
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedInputField(
            controller: _lastNameController,
            label: 'Last name',
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            errorText: _lastNameError,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]'))],
            onChanged: (_) {
              if (_lastNameError != null) setState(() => _lastNameError = null);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator() => const SizedBox.shrink();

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
        if (_passwordController.text.isNotEmpty && !_isPasswordValid) ...[
          _buildCriteriaRow('Contains a letter', _hasLetter),
          _buildCriteriaRow('Contains a number', _hasNumber),
          _buildCriteriaRow('Contains a special character', _hasSpecial),
        ],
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
    return GestureDetector(
      onTap: _handleNext,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFFFF3366),
              Color(0xFFDD0426),
            ],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFDD0426).withOpacity(0.35),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Center(
          child: Text(
            'Next',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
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
              fontFamily: 'Barlow',
              fontSize: 12,
              color: met ? Colors.white : Colors.white60,
            ),
          ),
        ],
      ),
    );
  }

  void _handleNext() {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    setState(() {
      _firstNameError = firstName.isEmpty
          ? 'First name is required'
          : (_nameRegex.hasMatch(firstName)
              ? null
              : 'Use letters only, no spaces or symbols.');
      _lastNameError = lastName.isEmpty
          ? 'Last name is required'
          : (_nameRegex.hasMatch(lastName)
              ? null
              : 'Use letters only, no spaces or symbols.');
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

    if (_firstNameError != null ||
        _lastNameError != null ||
        _emailError != null ||
        _passwordError != null ||
        _confirmError != null) {
      return;
    }

    final signupData = SignupData(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
    );
    Navigator.of(context)
        .push(softFadeSlideRoute(Signup2Screen(signupData: signupData)));
  }
}
