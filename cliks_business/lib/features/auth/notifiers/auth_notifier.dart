import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/account_vault.dart';
import '../../../core/network/cliks_auth_service.dart';
import '../../../core/network/token_service.dart';
import '../../../data/repositories/auth_repository.dart';

/// Top-level authentication state machine phases.
enum AuthPhase {
  bootstrapping,
  authenticated,
  degradedOffline,
  reauthRequired,
  unauthenticated,
}

class AuthState {
  final AuthPhase phase;
  final VaultAccountRecord? activeAccount;
  final List<VaultAccountRecord> savedAccounts;
  final AccountKey? reauthAccountKey;
  final String? reauthReason;

  const AuthState({
    this.phase = AuthPhase.unauthenticated,
    this.activeAccount,
    this.savedAccounts = const [],
    this.reauthAccountKey,
    this.reauthReason,
  });

  /// Backward-compatible getter: user stays inside the app in both
  /// `authenticated` and `degradedOffline` states.
  bool get isLoggedIn =>
      phase == AuthPhase.authenticated || phase == AuthPhase.degradedOffline;

  bool get isCliksAuthenticated => phase == AuthPhase.authenticated;

  bool get isRestoringSession => phase == AuthPhase.bootstrapping;

  bool get isDegradedOffline => phase == AuthPhase.degradedOffline;

  CliksUser? get cliksUser => activeAccount?.cliksUser;

  String? get sessionExpiredMessage =>
      phase == AuthPhase.reauthRequired ? reauthReason : null;

