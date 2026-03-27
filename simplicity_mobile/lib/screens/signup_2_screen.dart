import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signup_3_screen.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';
import 'package:simplicity_mobile/widgets/animated_input_field.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class Signup2Screen extends StatefulWidget {
  const Signup2Screen({super.key});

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
  String? _selectedGender;
  List<String> _selectedGoals = [];
  DateTime? _selectedBirthday;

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
    final data = context.read<SignupCubit>().state.data;
    _firstNameController.text = data.firstName ?? '';
    _lastNameController.text = data.lastName ?? '';
    _selectedGender = data.gender;
    if (_selectedGender != null) {
      _genderController.text = _selectedGender!;
    }
    _selectedBirthday = data.dateOfBirth;
    if (_selectedBirthday != null) {
      _birthdayController.text =
          '${_selectedBirthday!.day.toString().padLeft(2, '0')}/${_selectedBirthday!.month.toString().padLeft(2, '0')}/${_selectedBirthday!.year}';
    }
    if (data.weightKg != null) {
      _weightController.text = data.weightKg!.toString();
    }
    if (data.heightCm != null) {
      _heightController.text = data.heightCm!.toString();
    }
    _selectedGoals = List<String>.from(data.goals);
    _goalsController.text = _selectedGoals.join(', ');
  }

  void _handleNext() {
    final cubit = context.read<SignupCubit>();
    final isValid = cubit.saveBodyProfile(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      gender: _selectedGender,
      birthday: _selectedBirthday,
      weightText: _weightController.text,
      heightText: _heightController.text,
      goals: _selectedGoals,
    );

    if (!isValid) return;

    Navigator.of(context).push(
      softFadeSlideRoute(
        BlocProvider.value(
          value: cubit,
          child: const Signup3Screen(),
        ),
      ),
    );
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
                        const SizedBox(height: 28),
                        _buildHeaderSection(),
                        const SizedBox(height: 20),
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
        SignupProgressBar(
          progress:
              context.read<SignupCubit>().state.isGoogleFlow ? 0.5 : 2 / 4,
        ),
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
          'BODY PROFILE',
          style: _bigTitleStyle,
        ),
        SizedBox(height: 10),
        Text(
          'Tell us about yourself so we can personalize your plan.',
          style: _smallTextStyle,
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
                label: 'First Name',
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                errorText: state.firstNameError,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]'))
                ],
                onChanged: (_) {
                  if (state.firstNameError != null) {
                    context.read<SignupCubit>().clearBodyErrors();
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
                errorText: state.lastNameError,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]'))
                ],
                onChanged: (_) {
                  if (state.lastNameError != null) {
                    context.read<SignupCubit>().clearBodyErrors();
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGenderField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) => previous.genderError != current.genderError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _genderController,
          label: 'Gender',
          readOnly: true,
          errorText: state.genderError,
          onTap: () => _showGenderPicker(),
          suffix: const Icon(
            Icons.keyboard_arrow_down,
            color: Colors.white,
            size: 22,
          ),
        );
      },
    );
  }

  Widget _buildBirthdayField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.birthdayError != current.birthdayError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _birthdayController,
          label: 'Birthday',
          readOnly: true,
          errorText: state.birthdayError,
          onTap: () => _selectBirthday(),
          suffix: const Icon(
            Icons.calendar_month,
            color: Colors.white,
            size: 20,
          ),
        );
      },
    );
  }

  Widget _buildWeightField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.weightError != current.weightError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _weightController,
          label: 'Weight',
          keyboardType: TextInputType.number,
          errorText: state.weightError,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          onChanged: (_) {
            if (state.weightError != null) {
              context.read<SignupCubit>().clearBodyErrors();
            }
          },
          trailingText: 'Kg',
        );
      },
    );
  }

  Widget _buildHeightField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.heightError != current.heightError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _heightController,
          label: 'Height',
          keyboardType: TextInputType.number,
          errorText: state.heightError,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          onChanged: (_) {
            if (state.heightError != null) {
              context.read<SignupCubit>().clearBodyErrors();
            }
          },
          trailingText: 'Cm',
        );
      },
    );
  }

  Widget _buildGoalsField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) => previous.goalError != current.goalError,
      builder: (context, state) {
        return AnimatedInputField(
          controller: _goalsController,
          label: 'Choose your goals (up to 2)',
          readOnly: true,
          errorText: state.goalError,
          onTap: () => _showGoalsPicker(),
          suffix: const Icon(
            Icons.keyboard_arrow_down,
            color: Colors.white,
            size: 22,
          ),
        );
      },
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
              color: const Color(0xFFDD0426).withValues(alpha: 0.35),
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
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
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
          fontFamily: 'Barlow',
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: Colors.white,
        ),
      ),
      onTap: () {
        setState(() {
          _selectedGender = gender;
          _genderController.text = gender;
        });
        context.read<SignupCubit>().clearBodyErrors();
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

    if (!mounted) return;
    if (picked != null) {
      setState(() {
        _selectedBirthday = picked;
        _birthdayController.text =
            '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
      });
      context.read<SignupCubit>().clearBodyErrors();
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

    final parentCubit = context.read<SignupCubit>();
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
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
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
                          fontFamily: 'Barlow',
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
                            parentCubit.clearBodyErrors();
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
                            fontFamily: 'Barlow',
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
