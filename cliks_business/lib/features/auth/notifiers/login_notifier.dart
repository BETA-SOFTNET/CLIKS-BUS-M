import 'package:flutter/material.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/cliks_auth_service.dart';
import '../../../core/network/token_service.dart';
import '../../../data/repositories/auth_repository.dart';

class LoginState {
  final bool isLoading;
  final String? emailError;
  final String? passwordError;
  final String? generalError;
  final bool staySignedIn;
  final CliksUser? cliksUser;

  LoginState({
    this.isLoading = false,
    this.emailError,
    this.passwordError,
    this.generalError,
    this.staySignedIn = true,
    this.cliksUser,
  });

  LoginState copyWith({
    bool? isLoading,
    String? emailError,
    String? passwordError,
    String? generalError,
    bool? staySignedIn,
    CliksUser? cliksUser,
  }) {
    return LoginState(
      isLoading: isLoading ?? this.isLoading,
      emailError: emailError,
      passwordError: passwordError,
      generalError: generalError,
      staySignedIn: staySignedIn ?? this.staySignedIn,
      cliksUser: cliksUser ?? this.cliksUser,
    );
  }
}

typedef BnxLoginHandler = Future<String?> Function(String email, String password);

class LoginNotifier extends ValueNotifier<LoginState> {
  final CliksAuthService _cliksAuth;
  final BnxLoginHandler? _customBnxLoginHandler;

  LoginNotifier({
    CliksAuthService? cliksAuth,
    BnxLoginHandler? bnxLoginHandler,
  })  : _cliksAuth = cliksAuth ?? CliksAuthService.instance,
        _customBnxLoginHandler = bnxLoginHandler,
        super(LoginState());

  void toggleStaySignedIn(bool? value) {
    this.value = this.value.copyWith(staySignedIn: value ?? false);
  }

  Future<bool> signIn(String email, String password) async {
    value = value.copyWith(isLoading: true, generalError: null);

    String? emailErr;
    String? passErr;
    bool hasError = false;

    final cleanInput = email.trim();
    if (cleanInput.isEmpty) {
      emailErr = 'Username or Email is required';
      hasError = true;
    } else if (cleanInput.contains('@') &&
        !RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanInput)) {
      emailErr = 'Please enter a valid email address';
      hasError = true;
    } else if (!cleanInput.contains('@') && cleanInput.length < 3) {
      emailErr = 'Please enter a valid username or email address';
      hasError = true;
    }

    if (password.isEmpty) {
      passErr = 'Password is required';
      hasError = true;
    }

    if (hasError) {
      value = value.copyWith(
        isLoading: false,
        emailError: emailErr,
        passwordError: passErr,
      );
      return false;
    }

    try {
      String? accountEmail;
      String? bnxToken;

      // Step 1: Authenticate with BNX Mail to obtain BNX identity token.
      if (_customBnxLoginHandler != null) {
        bnxToken = await _customBnxLoginHandler(cleanInput, password);
        accountEmail = cleanInput.contains('@')
            ? cleanInput.toLowerCase()
            : '${cleanInput.toLowerCase()}@bnxmail.com';
        if (bnxToken != null && TokenService.isValidJwt(bnxToken)) {
          await TokenService.saveBnxToken(bnxToken, email: accountEmail);
          await TokenService.saveUserInfo(email: accountEmail);
        }
      } else {
        final bnxUser = await AuthRepository.login(cleanInput, password);
        accountEmail = bnxUser.email;
        bnxToken = await TokenService.getBnxToken(accountEmail);
      }

      if (bnxToken == null || !TokenService.isValidJwt(bnxToken)) {
        value = value.copyWith(
          isLoading: false,
          generalError: 'Authentication failed: valid BNX identity token missing.',
        );
        return false;
      }

      // Step 2: Exchange BNX token for Cliks Business session BEFORE loading dashboard.
      final ssoResult = await _cliksAuth.exchangeBnxTokenForSession(
        bnxToken: bnxToken,
        accountEmail: accountEmail,
        force: true,
      );

      value = value.copyWith(
        isLoading: false,
        cliksUser: ssoResult.user,
      );
      return true;
    } on CliksAuthException catch (e) {
      debugPrint('[LOGIN SSO ERROR] Status ${e.statusCode}: ${e.message}');
      value = value.copyWith(
        isLoading: false,
        generalError: e.message,
      );
      return false;
    } on ApiException catch (e) {
      value = value.copyWith(isLoading: false, generalError: e.message);
      return false;
    } catch (e) {
      debugPrint('[LOGIN ERROR] Unexpected error during login: $e');
      value = value.copyWith(
        isLoading: false,
        generalError: 'Failed to sign in. Please try again.',
      );
      return false;
    }
  }
}
