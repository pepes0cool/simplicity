import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/app_intro_service.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';

const _unset = Object();

enum SignupPhase { collectingDetails, awaitingOtp, completed }

enum SignupMode { manual, google }

enum SignupRequestOtpStatus { initial, inProgress, success, failure }

enum SignupVerifyOtpStatus { initial, inProgress, success, failure }

enum SignupResendOtpStatus { initial, inProgress, success, failure }

enum SignupEmailCheckStatus { initial, inProgress, success, failure }

enum SignupGoogleStatus { initial, inProgress, success, failure }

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
  final SignupPhase phase;
  final SignupMode mode;
  final SignupRequestOtpStatus requestOtpStatus;
  final SignupVerifyOtpStatus verifyOtpStatus;
  final SignupResendOtpStatus resendOtpStatus;
  final SignupEmailCheckStatus emailCheckStatus;
  final SignupGoogleStatus googleSignupStatus;
  final String? message;
  final String? firstNameError;
  final String? lastNameError;
  final String? emailError;
  final String? passwordError;
  final String? confirmError;
  final String? otpError;
  final String? genderError;
  final String? birthdayError;
  final String? weightError;
  final String? heightError;
  final String? goalError;
  final PasswordCriteria passwordCriteria;

  const SignupState({
    required this.data,
    this.phase = SignupPhase.collectingDetails,
    this.mode = SignupMode.manual,
    this.requestOtpStatus = SignupRequestOtpStatus.initial,
    this.verifyOtpStatus = SignupVerifyOtpStatus.initial,
    this.resendOtpStatus = SignupResendOtpStatus.initial,
    this.emailCheckStatus = SignupEmailCheckStatus.initial,
    this.googleSignupStatus = SignupGoogleStatus.initial,
    this.message,
    this.firstNameError,
    this.lastNameError,
    this.emailError,
    this.passwordError,
    this.confirmError,
    this.otpError,
    this.genderError,
    this.birthdayError,
    this.weightError,
    this.heightError,
    this.goalError,
    this.passwordCriteria = const PasswordCriteria(),
  });

  factory SignupState.initial() => SignupState(data: SignupData.initial());

  bool get isRequestingOtp =>
      requestOtpStatus == SignupRequestOtpStatus.inProgress;

  bool get isVerifyingOtp =>
      verifyOtpStatus == SignupVerifyOtpStatus.inProgress;

  bool get isResendingOtp =>
      resendOtpStatus == SignupResendOtpStatus.inProgress;

  bool get isCheckingEmailAvailability =>
      emailCheckStatus == SignupEmailCheckStatus.inProgress;

  bool get isCompletingGoogleSignup =>
      googleSignupStatus == SignupGoogleStatus.inProgress;

  bool get isGoogleFlow => mode == SignupMode.google;

  bool get isBusy =>
      isRequestingOtp ||
      isVerifyingOtp ||
      isResendingOtp ||
      isCheckingEmailAvailability ||
      isCompletingGoogleSignup;

  SignupState copyWith({
    SignupData? data,
    SignupPhase? phase,
    SignupMode? mode,
    SignupRequestOtpStatus? requestOtpStatus,
    SignupVerifyOtpStatus? verifyOtpStatus,
    SignupResendOtpStatus? resendOtpStatus,
    SignupEmailCheckStatus? emailCheckStatus,
    SignupGoogleStatus? googleSignupStatus,
    String? message,
    Object? firstNameError = _unset,
    Object? lastNameError = _unset,
    Object? emailError = _unset,
    Object? passwordError = _unset,
    Object? confirmError = _unset,
    Object? otpError = _unset,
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
      phase: phase ?? this.phase,
      mode: mode ?? this.mode,
      requestOtpStatus: requestOtpStatus ?? this.requestOtpStatus,
      verifyOtpStatus: verifyOtpStatus ?? this.verifyOtpStatus,
      resendOtpStatus: resendOtpStatus ?? this.resendOtpStatus,
      emailCheckStatus: emailCheckStatus ?? this.emailCheckStatus,
      googleSignupStatus: googleSignupStatus ?? this.googleSignupStatus,
      message: clearMessage ? null : (message ?? this.message),
      firstNameError: identical(firstNameError, _unset)
          ? this.firstNameError
          : firstNameError as String?,
      lastNameError: identical(lastNameError, _unset)
          ? this.lastNameError
          : lastNameError as String?,
      emailError: identical(emailError, _unset)
          ? this.emailError
          : emailError as String?,
      passwordError: identical(passwordError, _unset)
          ? this.passwordError
          : passwordError as String?,
      confirmError: identical(confirmError, _unset)
          ? this.confirmError
          : confirmError as String?,
      otpError: identical(otpError, _unset)
          ? this.otpError
          : otpError as String?,
      genderError: identical(genderError, _unset)
          ? this.genderError
          : genderError as String?,
      birthdayError: identical(birthdayError, _unset)
          ? this.birthdayError
          : birthdayError as String?,
      weightError: identical(weightError, _unset)
          ? this.weightError
          : weightError as String?,
      heightError: identical(heightError, _unset)
          ? this.heightError
          : heightError as String?,
      goalError: identical(goalError, _unset)
          ? this.goalError
          : goalError as String?,
      passwordCriteria: passwordCriteria ?? this.passwordCriteria,
    );
  }
}

