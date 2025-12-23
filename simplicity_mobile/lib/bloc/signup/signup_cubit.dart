import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';

enum SignupStatus { idle, submitting, success, failure }

const _unset = Object();

class PasswordCriteria {
  final bool hasMinLength;
  final bool hasLetter;
  final bool hasNumber;
  final bool hasSpecial;

  const PasswordCriteria({
    this.hasMinLength = false,
    this.hasLetter = false,
    this.hasNumber = false,
    this.hasSpecial = false,
  });

  bool get isValid => hasMinLength && hasLetter && hasNumber && hasSpecial;

  PasswordCriteria copyWith({
    bool? hasMinLength,
    bool? hasLetter,
    bool? hasNumber,
    bool? hasSpecial,
  }) {
    return PasswordCriteria(
      hasMinLength: hasMinLength ?? this.hasMinLength,
      hasLetter: hasLetter ?? this.hasLetter,
      hasNumber: hasNumber ?? this.hasNumber,
      hasSpecial: hasSpecial ?? this.hasSpecial,
    );
  }
}

class SignupState {
  final SignupData data;
  final SignupStatus status;
  final String? message;
  final String? firstNameError;
  final String? lastNameError;
  final String? emailError;
  final String? passwordError;
  final String? confirmError;
  final String? genderError;
  final String? birthdayError;
  final String? weightError;
  final String? heightError;
  final String? goalError;
  final PasswordCriteria passwordCriteria;

  const SignupState({
    required this.data,
    this.status = SignupStatus.idle,
    this.message,
    this.firstNameError,
    this.lastNameError,
    this.emailError,
    this.passwordError,
    this.confirmError,
    this.genderError,
    this.birthdayError,
    this.weightError,
    this.heightError,
    this.goalError,
    this.passwordCriteria = const PasswordCriteria(),
  });

  factory SignupState.initial() => SignupState(data: SignupData.initial());

  SignupState copyWith({
    SignupData? data,
    SignupStatus? status,
    String? message,
    Object? firstNameError = _unset,
    Object? lastNameError = _unset,
    Object? emailError = _unset,
    Object? passwordError = _unset,
    Object? confirmError = _unset,
    Object? genderError = _unset,
    Object? birthdayError = _unset,
    Object? weightError = _unset,
    Object? heightError = _unset,
    Object? goalError = _unset,
    PasswordCriteria? passwordCriteria,
    bool clearMessage = false,
  }) {
    return SignupState(
      data: data ?? this.data,
      status: status ?? this.status,
      message: clearMessage ? null : (message ?? this.message),
      firstNameError:
          identical(firstNameError, _unset) ? this.firstNameError : firstNameError as String?,
      lastNameError:
          identical(lastNameError, _unset) ? this.lastNameError : lastNameError as String?,
      emailError:
          identical(emailError, _unset) ? this.emailError : emailError as String?,
      passwordError:
          identical(passwordError, _unset) ? this.passwordError : passwordError as String?,
      confirmError:
          identical(confirmError, _unset) ? this.confirmError : confirmError as String?,
      genderError:
          identical(genderError, _unset) ? this.genderError : genderError as String?,
      birthdayError:
          identical(birthdayError, _unset) ? this.birthdayError : birthdayError as String?,
      weightError:
          identical(weightError, _unset) ? this.weightError : weightError as String?,
      heightError:
          identical(heightError, _unset) ? this.heightError : heightError as String?,
      goalError: identical(goalError, _unset) ? this.goalError : goalError as String?,
      passwordCriteria: passwordCriteria ?? this.passwordCriteria,
    );
  }
}

class SignupCubit extends Cubit<SignupState> {
  SignupCubit() : super(SignupState.initial());

  static const int minPasswordLength = 8;
  final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final RegExp _nameRegex = RegExp(r'^[A-Za-z]+$');
  final RegExp _letters = RegExp(r'[A-Za-z]');
  final RegExp _numbers = RegExp(r'[0-9]');
  final RegExp _special = RegExp(r'[!@#\$%^&*(),.?":{}|<>]');

  void onEmailChanged(String email) {
    emit(
      state.copyWith(
        data: state.data.copyWith(email: email.trim()),
        emailError: null,
        clearMessage: true,
      ),
    );
  }

  void onPasswordChanged(String password) {
    final criteria = _evaluatePassword(password);
    emit(
      state.copyWith(
        data: state.data.copyWith(password: password),
        passwordCriteria: criteria,
        passwordError: null,
        confirmError: null,
        clearMessage: true,
      ),
    );
  }

  void clearEmailError() {
    emit(state.copyWith(emailError: null, clearMessage: true));
  }

  void clearPasswordError() {
    emit(state.copyWith(passwordError: null, clearMessage: true));
  }

  void clearAccountErrors() {
    emit(
      state.copyWith(
        firstNameError: null,
        lastNameError: null,
        emailError: null,
        passwordError: null,
        confirmError: null,
        clearMessage: true,
      ),
    );
  }

  void clearBodyErrors() {
    emit(
      state.copyWith(
        firstNameError: null,
        lastNameError: null,
        genderError: null,
        birthdayError: null,
        weightError: null,
        heightError: null,
        goalError: null,
        clearMessage: true,
      ),
    );
  }

