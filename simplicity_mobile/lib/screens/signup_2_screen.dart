import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_gradients.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/signup_3_screen.dart';
import 'package:simplicity_mobile/widgets/signup_progress_bar.dart';
import 'package:simplicity_mobile/widgets/animated_input_field.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

final RegExp _nameInputRegex = RegExp(r"[A-Za-zÀ-ÖØ-öø-ÿĀ-žḀ-ỿ' -]");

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
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final FocusNode _firstNameFocusNode = FocusNode();
  final FocusNode _lastNameFocusNode = FocusNode();
  final FocusNode _weightFocusNode = FocusNode();
  final FocusNode _heightFocusNode = FocusNode();
  String? _selectedGender;
  List<String> _selectedGoals = [];
  DateTime? _selectedBirthday;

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
        BlocProvider.value(value: cubit, child: const Signup3Screen()),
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
    _firstNameFocusNode.dispose();
    _lastNameFocusNode.dispose();
    _weightFocusNode.dispose();
    _heightFocusNode.dispose();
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
                    child: Form(
                      key: _formKey,
                      child: FocusTraversalGroup(
                        policy: OrderedTraversalPolicy(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildTopRow(context),
                            const SizedBox(height: AppSpacing.s28),
                            _buildHeaderSection(),
                            const SizedBox(height: AppSpacing.lg),
                            _buildNameFields(),
                            const SizedBox(height: AppSpacing.sm),
                            _buildGenderField(),
                            const SizedBox(height: AppSpacing.sm),
                            _buildBirthdayField(),
                            const SizedBox(height: AppSpacing.sm),
                            _buildWeightField(),
                            const SizedBox(height: AppSpacing.sm),
                            _buildHeightField(),
                            const SizedBox(height: AppSpacing.sm),
                            _buildGoalsField(),
                            const SizedBox(height: AppSpacing.s28),
                            _buildActionButtons(),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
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
          progress: context.read<SignupCubit>().state.isGoogleFlow
              ? 0.5
              : 2 / 4,
        ),
        const Spacer(),
        const SizedBox(width: AppSpacing.s22),
      ],
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: const [
        Text('BODY PROFILE', style: AppTextStyles.authHeroTitle),
        SizedBox(height: AppSpacing.s10),
        Text(
          'Tell us about yourself so we can personalize your plan.',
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
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: AnimatedInputField(
                  controller: _firstNameController,
                  focusNode: _firstNameFocusNode,
                  label: 'First Name',
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _lastNameFocusNode.requestFocus(),
                  errorText: state.firstNameError,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(_nameInputRegex),
                  ],
                  onChanged: (_) {
                    if (state.firstNameError != null) {
                      context.read<SignupCubit>().clearBodyErrors();
                    }
                  },
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(2),
                child: AnimatedInputField(
                  controller: _lastNameController,
                  focusNode: _lastNameFocusNode,
                  label: 'Last Name',
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _weightFocusNode.requestFocus(),
                  errorText: state.lastNameError,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(_nameInputRegex),
                  ],
                  onChanged: (_) {
                    if (state.lastNameError != null) {
                      context.read<SignupCubit>().clearBodyErrors();
                    }
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGenderField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.genderError != current.genderError,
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
        return FocusTraversalOrder(
          order: const NumericFocusOrder(3),
          child: AnimatedInputField(
            controller: _weightController,
            focusNode: _weightFocusNode,
            label: 'Weight',
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _heightFocusNode.requestFocus(),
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
          ),
        );
      },
    );
  }

  Widget _buildHeightField() {
    return BlocBuilder<SignupCubit, SignupState>(
      buildWhen: (previous, current) =>
          previous.heightError != current.heightError,
      builder: (context, state) {
        return FocusTraversalOrder(
          order: const NumericFocusOrder(4),
          child: AnimatedInputField(
            controller: _heightController,
            focusNode: _heightFocusNode,
            label: 'Height',
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _handleNext(),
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
          ),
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
        child: const Center(
          child: Text('Next', style: AppTextStyles.buttonLabel),
        ),
      ),
    );
  }

  void _showGenderPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xxl)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Select Gender',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Divider(color: AppColors.borderStrong),
              _buildGenderOption('Male'),
              _buildGenderOption('Female'),
              _buildGenderOption('Other'),
              _buildGenderOption('Prefer not to say'),
              const SizedBox(height: AppSpacing.md),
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
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: AppColors.surface,
              onSurface: Colors.white,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: AppColors.surface,
            ),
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
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xxl)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Choose your goals (up to 2)',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const Divider(color: AppColors.borderStrong),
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
                      activeColor: AppColors.primary,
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
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.r5),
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
