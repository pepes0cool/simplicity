import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signup_3_screen.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/widgets/animated_input_field.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class Signup2Screen extends StatefulWidget {
  final SignupData signupData;

  const Signup2Screen({super.key, required this.signupData});

  @override
  State<Signup2Screen> createState() => _Signup2ScreenState();
}

class _Signup2ScreenState extends State<Signup2Screen> {
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _birthdayController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _genderController = TextEditingController();
  final TextEditingController _goalsController = TextEditingController();
  final RegExp _nameRegex = RegExp(r'^[A-Za-z]+$');
  String? _selectedGender;
  List<String> _selectedGoals = [];
  DateTime? _selectedBirthday;

  String? _firstNameError;
  String? _lastNameError;
  String? _genderError;
  String? _birthdayError;
  String? _weightError;
  String? _heightError;
  String? _goalError;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
  }

  void _handleNext() {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final weight = double.tryParse(_weightController.text.trim());
    final height = double.tryParse(_heightController.text.trim());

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
      _genderError = _selectedGender == null ? 'Please choose gender' : null;
      _birthdayError =
          _selectedBirthday == null ? 'Please pick your birthday' : null;
      _weightError = weight == null
          ? 'Weight is required'
          : (weight < 30 || weight > 300
              ? 'Enter weight between 30-300 kg'
              : null);
      _heightError = height == null
          ? 'Height is required'
          : (height < 120 || height > 250
              ? 'Enter height between 120-250 cm'
              : null);
      _goalError =
          _selectedGoals.isEmpty ? 'Please choose at least one goal' : null;
    });

    if (_firstNameError != null ||
        _lastNameError != null ||
        _genderError != null ||
        _birthdayError != null ||
        _weightError != null ||
        _heightError != null ||
        _goalError != null) {
      return;
    }

    final updated = widget.signupData.copyWith(
      firstName: firstName,
      lastName: lastName,
      gender: _selectedGender,
      dateOfBirth: _selectedBirthday,
      weightKg: weight,
      heightCm: height,
      goals: _selectedGoals,
    );

    Navigator.of(context)
        .push(softFadeSlideRoute(Signup3Screen(signupData: updated)));
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _birthdayController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _genderController.dispose();
    _goalsController.dispose();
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
                const SizedBox(height: 125),
                _buildHeaderSection(),
                const SizedBox(height: 24),
                _buildProgressIndicator(),
                const SizedBox(height: 24),
                _buildNameFields(),
                const SizedBox(height: 12),
                _buildGenderField(),
                const SizedBox(height: 12),
                _buildBirthdayField(),
                const SizedBox(height: 12),
                _buildWeightField(),
                const SizedBox(height: 12),
                _buildHeightField(),
                const SizedBox(height: 12),
                _buildGoalsField(),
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
          'BODY PROFILE',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 10),
        Text(
          'Tell us about yourself so we can personalize your plan.',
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
          '2/3',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.white,
            height: 1.5,
          ),
        ),
        SizedBox(height: 8),
        SignupProgressBar(progress: 2 / 3),
      ],
    );
  }

  Widget _buildNameFields() {
    return Row(
      children: [
        Expanded(
          child: AnimatedInputField(
            controller: _firstNameController,
            label: 'First Name',
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            errorText: _firstNameError,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]'))],
            onChanged: (_) {
              if (_firstNameError != null) {
                setState(() => _firstNameError = null);
              }
            },
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AnimatedInputField(
            controller: _lastNameController,
            label: 'Last Name',
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            errorText: _lastNameError,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]'))],
            onChanged: (_) {
              if (_lastNameError != null) {
                setState(() => _lastNameError = null);
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGenderField() {
    return AnimatedInputField(
      controller: _genderController,
      label: 'Gender',
      readOnly: true,
      errorText: _genderError,
      onTap: () => _showGenderPicker(),
      suffix: const Icon(
        Icons.keyboard_arrow_down,
        color: Colors.white,
        size: 22,
      ),
    );
  }

  Widget _buildBirthdayField() {
    return AnimatedInputField(
      controller: _birthdayController,
      label: 'Birthday',
      readOnly: true,
      errorText: _birthdayError,
      onTap: () => _selectBirthday(),
      suffix: const Icon(
        Icons.calendar_month,
        color: Colors.white,
        size: 20,
      ),
    );
  }

  Widget _buildWeightField() {
    return AnimatedInputField(
      controller: _weightController,
      label: 'Weight',
      keyboardType: TextInputType.number,
      errorText: _weightError,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
      onChanged: (_) {
        if (_weightError != null) {
          setState(() => _weightError = null);
        }
      },
      trailingText: 'Kg',
    );
  }

  Widget _buildHeightField() {
    return AnimatedInputField(
      controller: _heightController,
      label: 'Height',
      keyboardType: TextInputType.number,
      errorText: _heightError,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
      onChanged: (_) {
        if (_heightError != null) {
          setState(() => _heightError = null);
        }
      },
      trailingText: 'Cm',
    );
  }

  Widget _buildGoalsField() {
    return AnimatedInputField(
      controller: _goalsController,
      label: 'Choose your goals (up to 2)',
      readOnly: true,
      errorText: _goalError,
      onTap: () => _showGoalsPicker(),
      suffix: const Icon(
        Icons.keyboard_arrow_down,
        color: Colors.white,
        size: 22,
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

  void _showGenderPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1B1D1F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              const Text(
                'Select Gender',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const Divider(color: Color(0xFF454C53)),
              _buildGenderOption('Male'),
              _buildGenderOption('Female'),
              _buildGenderOption('Other'),
              _buildGenderOption('Prefer not to say'),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGenderOption(String gender) {
    return ListTile(
      title: Text(
        gender,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: Colors.white,
        ),
      ),
      onTap: () {
        setState(() {
          _selectedGender = gender;
          _genderError = null;
          _genderController.text = gender;
        });
        Navigator.pop(context);
      },
    );
  }

  void _selectBirthday() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFFDD0426),
              onPrimary: Colors.white,
              surface: Color(0xFF1B1D1F),
              onSurface: Colors.white,
            ), dialogTheme: DialogThemeData(backgroundColor: const Color(0xFF1B1D1F)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedBirthday = picked;
        _birthdayError = null;
        _birthdayController.text =
            '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
      });
    }
  }

  void _showGoalsPicker() {
    final List<String> availableGoals = [
      'Weight Loss',
      'Muscle Gain',
      'Improve Endurance',
      'Increase Flexibility',
      'General Fitness',
      'Sports Performance',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1B1D1F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 16),
                  const Text(
                    'Choose your goals (up to 2)',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const Divider(color: Color(0xFF454C53)),
                  ...availableGoals.map((goal) {
                    final isSelected = _selectedGoals.contains(goal);
                    return CheckboxListTile(
                      title: Text(
                        goal,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                        ),
                      ),
                      value: isSelected,
                      activeColor: const Color(0xFFDD0426),
                      checkColor: Colors.white,
                      onChanged: (bool? value) {
                        setModalState(() {
                          if (value == true) {
                            if (_selectedGoals.length < 2) {
                              _selectedGoals.add(goal);
                            }
                          } else {
                            _selectedGoals.remove(goal);
                          }
                          if (_selectedGoals.isNotEmpty) {
                            _goalError = null;
                          }
                          _goalsController.text = _selectedGoals.join(', ');
                        });
                        setState(() {});
                      },
                    );
                  }),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDD0426),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        child: const Text(
                          'Done',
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
                ],
              ),
            );
          },
        );
      },
    );
  }
}