class SignupCubit extends Cubit<SignupState> {
  SignupCubit() : super(SignupState.initial());

  SignupCubit.google({
    required String signupToken,
    required String email,
    String? firstName,
    String? lastName,
  }) : super(
         SignupState.initial().copyWith(
           mode: SignupMode.google,
           data: SignupData.initial().copyWith(
             email: email,
             password: '',
             googleSignupToken: signupToken,
             firstName: firstName,
             lastName: lastName,
           ),
         ),
       );

  static const int minPasswordLength = 8;
  final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final RegExp _nameRegex = RegExp(
    r"^[A-Za-zÀ-ÖØ-öø-ÿĀ-žḀ-ỿ]+(?:[ '\-][A-Za-zÀ-ÖØ-öø-ÿĀ-žḀ-ỿ]+)*$",
  );
  final RegExp _letters = RegExp(r'[A-Za-z]');
  final RegExp _numbers = RegExp(r'[0-9]');
  final RegExp _special = RegExp(r'[!@#\$%^&*(),.?":{}|<>]');

  void onEmailChanged(String email) {
    emit(
      _withEditedSignupData(
        state.data.copyWith(email: email.trim()),
        emailError: null,
      ),
    );
  }

  void onPasswordChanged(String password) {
    final criteria = _evaluatePassword(password);
    emit(
      _withEditedSignupData(
        state.data.copyWith(password: password),
        passwordCriteria: criteria,
        passwordError: null,
        confirmError: null,
      ),
    );
  }

  void clearEmailError() {
    emit(state.copyWith(emailError: null, clearMessage: true));
  }

  void clearPasswordError() {
    emit(state.copyWith(passwordError: null, clearMessage: true));
  }

  void clearOtpError() {
    emit(
      state.copyWith(
        verifyOtpStatus: SignupVerifyOtpStatus.initial,
        otpError: null,
        clearMessage: true,
      ),
    );
  }

