import 'dart:math';

import '../models/auth_models.dart';
import '../models/local_account.dart';
import 'local_account_service.dart';

abstract class AuthService {
  Future<AuthResult> signIn({
    required String email,
    required String password,
    bool rememberMe = false,
  });

  Future<void> signOut();

  Future<AuthSession?> getActiveSession();

  Future<LocalAccount?> restoreAuthenticatedAccount();

  Future<bool> hasRegisteredAccounts();

  Future<PasswordRecoveryChallengeResult> startLocalPasswordRecovery({
    required String email,
  });

  Future<RecoveryVerificationResult> verifyRecoveryCode({
    required String email,
    required String code,
  });

  Future<PasswordResetResult> resetPassword({
    required String email,
    required String newPassword,
    required String confirmPassword,
  });

  Stream<bool> get onPasswordRecoveryReady => const Stream.empty();

  Future<bool> hasActivePasswordRecoverySession() async => false;

  Stream<LocalAccount> watchEmailConfirmation({required String email}) =>
      const Stream.empty();

  Future<AuthResult> completeEmailConfirmation({
    required String email,
    String? password,
    bool rememberMe = true,
  });

  Future<void> resendEmailConfirmation({
    required String email,
  });

  Future<void> dispose();
}

class AuthValidation {
  AuthValidation._();

  static final RegExp emailRegex =
      RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
  static final RegExp upperRegex = RegExp(r'[A-Z]');
  static final RegExp lowerRegex = RegExp(r'[a-z]');
  static final RegExp numberRegex = RegExp(r'[0-9]');
  static final RegExp specialRegex =
      RegExp(r'''[!@#$%^&*(),.?":{}|<>_\-+=/\\[\]~`]''');

  static String? validateEmail(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Email address is required';
    }
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static bool hasMinLength(String password) => password.length >= 12;

  static bool hasUpperAndLower(String password) =>
      upperRegex.hasMatch(password) && lowerRegex.hasMatch(password);

  static bool hasNumberAndSpecial(String password) =>
      numberRegex.hasMatch(password) && specialRegex.hasMatch(password);

  static bool meetsPasswordPolicy(String password) =>
      hasMinLength(password) &&
      hasUpperAndLower(password) &&
      hasNumberAndSpecial(password);

  static String? validateNewPassword(String password) {
    if (password.isEmpty) {
      return 'Password is required';
    }
    if (!meetsPasswordPolicy(password)) {
      return 'Password must meet all requirements below';
    }
    return null;
  }

  static String? validateConfirmPassword(
    String password,
    String confirmPassword,
  ) {
    if (confirmPassword.isEmpty) {
      return 'Please confirm your password';
    }
    if (password != confirmPassword) {
      return 'Passwords do not match';
    }
    return null;
  }
}

/// Offline local authentication service backed by [LocalAccountService].
/// Designed around [AuthService] so Supabase Auth can replace or wrap it later
/// without changing the presentation layer.
class LocalAuthService implements AuthService {
  static const Duration recoveryCodeTtl = Duration(minutes: 5);
  static const int maxRecoveryAttempts = 5;

  final LocalAccountService localAccountService;
  final Random _random;

  LocalAuthService({
    LocalAccountService? localAccountService,
    Random? random,
  })  : localAccountService = localAccountService ?? LocalAccountService(),
        _random = random ?? Random.secure();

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

