import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/cliks_auth_service.dart';
import '../../../core/network/token_service.dart';
import '../../../data/repositories/auth_repository.dart';

class AuthState {
  final bool isLoggedIn;
  final bool isCliksAuthenticated;
  final bool isRestoringSession;
  final CliksUser? cliksUser;
  final String? sessionExpiredMessage;

  const AuthState({
    this.isLoggedIn = false,
    this.isCliksAuthenticated = false,
    this.isRestoringSession = false,
    this.cliksUser,
    this.sessionExpiredMessage,
  });

  AuthState copyWith({
    bool? isLoggedIn,
    bool? isCliksAuthenticated,
    bool? isRestoringSession,
    CliksUser? cliksUser,
    bool clearCliksUser = false,
    String? sessionExpiredMessage,
    bool clearSessionExpiredMessage = false,
  }) {
    return AuthState(
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isCliksAuthenticated: isCliksAuthenticated ?? this.isCliksAuthenticated,
      isRestoringSession: isRestoringSession ?? this.isRestoringSession,
      cliksUser: clearCliksUser ? null : (cliksUser ?? this.cliksUser),
      sessionExpiredMessage: clearSessionExpiredMessage
          ? null
          : (sessionExpiredMessage ?? this.sessionExpiredMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final CliksAuthService _cliksAuth;

  AuthNotifier({
    CliksAuthService? cliksAuth,
    bool checkInitialOnCreate = true,
  })  : _cliksAuth = cliksAuth ?? CliksAuthService.instance,
        super(
          AuthState(
            isLoggedIn: !checkInitialOnCreate,
            isRestoringSession: checkInitialOnCreate,
          ),
        ) {
    _cliksAuth.onSessionExpired = handleCliksSessionExpired;
    _cliksAuth.onUserUpdated = (user) {
      if (!mounted) return;
      state = state.copyWith(
        isCliksAuthenticated: true,
        cliksUser: user,
      );
    };
    if (checkInitialOnCreate) {
      _checkInitialState();
    }
  }

  bool _isMobilePlatform() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> _checkInitialState() async {
    if (!mounted) return;
    state = state.copyWith(isRestoringSession: true);

    if (_isMobilePlatform()) {
      final explicitlyLoggedOut = await TokenService.isExplicitlyLoggedOut();
      if (explicitlyLoggedOut) {
        if (!mounted) return;
        state = state.copyWith(
          isLoggedIn: false,
          isCliksAuthenticated: false,
          isRestoringSession: false,
          clearCliksUser: true,
        );
        return;
      }

      final hasBnx = await TokenService.isLoggedIn();
      if (!hasBnx) {
        if (!mounted) return;
        state = state.copyWith(
          isLoggedIn: false,
          isCliksAuthenticated: false,
          isRestoringSession: false,
          clearCliksUser: true,
        );
        return;
      }

      final cliksReady = await _cliksAuth.restoreOrEstablishSession();
      if (!mounted) return;
      state = state.copyWith(
        isLoggedIn: cliksReady,
        isCliksAuthenticated: cliksReady,
        isRestoringSession: false,
        sessionExpiredMessage: cliksReady
            ? null
            : 'Your session has expired. Please sign in again.',
      );
      return;
    }

    // Desktop / Web session restore:
    // Verify BNX token and restore or refresh Cliks Business session before allowing dashboard.
    final bnxLoggedIn = await TokenService.isLoggedIn();
    if (!bnxLoggedIn) {
      if (!mounted) return;
      state = state.copyWith(
        isLoggedIn: false,
        isCliksAuthenticated: false,
        isRestoringSession: false,
        clearCliksUser: true,
      );
      return;
    }

    final cliksReady = await _cliksAuth.restoreOrEstablishSession();
    if (!mounted) return;
    if (cliksReady) {
      final activeEmail = await TokenService.getUserEmail();
      final userMap = await TokenService.getCliksUser(activeEmail);
      final user = userMap != null ? CliksUser.fromJson(userMap) : null;
      state = state.copyWith(
        isLoggedIn: true,
        isCliksAuthenticated: true,
        isRestoringSession: false,
        cliksUser: user,
        clearSessionExpiredMessage: true,
      );
    } else {
      await _cliksAuth.clearCliksSession();
      if (!mounted) return;
      state = state.copyWith(
        isLoggedIn: false,
        isCliksAuthenticated: false,
        isRestoringSession: false,
        clearCliksUser: true,
        sessionExpiredMessage:
            'Your session has expired. Please sign in again.',
      );
    }
  }

  void login({CliksUser? cliksUser}) {
    if (_isMobilePlatform()) {
      TokenService.setExplicitlyLoggedOut(false);
    }
    state = state.copyWith(
      isLoggedIn: true,
      isCliksAuthenticated: true,
      isRestoringSession: false,
      cliksUser: cliksUser ?? state.cliksUser,
      clearSessionExpiredMessage: true,
    );
  }

  void handleCliksSessionExpired(String message) {
    if (!mounted) return;
    state = state.copyWith(
      isLoggedIn: false,
      isCliksAuthenticated: false,
      isRestoringSession: false,
      clearCliksUser: true,
      sessionExpiredMessage: message.trim().isNotEmpty
          ? message.trim()
          : 'Your session has expired. Please sign in again.',
    );
  }

  void clearSessionExpiredMessage() {
    if (!mounted) return;
    state = state.copyWith(clearSessionExpiredMessage: true);
  }

  /// Signs out of Cliks Business (POST /auth/logout) and BNX Mail cleanly.
  Future<void> logout() async {
    if (_isMobilePlatform()) {
      await TokenService.setExplicitlyLoggedOut(true);
    }
    try {
      await _cliksAuth.logout();
    } catch (_) {}
    try {
      await AuthRepository.logout();
    } catch (_) {}
    await TokenService.clearTokens();
    if (!mounted) return;
    state = const AuthState(
      isLoggedIn: false,
      isCliksAuthenticated: false,
      isRestoringSession: false,
    );
  }

  /// Signs out ONLY of the Cliks Business session while preserving the
  /// independent BNX Mail session tokens.
  Future<void> logoutCliksOnly({String? message}) async {
    try {
      await _cliksAuth.logout();
    } catch (_) {}
    if (!mounted) return;
    state = state.copyWith(
      isLoggedIn: false,
      isCliksAuthenticated: false,
      isRestoringSession: false,
      clearCliksUser: true,
      sessionExpiredMessage: message,
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
