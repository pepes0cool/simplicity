import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/utils/error_popup.dart';

enum SigninStatus { initial, loading, success, failure }

class SigninState {
  final SigninStatus status;
  final String? emailError;
  final String? passwordError;
  final String? message;

  const SigninState({
    this.status = SigninStatus.initial,
    this.emailError,
    this.passwordError,
    this.message,
  });

  SigninState copyWith({
    SigninStatus? status,
    String? emailError,
    String? passwordError,
    String? message,
    bool clearEmailError = false,
    bool clearPasswordError = false,
    bool clearMessage = false,
  }) {
    return SigninState(
      status: status ?? this.status,
      emailError: clearEmailError ? null : (emailError ?? this.emailError),
      passwordError: clearPasswordError
          ? null
          : (passwordError ?? this.passwordError),
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

class SigninCubit extends Cubit<SigninState> {
  SigninCubit() : super(const SigninState());

  final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  void clearEmailError() {
    emit(state.copyWith(clearEmailError: true));
  }

  void clearPasswordError() {
    emit(state.copyWith(clearPasswordError: true));
  }

  Future<void> signIn(
    String email,
    String password, {
    bool rememberSession = true,
  }) async {
    if (state.status == SigninStatus.loading) return;

    // Basic validation
    final emailError = email.contains(' ')
        ? 'Email cannot contain spaces.'
        : (_emailRegex.hasMatch(email) ? null : 'Enter a valid email address.');
    final passwordError = password.isEmpty
        ? 'Password is required.'
        : (password.contains(' ') ? 'Password cannot contain spaces.' : null);

    if (emailError != null || passwordError != null) {
      emit(
        state.copyWith(
          status: SigninStatus.initial,
          emailError: emailError,
          passwordError: passwordError,
          message: null,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: SigninStatus.loading,
        clearEmailError: true,
        clearPasswordError: true,
        clearMessage: true,
      ),
    );

    try {
      await ApiService.login(
        email: email,
        password: password,
        rememberSession: rememberSession,
      );
      final profile = await ApiService.fetchUserProfile();
      if (profile != null) {
        AiPersonalizationService.hydrateFromSignup(profile);
      }
      emit(state.copyWith(status: SigninStatus.success));
    } on ApiException catch (error) {
      emit(
        state.copyWith(
          status: SigninStatus.failure,
          emailError: error.field == 'email' ? error.message : null,
          passwordError: error.field == 'password' ? error.message : null,
          message: friendlyErrorMessage(error),
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: SigninStatus.failure,
          message: friendlyErrorMessage(error),
          clearEmailError: true,
          clearPasswordError: true,
        ),
      );
    }
  }
}
