import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/supabase_config.dart';
import '../../models/auth_models.dart';
import '../../models/local_account.dart';
import '../../models/registration_data.dart';
import '../account_repository.dart';
import '../auth_service.dart';
import 'supabase_account_repository.dart';
import 'supabase_error_mapper.dart';

abstract class SupabaseAuthPrefs {
  Future<bool> getRememberMe();
  Future<void> setRememberMe(bool value);
  Future<bool> getHasSignedInBefore();
  Future<void> setHasSignedInBefore(bool value);
}

class SharedPreferencesSupabaseAuthPrefs implements SupabaseAuthPrefs {
  static const String _rememberMeKey = 'ridewise_supabase_remember_me_v1';
  static const String _hasSignedInBeforeKey =
      'ridewise_supabase_has_signed_in_before_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<bool> getRememberMe() async {
    final prefs = await _instance;
    return prefs.getBool(_rememberMeKey) ?? true;
  }

  @override
  Future<void> setRememberMe(bool value) async {
    final prefs = await _instance;
    await prefs.setBool(_rememberMeKey, value);
  }

  @override
  Future<bool> getHasSignedInBefore() async {
    final prefs = await _instance;
    return prefs.getBool(_hasSignedInBeforeKey) ?? false;
  }

  @override
  Future<void> setHasSignedInBefore(bool value) async {
    final prefs = await _instance;
    await prefs.setBool(_hasSignedInBeforeKey, value);
  }
}

class SupabaseAuthService implements AuthService {
  static const Duration recoveryCodeTtl = Duration(minutes: 60);
  static const int maxRecoveryAttempts = 5;

  final SupabaseClient client;
  final SupabaseAccountRepository accountRepository;
  final SupabaseAuthPrefs _prefs;

  SupabaseAuthService({
    required this.client,
    SupabaseAccountRepository? accountRepository,
    SupabaseAuthPrefs? prefs,
  })  : accountRepository =
            accountRepository ?? SupabaseAccountRepository(client: client),
        _prefs = prefs ?? SharedPreferencesSupabaseAuthPrefs();

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    final emailError = AuthValidation.validateEmail(email);
    if (emailError != null) {
      return AuthResult.failure(emailError);
    }
    if (password.isEmpty) {
      return AuthResult.failure('Password is required');
    }

