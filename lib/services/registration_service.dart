import '../models/auth_models.dart';
import '../models/local_account.dart';
import '../models/registration_data.dart';
import 'local_account_service.dart';

class RegistrationSubmissionResult {
  final LocalAccount account;
  final bool isLocalOnly;
  final bool requiresEmailVerification;
  final String? pendingEmail;

  const RegistrationSubmissionResult({
    required this.account,
    this.isLocalOnly = true,
    this.requiresEmailVerification = false,
    this.pendingEmail,
  });
}

abstract class RegistrationService {
  Future<RegistrationSubmissionResult> submitRegistration(
    RegistrationData data,
  );

  Stream<LocalAccount> watchEmailConfirmation({
    required String email,
  });

  Future<AuthResult> completeEmailConfirmation({
    required String email,
    String? password,
  });

  Future<void> resendSignUpConfirmation({
    required String email,
  });
}

/// Local device registration service.
/// Used in offline mode and widget tests.
class LocalRegistrationService implements RegistrationService {
  final LocalAccountService localAccountService;

  const LocalRegistrationService({
    required this.localAccountService,
  });

  @override
  Future<RegistrationSubmissionResult> submitRegistration(
    RegistrationData data,
  ) async {
    final account = await localAccountService.registerAccount(data);
    return RegistrationSubmissionResult(
      account: account,
      isLocalOnly: true,
      requiresEmailVerification: false,
    );
  }

  @override
  Stream<LocalAccount> watchEmailConfirmation({required String email}) =>
      const Stream.empty();

  @override
  Future<AuthResult> completeEmailConfirmation({
    required String email,
    String? password,
  }) async {
    final account = await localAccountService.findAccountByEmail(email);
    if (account == null) {
      return AuthResult.failure('No pending local account found for $email.');
    }
    final session = await localAccountService.readActiveSession() ??
        await localAccountService.createSessionForAccount(
          account: account,
          tokenVersion: 1,
          rememberMe: true,
        );
    return AuthResult.authenticated(account: account, session: session);
  }

  @override
  Future<void> resendSignUpConfirmation({required String email}) async {}
}