  AuthState copyWith({
    AuthPhase? phase,
    VaultAccountRecord? activeAccount,
    bool clearActiveAccount = false,
    List<VaultAccountRecord>? savedAccounts,
    AccountKey? reauthAccountKey,
    bool clearReauth = false,
    String? reauthReason,
  }) {
    return AuthState(
      phase: phase ?? this.phase,
      activeAccount:
          clearActiveAccount ? null : (activeAccount ?? this.activeAccount),
      savedAccounts: savedAccounts ?? this.savedAccounts,
      reauthAccountKey:
          clearReauth ? null : (reauthAccountKey ?? this.reauthAccountKey),
      reauthReason: clearReauth ? null : (reauthReason ?? this.reauthReason),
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
            phase: checkInitialOnCreate
                ? AuthPhase.bootstrapping
                : AuthPhase.authenticated,
          ),
        ) {
    _cliksAuth.onSessionExpired = handleCliksSessionExpired;
    _cliksAuth.onAccountReauthRequired = _handleAccountReauthRequired;
    _cliksAuth.onAccountDegradedOffline = _handleAccountDegradedOffline;
    _cliksAuth.onUserUpdated = (user) {
      if (!mounted) return;
      final currentActive = state.activeAccount;
      final updatedActive = currentActive?.copyWith(
        cliksUser: user,
        status: AccountSessionStatus.authenticated,
        clearReauthReason: true,
      );
      state = state.copyWith(
        phase: AuthPhase.authenticated,
        activeAccount: updatedActive,
        clearReauth: true,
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

  Future<void> _migrateLegacySessionToVaultIfNeeded() async {
    final existing = await MultiAccountVault.getSavedAccountKeys();
    if (existing.isNotEmpty) return;

    final activeEmail = (await TokenService.getUserEmail() ?? '').trim().toLowerCase();
    if (activeEmail.isEmpty) return;

    final bnxAccess = await TokenService.getBnxToken(activeEmail);
    final bnxRefresh = await TokenService.getBnxRefreshToken(activeEmail);
    final cliksAccess = await TokenService.getCliksAccessToken(activeEmail);
    final cliksRefresh = await TokenService.getCliksRefreshToken(activeEmail);

    final hasAnyToken = (bnxAccess != null && bnxAccess.isNotEmpty) ||
        (bnxRefresh != null && bnxRefresh.isNotEmpty) ||
        (cliksAccess != null && cliksAccess.isNotEmpty) ||
        (cliksRefresh != null && cliksRefresh.isNotEmpty);
    if (!hasAnyToken) return;

    final deviceId = await MultiAccountVault.getOrCreateDeviceId();
    final userMap = await TokenService.getCliksUser(activeEmail);
    final cliksUser = userMap != null ? CliksUser.fromJson(userMap) : null;
    final name = await TokenService.getUserName() ??
        cliksUser?.name ??
        activeEmail.split('@').first;

    await MultiAccountVault.saveAccount(
      VaultAccountRecord(
        key: AccountKey.fromEmail(activeEmail),
        accessToken: cliksAccess,
        accessExpiresAt: MultiAccountVault.computeAccessExpiry(jwt: cliksAccess),
        refreshToken: cliksRefresh,
        bnxAccessToken: bnxAccess,
        bnxRefreshToken: bnxRefresh,
        deviceId: deviceId,
        summary: AccountSummary(
          userId: cliksUser?.id.toString() ?? '',
          email: activeEmail,
          name: name,
          role: cliksUser?.role ?? 'USER',
        ),
        status: AccountSessionStatus.authenticated,
        cliksUser: cliksUser,
      ),
      setAsActive: true,
    );
  }

  Future<void> _checkInitialState() async {
    if (!mounted) return;
    state = state.copyWith(phase: AuthPhase.bootstrapping);

    if (_isMobilePlatform()) {
      final explicitlyLoggedOut = await TokenService.isExplicitlyLoggedOut();
      if (explicitlyLoggedOut) {
        final saved = await MultiAccountVault.getAllAccounts();
        if (!mounted) return;
        state = AuthState(
          phase: AuthPhase.unauthenticated,
          savedAccounts: saved,
        );
        return;
      }
    }

    await _migrateLegacySessionToVaultIfNeeded();
    final saved = await MultiAccountVault.getAllAccounts();
    final activeKey = await MultiAccountVault.getActiveAccountKey() ??
        (saved.isNotEmpty ? saved.first.key : null);

    if (activeKey == null) {
      final bnxLoggedIn = await TokenService.isLoggedIn();
      if (!bnxLoggedIn) {
        if (!mounted) return;
        state = AuthState(
          phase: AuthPhase.unauthenticated,
          savedAccounts: saved,
        );
        return;
      }
    }

    final targetEmail = activeKey?.email;
    final outcome = await _cliksAuth.restoreOrEstablishSessionDetailed(
      accountEmail: targetEmail,
    );
    if (!mounted) return;

    final refreshedSaved = await MultiAccountVault.getAllAccounts();
    final activeRecord = activeKey != null
        ? await MultiAccountVault.getAccount(activeKey)
        : (refreshedSaved.isNotEmpty ? refreshedSaved.first : null);

    switch (outcome.status) {
      case SessionRestoreStatus.authenticated:
        state = AuthState(
          phase: AuthPhase.authenticated,
          activeAccount: activeRecord?.copyWith(
            cliksUser: outcome.user ?? activeRecord.cliksUser,
            status: AccountSessionStatus.authenticated,
            clearReauthReason: true,
          ),
          savedAccounts: refreshedSaved,
        );
        break;
      case SessionRestoreStatus.degradedOffline:
        // Stay signed in when offline / 5xx; never kick to login.
        state = AuthState(
          phase: AuthPhase.degradedOffline,
          activeAccount: activeRecord?.copyWith(
            cliksUser: outcome.user ?? activeRecord.cliksUser,
            status: AccountSessionStatus.degradedOffline,
          ),
          savedAccounts: refreshedSaved,
        );
        break;
      case SessionRestoreStatus.reauthRequired:
        state = AuthState(
          phase: AuthPhase.reauthRequired,
          activeAccount: activeRecord,
          savedAccounts: refreshedSaved,
          reauthAccountKey: outcome.accountKey ?? activeKey,
          reauthReason: outcome.reason ??
              'Your session has expired. Please sign in again.',
        );
        break;
      case SessionRestoreStatus.noSession:
        state = AuthState(
          phase: AuthPhase.unauthenticated,
          savedAccounts: refreshedSaved,
        );
        break;
    }
  }

  Future<void> syncFromVault() async {
    final saved = await MultiAccountVault.getAllAccounts();
    final activeKey = await MultiAccountVault.getActiveAccountKey();
    final activeRecord = activeKey != null
        ? await MultiAccountVault.getAccount(activeKey)
        : (saved.isNotEmpty ? saved.first : null);
    if (!mounted) return;

    if (activeRecord == null) {
      state = AuthState(
        phase: AuthPhase.unauthenticated,
        savedAccounts: saved,
      );
      return;
    }

    final phase = switch (activeRecord.status) {
      AccountSessionStatus.authenticated => AuthPhase.authenticated,
      AccountSessionStatus.degradedOffline => AuthPhase.degradedOffline,
      AccountSessionStatus.reauthRequired => AuthPhase.reauthRequired,
    };

    state = AuthState(
      phase: phase,
      activeAccount: activeRecord,
      savedAccounts: saved,
      reauthAccountKey: phase == AuthPhase.reauthRequired
          ? activeRecord.key
          : null,
      reauthReason: phase == AuthPhase.reauthRequired
          ? activeRecord.reauthReason
          : null,
    );
  }

  void login({CliksUser? cliksUser}) {
    if (_isMobilePlatform()) {
      TokenService.setExplicitlyLoggedOut(false);
    }
    final existing = state.activeAccount;
    final updatedActive = existing?.copyWith(
      cliksUser: cliksUser ?? existing.cliksUser,
      status: AccountSessionStatus.authenticated,
      clearReauthReason: true,
    );
    state = state.copyWith(
      phase: AuthPhase.authenticated,
      activeAccount: updatedActive ??
          (cliksUser != null
              ? VaultAccountRecord(
                  key: AccountKey.fromEmail(cliksUser.email),
                  deviceId: '',
                  summary: AccountSummary(
                    userId: cliksUser.id.toString(),
                    email: cliksUser.email,
                    name: cliksUser.name,
                    role: cliksUser.role,
                  ),
                  cliksUser: cliksUser,
                )
              : null),
      clearReauth: true,
    );
    // Refresh full vault list asynchronously
    syncFromVault();
  }

  void _handleAccountDegradedOffline(AccountKey key) {
    if (!mounted) return;
    if (state.activeAccount?.key == key) {
      state = state.copyWith(
        phase: AuthPhase.degradedOffline,
        activeAccount: state.activeAccount?.copyWith(
          status: AccountSessionStatus.degradedOffline,
        ),
      );
    }
  }

  void _handleAccountReauthRequired(AccountKey key, String reason) {
    if (!mounted) return;
    if (state.activeAccount == null || state.activeAccount?.key == key) {
      state = state.copyWith(
        phase: AuthPhase.reauthRequired,
        reauthAccountKey: key,
        reauthReason: reason.trim().isNotEmpty
            ? reason.trim()
            : 'Your session has expired. Please sign in again.',
      );
    } else {
      syncFromVault();
    }
  }

  void handleCliksSessionExpired(String message) {
    if (!mounted) return;
    final activeKey = state.activeAccount?.key;
    state = state.copyWith(
      phase: AuthPhase.reauthRequired,
      reauthAccountKey: activeKey,
      reauthReason: message.trim().isNotEmpty
          ? message.trim()
          : 'Your session has expired. Please sign in again.',
    );
  }

  void clearSessionExpiredMessage() {
    if (!mounted) return;
    state = state.copyWith(clearReauth: true);
  }

  /// Signs out of ALL saved accounts, revokes tokens best-effort, and wipes
  /// the entire multi-account vault.
  Future<void> logout() async {
    if (_isMobilePlatform()) {
      await TokenService.setExplicitlyLoggedOut(true);
    }
    final saved = await MultiAccountVault.getAllAccounts();
    final emails = saved.map((e) => e.key.email).toList();
    if (emails.isEmpty) {
      final activeEmail = await TokenService.getUserEmail();
      if (activeEmail != null && activeEmail.isNotEmpty) {
        emails.add(activeEmail);
      }
    }
    try {
      await _cliksAuth.logoutAll(emails);
    } catch (_) {}
    try {
      await AuthRepository.logout();
    } catch (_) {}
    await TokenService.clearAll();
    if (!mounted) return;
    state = const AuthState(
      phase: AuthPhase.unauthenticated,
      savedAccounts: [],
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
      phase: AuthPhase.reauthRequired,
      clearActiveAccount: true,
      reauthReason: message,
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