    final trimmedEmail = email.trim();
    try {
      final response = await client.auth.signInWithPassword(
        email: trimmedEmail,
        password: password,
      );

      final user = response.user;
      final session = response.session;
      if (user == null || session == null) {
        return AuthResult.failure(
          'Unable to sign in right now. Please try again.',
        );
      }

      await _prefs.setRememberMe(rememberMe);
      await _prefs.setHasSignedInBefore(true);

      try {
        await client.rpc('increment_login_count');
      } catch (_) {
        // Non-fatal if login count RPC momentarily fails.
      }

      final account = await accountRepository.fetchAccountById(user.id) ??
          fallbackAccountFromUser(user);

      final authSession = _toAuthSession(
        session: session,
        account: account,
        rememberMe: rememberMe,
      );

      return AuthResult.authenticated(
        account: account,
        session: authSession,
      );
    } on AuthException catch (e) {
      if (SupabaseErrorMapper.isEmailNotConfirmed(e)) {
        return AuthResult.emailVerificationRequired(
          email: trimmedEmail,
          errorMessage: SupabaseErrorMapper.mapAuthExceptionMessage(
            e,
            isSignIn: true,
          ),
        );
      }
      return AuthResult.failure(
        SupabaseErrorMapper.mapAuthExceptionMessage(e, isSignIn: true),
      );
    } on SocketException {
      return AuthResult.failure(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      return AuthResult.failure(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await client.auth.signOut();
    } catch (_) {
      // Ensure local flags still clear even if offline.
    }
    await _prefs.setRememberMe(false);
  }

  @override
  Future<AuthSession?> getActiveSession() async {
    final session = client.auth.currentSession;
    final user = client.auth.currentUser;
    if (session == null || user == null) return null;

    final rememberMe = await _prefs.getRememberMe();
    return AuthSession(
      sessionId: session.accessToken,
      accountId: user.id,
      roles: _rolesFromUserMetadata(user),
      tokenVersion: 1,
      rememberMe: rememberMe,
      createdAt: DateTime.now(),
      expiresAt: session.expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(session.expiresAt! * 1000)
          : DateTime.now().add(const Duration(days: 7)),
    );
  }

  @override
  Future<LocalAccount?> restoreAuthenticatedAccount() async {
    final session = client.auth.currentSession;
    final user = client.auth.currentUser;
    if (session == null || user == null) return null;

    final rememberMe = await _prefs.getRememberMe();
    if (!rememberMe) {
      try {
        await client.auth.signOut();
      } catch (_) {}
      return null;
    }

    try {
      final account = await accountRepository.fetchAccountById(user.id);
      if (account != null) {
        await _prefs.setHasSignedInBefore(true);
      }
      return account;
    } catch (_) {
      return fallbackAccountFromUser(user);
    }
  }

  @override
  Future<bool> hasRegisteredAccounts() async {
    return _prefs.getHasSignedInBefore();
  }

  @override
  Future<PasswordRecoveryChallengeResult> startLocalPasswordRecovery({
    required String email,
  }) async {
    final emailError = AuthValidation.validateEmail(email);
    if (emailError != null) {
      return PasswordRecoveryChallengeResult.failure(emailError);
    }

    final trimmedEmail = email.trim();
    try {
      await client.auth.resetPasswordForEmail(
        trimmedEmail,
        redirectTo: SupabaseConfig.redirectUrl,
      );
      return PasswordRecoveryChallengeResult.issued(
        normalizedEmail: trimmedEmail.toLowerCase(),
        developmentRecoveryCode: null,
        expiresAt: DateTime.now().add(recoveryCodeTtl),
        maxAttempts: maxRecoveryAttempts,
      );
    } on AuthException catch (e) {
      return PasswordRecoveryChallengeResult.failure(
        SupabaseErrorMapper.mapAuthExceptionMessage(e),
      );
    } on SocketException {
      return PasswordRecoveryChallengeResult.failure(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      return PasswordRecoveryChallengeResult.failure(
        SupabaseErrorMapper.mapGenericError(e),
      );
    }
  }

  @override
  Stream<bool> get onPasswordRecoveryReady =>
      client.auth.onAuthStateChange.map((state) {
        return state.event == AuthChangeEvent.passwordRecovery ||
            (state.event == AuthChangeEvent.signedIn && state.session != null);
      });

  @override
  Future<bool> hasActivePasswordRecoverySession() async =>
      client.auth.currentSession != null;

  @override
  Future<RecoveryVerificationResult> verifyRecoveryCode({
    required String email,
    required String code,
  }) async {
    final trimmedCode = code.trim();
    if (trimmedCode.isEmpty) {
      return RecoveryVerificationResult.failure('Recovery code is required');
    }

    try {
      await client.auth.verifyOTP(
        email: email.trim(),
        token: trimmedCode,
        type: OtpType.recovery,
      );
      return RecoveryVerificationResult.verified();
    } on AuthException catch (e) {
      return RecoveryVerificationResult.failure(
        SupabaseErrorMapper.mapAuthExceptionMessage(
          e,
          isOtpVerification: true,
        ),
        isExpired: SupabaseErrorMapper.isOtpExpired(e),
      );
    } on SocketException {
      return RecoveryVerificationResult.failure(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      return RecoveryVerificationResult.failure(
        SupabaseErrorMapper.mapGenericError(e),
      );
    }
  }

  @override
  Future<PasswordResetResult> resetPassword({
    required String email,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final passwordError = AuthValidation.validateNewPassword(newPassword);
    if (passwordError != null) {
      return PasswordResetResult.failure(passwordError);
    }

    final confirmError = AuthValidation.validateConfirmPassword(
      newPassword,
      confirmPassword,
    );
    if (confirmError != null) {
      return PasswordResetResult.failure(confirmError);
    }

    try {
      await client.auth.updateUser(UserAttributes(password: newPassword));
      await client.auth.signOut();
      await _prefs.setRememberMe(false);
      return PasswordResetResult.succeeded();
    } on AuthException catch (e) {
      return PasswordResetResult.failure(
        SupabaseErrorMapper.mapAuthExceptionMessage(e),
      );
    } on SocketException {
      return PasswordResetResult.failure(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      return PasswordResetResult.failure(
        SupabaseErrorMapper.mapGenericError(e),
      );
    }
  }

  @override
  Stream<LocalAccount> watchEmailConfirmation({required String email}) async* {
    final target = email.trim().toLowerCase();
    final existingSession = client.auth.currentSession;
    final existingUser = existingSession?.user ?? client.auth.currentUser;
    if (existingSession != null &&
        existingUser != null &&
        (existingUser.email ?? '').trim().toLowerCase() == target) {
      await _prefs.setHasSignedInBefore(true);
      await _prefs.setRememberMe(true);
      final hydrated = await accountRepository.fetchAccountById(existingUser.id) ??
          fallbackAccountFromUser(existingUser);
      yield hydrated;
      return;
    }

    try {
      await for (final authState in client.auth.onAuthStateChange) {
        final session = authState.session;
        final user = session?.user;
        if (session == null || user == null) continue;
        if ((user.email ?? '').trim().toLowerCase() != target) continue;

        await _prefs.setHasSignedInBefore(true);
        await _prefs.setRememberMe(true);
        final hydrated = await accountRepository.fetchAccountById(user.id) ??
            fallbackAccountFromUser(user);
        yield hydrated;
      }
    } on AuthException catch (e) {
      throw AccountRepositoryException(
        SupabaseErrorMapper.mapAuthExceptionMessage(
          e,
          isOtpVerification: true,
        ),
      );
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    }
  }

  @override
  Future<AuthResult> completeEmailConfirmation({
    required String email,
    String? password,
    bool rememberMe = true,
  }) async {
    final trimmedEmail = email.trim();
    try {
      var session = client.auth.currentSession;
      var user = client.auth.currentUser;

      if (session == null && password != null && password.isNotEmpty) {
        final response = await client.auth.signInWithPassword(
          email: trimmedEmail,
          password: password,
        );
        session = response.session;
        user = response.user;
      }

      if (session == null || user == null) {
        return AuthResult.failure(
          'Your email is not confirmed yet. Open your inbox, tap the confirmation link, and try again.',
        );
      }

      await _prefs.setRememberMe(rememberMe);
      await _prefs.setHasSignedInBefore(true);

      final account = await accountRepository.fetchAccountById(user.id) ??
          fallbackAccountFromUser(user);

      return AuthResult.authenticated(
        account: account,
        session: _toAuthSession(
          session: session,
          account: account,
          rememberMe: rememberMe,
        ),
      );
    } on AuthException catch (e) {
      if (SupabaseErrorMapper.isEmailNotConfirmed(e)) {
        return AuthResult.failure(
          'Your email is not confirmed yet. Please tap the confirmation link in your inbox first.',
        );
      }
      return AuthResult.failure(
        SupabaseErrorMapper.mapAuthExceptionMessage(e, isSignIn: true),
      );
    } on SocketException {
      return AuthResult.failure(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      return AuthResult.failure(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> resendEmailConfirmation({required String email}) async {
    try {
      await client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
        emailRedirectTo: SupabaseConfig.redirectUrl,
      );
    } on AuthException catch (e) {
      throw AccountRepositoryException(
        SupabaseErrorMapper.mapAuthExceptionMessage(e),
      );
    } on SocketException {
      throw const AccountRepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> dispose() async {}

  AuthSession _toAuthSession({
    required Session session,
    required LocalAccount account,
    required bool rememberMe,
  }) {
    return AuthSession(
      sessionId: session.accessToken,
      accountId: account.id,
      roles: account.roles,
      tokenVersion: 1,
      rememberMe: rememberMe,
      createdAt: DateTime.now(),
      expiresAt: session.expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(session.expiresAt! * 1000)
          : DateTime.now().add(const Duration(days: 7)),
    );
  }

  static List<AccountRole> _rolesFromUserMetadata(User user) {
    final raw = user.userMetadata?['roles'];
    final parsed = <AccountRole>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is String) {
          for (final role in AccountRole.values) {
            if (role.apiValue == item && !parsed.contains(role)) {
              parsed.add(role);
            }
          }
        }
      }
    }
    return parsed.isEmpty ? [AccountRole.cyclist] : parsed;
  }

  static LocalAccount fallbackAccountFromUser(User user) {
    final meta = user.userMetadata ?? const <String, dynamic>{};
    final roles = _rolesFromUserMetadata(user);
    final createdAt =
        DateTime.tryParse(user.createdAt) ?? DateTime.now();

    return LocalAccount(
      id: user.id,
      roles: roles,
      firstName: meta['first_name'] as String? ?? '',
      lastName: meta['last_name'] as String? ?? '',
      username: meta['username'] as String? ??
          (user.email?.split('@').first ?? 'rider'),
      email: user.email ?? '',
      mobileNumber: meta['mobile_number'] as String? ?? '',
      dateOfBirth: DateTime.tryParse(meta['date_of_birth'] as String? ?? '') ??
          DateTime(2000, 1, 1),
      gender: meta['gender'] as String? ?? 'Prefer not to say',
      createdAt: createdAt,
      aspirantProfile: roles.contains(AccountRole.aspirant)
          ? AspirantProfile(createdAt: createdAt)
          : null,
      cyclistProfile: roles.contains(AccountRole.cyclist)
          ? CyclistProfile(createdAt: createdAt)
          : null,
      bicycleFitterProfile: roles.contains(AccountRole.fitter)
          ? const BicycleFitterProfile()
          : null,
    );
  }
}