  void clearAccountErrors() {
    emit(
      state.copyWith(
        firstNameError: null,
        lastNameError: null,
        emailError: null,
        passwordError: null,
        confirmError: null,
        otpError: null,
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
        ? 'First name is required.'
        : (_nameRegex.hasMatch(trimmedFirst)
              ? null
              : 'Use letters, spaces, apostrophes, or hyphens only.');
    final lastNameError = trimmedLast.isEmpty
        ? 'Last name is required.'
        : (_nameRegex.hasMatch(trimmedLast)
              ? null
              : 'Use letters, spaces, apostrophes, or hyphens only.');
    final emailError = trimmedEmail.contains(' ')
        ? 'Email cannot contain spaces.'
        : (_emailRegex.hasMatch(trimmedEmail)
              ? null
              : 'Enter a valid email address.');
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
      _withEditedSignupData(
        state.data.copyWith(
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
        otpError: null,
        passwordCriteria: criteria,
      ),
    );

    return !hasError;
  }

  Future<bool> validateAccountInfo({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final isLocallyValid = saveAccountInfo(
      firstName: firstName,
      lastName: lastName,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
    );
    if (!isLocallyValid) return false;

    emit(
      state.copyWith(
        emailCheckStatus: SignupEmailCheckStatus.inProgress,
        emailError: null,
        clearMessage: true,
      ),
    );

    try {
      final result = await ApiService.checkEmailAvailability(email.trim());
      if (!result.isAvailable) {
        final message = result.message ?? 'This email is already registered.';
        emit(
          state.copyWith(
            emailCheckStatus: SignupEmailCheckStatus.failure,
            emailError: message,
            message: message,
          ),
        );
        return false;
      }

      emit(
        state.copyWith(
          emailCheckStatus: SignupEmailCheckStatus.success,
          emailError: null,
          message: result.message,
        ),
      );
      return true;
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          emailCheckStatus: SignupEmailCheckStatus.failure,
          emailError: error.field == 'email' ? error.message : null,
          message: friendlyErrorMessage(error),
        ),
      );
      return false;
    } catch (error) {
      emit(
        state.copyWith(
          emailCheckStatus: SignupEmailCheckStatus.failure,
          message: friendlyErrorMessage(error),
        ),
      );
      return false;
    }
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
        ? 'First name is required.'
        : (_nameRegex.hasMatch(trimmedFirst)
              ? null
              : 'Use letters, spaces, apostrophes, or hyphens only.');
    final lastNameError = trimmedLast.isEmpty
        ? 'Last name is required.'
        : (_nameRegex.hasMatch(trimmedLast)
              ? null
              : 'Use letters, spaces, apostrophes, or hyphens only.');
    final genderError = gender == null ? 'Please select a gender.' : null;
    final birthdayError = birthday == null
        ? 'Please select your date of birth.'
        : null;
    final weightError = weight == null
        ? 'Weight is required.'
        : (weight < 30 || weight > 300
              ? 'Enter a weight between 30 and 300 kg.'
              : null);
    final heightError = height == null
        ? 'Height is required.'
        : (height < 120 || height > 250
              ? 'Enter a height between 120 and 250 cm.'
              : null);
    final goalError = goals.isEmpty ? 'Select at least one goal.' : null;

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
      _withEditedSignupData(
        state.data.copyWith(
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
      ),
    );

    return !hasError;
  }

  void setActiveType(String activeType) {
    emit(_withEditedSignupData(state.data.copyWith(activeType: activeType)));
  }

  Future<void> requestSignupOtp() async {
    if (state.isBusy) return;

    emit(
      state.copyWith(
        requestOtpStatus: SignupRequestOtpStatus.inProgress,
        verifyOtpStatus: SignupVerifyOtpStatus.initial,
        resendOtpStatus: SignupResendOtpStatus.initial,
        emailCheckStatus: SignupEmailCheckStatus.success,
        emailError: null,
        otpError: null,
        clearMessage: true,
      ),
    );

    try {
      final message = state.isGoogleFlow
          ? await ApiService.requestGoogleSignupOtp(state.data)
          : await ApiService.requestSignupOtp(state.data);
      emit(
        state.copyWith(
          phase: SignupPhase.awaitingOtp,
          requestOtpStatus: SignupRequestOtpStatus.success,
          verifyOtpStatus: SignupVerifyOtpStatus.initial,
          resendOtpStatus: SignupResendOtpStatus.initial,
          otpError: null,
          message:
              message ?? 'OTP sent to your email. Please verify to continue.',
        ),
      );
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          phase: SignupPhase.collectingDetails,
          requestOtpStatus: SignupRequestOtpStatus.failure,
          emailError:
              _maybeEmailExistsError(error) ??
              (error.field == 'email' ? error.message : null),
          message: friendlyErrorMessage(error),
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          phase: SignupPhase.collectingDetails,
          requestOtpStatus: SignupRequestOtpStatus.failure,
          message: friendlyErrorMessage(error),
        ),
      );
    }
  }

  Future<void> resendSignupOtp() async {
    if (state.phase != SignupPhase.awaitingOtp) {
      await requestSignupOtp();
      return;
    }
    if (state.isBusy) return;

    emit(
      state.copyWith(
        resendOtpStatus: SignupResendOtpStatus.inProgress,
        otpError: null,
        clearMessage: true,
      ),
    );

    try {
      final message = state.isGoogleFlow
          ? await ApiService.requestGoogleSignupOtp(state.data)
          : await ApiService.requestSignupOtp(state.data);
      emit(
        state.copyWith(
          phase: SignupPhase.awaitingOtp,
          requestOtpStatus: SignupRequestOtpStatus.success,
          resendOtpStatus: SignupResendOtpStatus.success,
          verifyOtpStatus: SignupVerifyOtpStatus.initial,
          otpError: null,
          message:
              message ?? 'A new verification code has been sent to your email.',
        ),
      );
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          resendOtpStatus: SignupResendOtpStatus.failure,
          emailError:
              _maybeEmailExistsError(error) ??
              (error.field == 'email' ? error.message : null),
          message: friendlyErrorMessage(error),
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          resendOtpStatus: SignupResendOtpStatus.failure,
          message: friendlyErrorMessage(error),
        ),
      );
    }
  }

  Future<void> verifySignupOtp(String otp) async {
    final trimmedOtp = otp.trim();
    if (state.phase != SignupPhase.awaitingOtp) {
      emit(
        state.copyWith(
          verifyOtpStatus: SignupVerifyOtpStatus.failure,
          otpError: 'Enter the 6-digit verification code.',
          message: 'Request a verification code before verifying your email.',
        ),
      );
      return;
    }

    if (trimmedOtp.length != 6) {
      emit(
        state.copyWith(
          verifyOtpStatus: SignupVerifyOtpStatus.failure,
          otpError: 'Enter the 6-digit verification code.',
          clearMessage: true,
        ),
      );
      return;
    }

    if (state.isBusy) return;

    emit(
      state.copyWith(
        verifyOtpStatus: SignupVerifyOtpStatus.inProgress,
        otpError: null,
        clearMessage: true,
      ),
    );

    try {
      String? message;
      try {
        if (state.isGoogleFlow) {
          final signupToken = state.data.googleSignupToken;
          if (signupToken == null || signupToken.isEmpty) {
            emit(
              state.copyWith(
                phase: SignupPhase.awaitingOtp,
                verifyOtpStatus: SignupVerifyOtpStatus.failure,
                otpError: null,
                message:
                    'Google sign-up is missing the signup token. Start Google sign-in again.',
              ),
            );
            return;
          }
          final authResult = await ApiService.verifyGoogleSignupOtp(
            signupToken: signupToken,
            otp: trimmedOtp,
          );
          ApiService.setAuthSession(
            accessToken: authResult.accessToken,
            refreshToken: authResult.refreshToken,
          );
          message =
              'Your email has been verified and you have been signed in successfully.';
        } else {
          message = await ApiService.verifySignupOtp(
            email: state.data.email,
            otp: trimmedOtp,
          );
          await ApiService.login(
            email: state.data.email,
            password: state.data.password,
          );
        }

        final profile = await ApiService.fetchUserProfile();
        if (profile != null) {
          AiPersonalizationService.hydrateFromSignup(profile);
        } else {
          AiPersonalizationService.hydrateFromSignup(state.data);
        }
      } on ApiException catch (_) {
        emit(
          state.copyWith(
            phase: SignupPhase.awaitingOtp,
            verifyOtpStatus: SignupVerifyOtpStatus.failure,
            otpError: null,
            message:
                'Your email was verified, but automatic sign-in failed. Please sign in manually.',
          ),
        );
        return;
      } catch (_) {
        emit(
          state.copyWith(
            phase: SignupPhase.awaitingOtp,
            verifyOtpStatus: SignupVerifyOtpStatus.failure,
            otpError: null,
            message:
                'Your email was verified, but automatic sign-in failed. Please sign in manually.',
          ),
        );
        return;
      }

      await AppIntroService.markPendingAfterSignup();

      emit(
        state.copyWith(
          phase: SignupPhase.completed,
          verifyOtpStatus: SignupVerifyOtpStatus.success,
          message:
              message ??
              'Your email has been verified and you have been signed in successfully.',
        ),
      );
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          phase: SignupPhase.awaitingOtp,
          verifyOtpStatus: SignupVerifyOtpStatus.failure,
          otpError: _maybeOtpError(error),
          message: _otpMessage(error) ?? friendlyErrorMessage(error),
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          phase: SignupPhase.awaitingOtp,
          verifyOtpStatus: SignupVerifyOtpStatus.failure,
          message: friendlyErrorMessage(error),
        ),
      );
    }
  }

  Future<void> completeGoogleSignup() async {
    if (!state.isGoogleFlow) return;
    if (state.isBusy) return;

    final signupToken = state.data.googleSignupToken;
    if (signupToken == null || signupToken.isEmpty) {
      emit(
        state.copyWith(
          googleSignupStatus: SignupGoogleStatus.failure,
          message:
              'Google sign-up is missing the signup token. Start Google sign-in again.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        googleSignupStatus: SignupGoogleStatus.inProgress,
        clearMessage: true,
      ),
    );

    try {
      final authResult = await ApiService.completeGoogleSignup(state.data);
      ApiService.setAuthSession(
        accessToken: authResult.accessToken,
        refreshToken: authResult.refreshToken,
      );
      final profile = await ApiService.fetchUserProfile();
      if (profile != null) {
        AiPersonalizationService.hydrateFromSignup(profile);
      } else {
        AiPersonalizationService.hydrateFromSignup(state.data);
      }
      await AppIntroService.markPendingAfterSignup();
      emit(
        state.copyWith(
          phase: SignupPhase.completed,
          googleSignupStatus: SignupGoogleStatus.success,
          message: 'Signed in with Google successfully.',
        ),
      );
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          googleSignupStatus: SignupGoogleStatus.failure,
          message: friendlyErrorMessage(error),
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          googleSignupStatus: SignupGoogleStatus.failure,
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

  SignupState _withEditedSignupData(
    SignupData data, {
    Object? firstNameError = _unset,
    Object? lastNameError = _unset,
    Object? emailError = _unset,
    Object? passwordError = _unset,
    Object? confirmError = _unset,
    Object? otpError = _unset,
    Object? genderError = _unset,
    Object? birthdayError = _unset,
    Object? weightError = _unset,
    Object? heightError = _unset,
    Object? goalError = _unset,
    PasswordCriteria? passwordCriteria,
  }) {
    return state.copyWith(
      data: data,
      phase: SignupPhase.collectingDetails,
      requestOtpStatus: SignupRequestOtpStatus.initial,
      verifyOtpStatus: SignupVerifyOtpStatus.initial,
      resendOtpStatus: SignupResendOtpStatus.initial,
      emailCheckStatus: SignupEmailCheckStatus.initial,
      googleSignupStatus: SignupGoogleStatus.initial,
      firstNameError: firstNameError,
      lastNameError: lastNameError,
      emailError: emailError,
      passwordError: passwordError,
      confirmError: confirmError,
      otpError: otpError,
      genderError: genderError,
      birthdayError: birthdayError,
      weightError: weightError,
      heightError: heightError,
      goalError: goalError,
      passwordCriteria: passwordCriteria,
      clearMessage: true,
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
    if (error.errorCode == 'SIGNUP_EMAIL_ALREADY_REGISTERED' ||
        error.statusCode == 409) {
      return 'This email is already registered.';
    }
    return null;
  }

  String? _maybeOtpError(ApiException error) {
    if (error.errorCode == 'OTP_EXPIRED') {
      return 'Verification code has expired.';
    }
    if (error.errorCode == 'OTP_INVALID' || error.statusCode == 401) {
      return 'The verification code is invalid.';
    }
    return null;
  }

  String? _otpMessage(ApiException error) {
    if (error.errorCode == 'OTP_EXPIRED') {
      return 'Verification code has expired.';
    }
    if (error.errorCode == 'OTP_INVALID') {
      return 'Verification code is invalid.';
    }
    return null;
  }
}