    try {
      final account = await localAccountService.findAccountByEmail(email);
      if (account == null) {
        return AuthResult.failure(
          'Invalid email or password. Please check your credentials and try again.',
        );
      }

      final credential =
          await localAccountService.getCredentialForAccount(account.id);
      if (credential == null ||
          !localAccountService.passwordHasher.verify(
            password,
            credential.passwordHash,
          )) {
        return AuthResult.failure(
          'Invalid email or password. Please check your credentials and try again.',
        );
      }

      final updatedAccount =
          await localAccountService.incrementLoginCount(account.id);

      final session = await localAccountService.createSessionForAccount(
        account: updatedAccount,
        tokenVersion: credential.tokenVersion,
        rememberMe: rememberMe,
      );

      return AuthResult.authenticated(
        account: updatedAccount,
        session: session,
      );
    } on LocalStorageException catch (e) {
      return AuthResult.failure(e.message);
    } catch (_) {
      return AuthResult.failure(
        'Unable to sign in right now. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    await localAccountService.clearSession();
  }

  @override
  Future<AuthSession?> getActiveSession() async {
    return localAccountService.readActiveSession();
  }

  @override
  Future<LocalAccount?> restoreAuthenticatedAccount() async {
    return localAccountService.getCurrentAccount();
  }

  @override
  Future<bool> hasRegisteredAccounts() async {
    try {
      final accounts = await localAccountService.getRegisteredAccounts();
      return accounts.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<PasswordRecoveryChallengeResult> startLocalPasswordRecovery({
    required String email,
  }) async {
    final emailError = AuthValidation.validateEmail(email);
    if (emailError != null) {
      return PasswordRecoveryChallengeResult.failure(emailError);
    }

    try {
      final account = await localAccountService.findAccountByEmail(email);
      if (account == null) {
        return PasswordRecoveryChallengeResult.failure(
          'No RideWise account is registered on this device with that email address.',
        );
      }

      final credential =
          await localAccountService.getCredentialForAccount(account.id);
      if (credential == null) {
        return PasswordRecoveryChallengeResult.failure(
          'This local account does not have recoverable credentials.',
        );
      }

      final code = _generateRecoveryCode();
      final now = localAccountService.now();
      final expiresAt = now.add(recoveryCodeTtl);
      final codeHash = localAccountService.passwordHasher.hash(code);

      final challenge = LocalRecoveryChallenge(
        accountId: account.id,
        normalizedEmail: LocalAccountService.normalizeEmail(account.email),
        codeHash: codeHash,
        createdAt: now,
        expiresAt: expiresAt,
        failedAttempts: 0,
        maxAttempts: maxRecoveryAttempts,
        verified: false,
      );

      await localAccountService.saveRecoveryChallenge(challenge);

      return PasswordRecoveryChallengeResult.issued(
        normalizedEmail: challenge.normalizedEmail,
        developmentRecoveryCode: code,
        expiresAt: expiresAt,
        maxAttempts: maxRecoveryAttempts,
      );
    } on LocalStorageException catch (e) {
      return PasswordRecoveryChallengeResult.failure(e.message);
    } catch (_) {
      return PasswordRecoveryChallengeResult.failure(
        'Could not start local password recovery. Please try again.',
      );
    }
  }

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
      final challenge =
          await localAccountService.getRecoveryChallengeForEmail(email);
      if (challenge == null) {
        return RecoveryVerificationResult.failure(
          'No active local recovery challenge was found. Please request a new code.',
        );
      }

      final now = localAccountService.now();
      if (challenge.isExpiredAt(now)) {
        await localAccountService.clearRecoveryChallenge(challenge.accountId);
        return RecoveryVerificationResult.failure(
          'This recovery code has expired. Please request a new code.',
          isExpired: true,
        );
      }

      if (challenge.isLockedOut) {
        return RecoveryVerificationResult.failure(
          'Maximum recovery attempts exceeded. Please request a new recovery code.',
          remainingAttempts: 0,
          isLockedOut: true,
        );
      }

      final matches = localAccountService.passwordHasher.verify(
        trimmedCode,
        challenge.codeHash,
      );

      if (!matches) {
        final updated = challenge.copyWith(
          failedAttempts: challenge.failedAttempts + 1,
          verified: false,
        );
        await localAccountService.saveRecoveryChallenge(updated);

        if (updated.isLockedOut) {
          return RecoveryVerificationResult.failure(
            'Maximum recovery attempts exceeded. Please request a new recovery code.',
            remainingAttempts: 0,
            isLockedOut: true,
          );
        }

        final remaining = updated.remainingAttempts;
        return RecoveryVerificationResult.failure(
          'Incorrect recovery code. $remaining ${remaining == 1 ? 'attempt' : 'attempts'} remaining.',
          remainingAttempts: remaining,
        );
      }

      await localAccountService.saveRecoveryChallenge(
        challenge.copyWith(verified: true),
      );
      return RecoveryVerificationResult.verified();
    } on LocalStorageException catch (e) {
      return RecoveryVerificationResult.failure(e.message);
    } catch (_) {
      return RecoveryVerificationResult.failure(
        'Could not verify the recovery code. Please try again.',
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
      final account = await localAccountService.findAccountByEmail(email);
      if (account == null) {
        return PasswordResetResult.failure(
          'Could not find the account for password reset.',
        );
      }

      final challenge =
          await localAccountService.getRecoveryChallengeForEmail(email);
      final now = localAccountService.now();
      if (challenge == null ||
          !challenge.verified ||
          challenge.isLockedOut ||
          challenge.isExpiredAt(now)) {
        return PasswordResetResult.failure(
          'Recovery verification has expired or is incomplete. Please restart password recovery.',
        );
      }

      await localAccountService.updatePassword(
        accountId: account.id,
        newPassword: newPassword,
      );
      await localAccountService.clearRecoveryChallenge(account.id);

      return PasswordResetResult.succeeded();
    } on LocalStorageException catch (e) {
      return PasswordResetResult.failure(e.message);
    } catch (_) {
      return PasswordResetResult.failure(
        'Failed to save your new password locally. Please try again.',
      );
    }
  }

  @override
  Stream<bool> get onPasswordRecoveryReady => const Stream.empty();

  @override
  Future<bool> hasActivePasswordRecoverySession() async => false;

  @override
  Stream<LocalAccount> watchEmailConfirmation({required String email}) =>
      const Stream.empty();

  @override
  Future<AuthResult> completeEmailConfirmation({
    required String email,
    String? password,
    bool rememberMe = true,
  }) async {
    final account = await localAccountService.findAccountByEmail(email);
    if (account == null) {
      return AuthResult.failure('No local account found for $email.');
    }
    final session = await localAccountService.createSessionForAccount(
      account: account,
      tokenVersion: 1,
      rememberMe: rememberMe,
    );
    return AuthResult.authenticated(account: account, session: session);
  }

  @override
  Future<void> resendEmailConfirmation({required String email}) async {}

  @override
  Future<void> dispose() async {}

  String _generateRecoveryCode() {
    final value = _random.nextInt(1000000);
    return value.toString().padLeft(6, '0');
  }
}