  bool saveAccountInfo({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String confirmPassword,
  }) {
    final trimmedFirst = firstName.trim();
    final trimmedLast = lastName.trim();
    final trimmedEmail = email.trim();
    final trimmedPassword = password.trim();
    final trimmedConfirm = confirmPassword.trim();

    final criteria = _evaluatePassword(trimmedPassword);

    final firstNameError = trimmedFirst.isEmpty
        ? 'First name is required'
        : (_nameRegex.hasMatch(trimmedFirst)
            ? null
            : 'Use letters only, no spaces or symbols.');
    final lastNameError = trimmedLast.isEmpty
        ? 'Last name is required'
        : (_nameRegex.hasMatch(trimmedLast)
            ? null
            : 'Use letters only, no spaces or symbols.');
    final emailError = trimmedEmail.contains(' ')
        ? 'Email cannot contain spaces.'
        : (_emailRegex.hasMatch(trimmedEmail)
            ? null
            : 'Please enter a valid email.');
    final passwordError = trimmedPassword.contains(' ')
        ? 'Password cannot contain spaces.'
        : (_passwordError(criteria));
    final confirmError = trimmedConfirm.contains(' ')
        ? 'Password cannot contain spaces.'
        : (trimmedPassword == trimmedConfirm && trimmedConfirm.isNotEmpty
            ? null
            : 'Passwords do not match.');

    final hasError = [
      firstNameError,
      lastNameError,
      emailError,
      passwordError,
      confirmError,
    ].any((e) => e != null);

    emit(
      state.copyWith(
        data: state.data.copyWith(
          firstName: trimmedFirst,
          lastName: trimmedLast,
          email: trimmedEmail,
          password: trimmedPassword,
        ),
        firstNameError: firstNameError,
        lastNameError: lastNameError,
        emailError: emailError,
        passwordError: passwordError,
        confirmError: confirmError,
        passwordCriteria: criteria,
        clearMessage: true,
      ),
    );

    return !hasError;
  }

  bool saveBodyProfile({
    required String firstName,
    required String lastName,
    required String? gender,
    required DateTime? birthday,
    required String weightText,
    required String heightText,
    required List<String> goals,
    String? location,
  }) {
    final trimmedFirst = firstName.trim();
    final trimmedLast = lastName.trim();

    final weight = double.tryParse(weightText.trim());
    final height = double.tryParse(heightText.trim());

    final firstNameError = trimmedFirst.isEmpty
        ? 'First name is required'
        : (_nameRegex.hasMatch(trimmedFirst)
            ? null
            : 'Use letters only, no spaces or symbols.');
    final lastNameError = trimmedLast.isEmpty
        ? 'Last name is required'
        : (_nameRegex.hasMatch(trimmedLast)
            ? null
            : 'Use letters only, no spaces or symbols.');
    final genderError = gender == null ? 'Please choose gender' : null;
    final birthdayError =
        birthday == null ? 'Please pick your birthday' : null;
    final weightError = weight == null
        ? 'Weight is required'
        : (weight < 30 || weight > 300
            ? 'Enter weight between 30-300 kg'
            : null);
    final heightError = height == null
        ? 'Height is required'
        : (height < 120 || height > 250
            ? 'Enter height between 120-250 cm'
            : null);
    final goalError =
        goals.isEmpty ? 'Please choose at least one goal' : null;

    final hasError = [
      firstNameError,
      lastNameError,
      genderError,
      birthdayError,
      weightError,
      heightError,
      goalError,
    ].any((e) => e != null);

    emit(
      state.copyWith(
        data: state.data.copyWith(
          firstName: trimmedFirst,
          lastName: trimmedLast,
          gender: gender,
          dateOfBirth: birthday,
          weightKg: weight,
          heightCm: height,
          goals: goals,
          location: location ?? state.data.location,
        ),
        firstNameError: firstNameError,
        lastNameError: lastNameError,
        genderError: genderError,
        birthdayError: birthdayError,
        weightError: weightError,
        heightError: heightError,
        goalError: goalError,
        clearMessage: true,
      ),
    );

    return !hasError;
  }

  void setActiveType(String activeType) {
    emit(
      state.copyWith(
        data: state.data.copyWith(activeType: activeType),
        clearMessage: true,
      ),
    );
  }

  Future<void> submitSignup() async {
    emit(
      state.copyWith(
        status: SignupStatus.submitting,
        clearMessage: true,
      ),
    );

    try {
      await ApiService.register(state.data);
      // Hydrate AI profile from signup details (height/weight/goal/activity).
      AiPersonalizationService.hydrateFromSignup(state.data);
      await ApiService.login(
        email: state.data.email,
        password: state.data.password,
      );
      emit(state.copyWith(status: SignupStatus.success));
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          status: SignupStatus.failure,
          emailError: _maybeEmailExistsError(error),
          message: friendlyErrorMessage(error),
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: SignupStatus.failure,
          message: friendlyErrorMessage(error),
        ),
      );
    }
  }

  PasswordCriteria _evaluatePassword(String password) {
    return PasswordCriteria(
      hasMinLength: password.length >= minPasswordLength,
      hasLetter: _letters.hasMatch(password),
      hasNumber: _numbers.hasMatch(password),
      hasSpecial: _special.hasMatch(password),
    );
  }

  String? _passwordError(PasswordCriteria criteria) {
    if (criteria.isValid) return null;

    final missing = <String>[];
    if (!criteria.hasMinLength) {
      missing.add('$minPasswordLength+ characters');
    }
    if (!criteria.hasLetter) missing.add('a letter');
    if (!criteria.hasNumber) missing.add('a number');
    if (!criteria.hasSpecial) missing.add('a special character');

    return 'Password must include ${missing.join(', ')}.';
  }

  String? _maybeEmailExistsError(ApiException error) {
    final lower = error.message.toLowerCase();
    if (error.statusCode == 409 ||
        (lower.contains('email') &&
            (lower.contains('exist') ||
                lower.contains('registered') ||
                lower.contains('used')))) {
      return 'This email is already registered.';
    }
    return null;
  }
}
