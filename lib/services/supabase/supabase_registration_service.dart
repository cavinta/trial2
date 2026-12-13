import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/supabase_config.dart';
import '../../models/auth_models.dart';
import '../../models/local_account.dart';
import '../../models/registration_data.dart';
import '../../utils/philippine_phone_utils.dart';
import '../account_repository.dart';
import '../local_account_service.dart';
import '../registration_service.dart';
import 'supabase_account_repository.dart';
import 'supabase_auth_service.dart';
import 'supabase_error_mapper.dart';

class SupabaseRegistrationService implements RegistrationService {
  final SupabaseClient client;
  final SupabaseAccountRepository accountRepository;
  final SupabaseAuthPrefs _prefs;

  SupabaseRegistrationService({
    required this.client,
    SupabaseAccountRepository? accountRepository,
    SupabaseAuthPrefs? prefs,
  })  : accountRepository =
            accountRepository ?? SupabaseAccountRepository(client: client),
        _prefs = prefs ?? SharedPreferencesSupabaseAuthPrefs();

  @override
  Future<RegistrationSubmissionResult> submitRegistration(
    RegistrationData data,
  ) async {
    final roles = data.roles;
    final dob = data.dateOfBirth;
    final gender = data.gender;
    final normalizedMobile =
        PhilippinePhoneUtils.normalizeForStorage(data.mobileNumber);

    if (roles.isEmpty ||
        data.firstName.trim().isEmpty ||
        data.lastName.trim().isEmpty ||
        data.username.trim().isEmpty ||
        data.email.trim().isEmpty ||
        normalizedMobile.isEmpty ||
        dob == null ||
        gender == null ||
        gender.trim().isEmpty ||
        data.password.isEmpty) {
      throw const AccountRepositoryException(
        'Please complete all required registration fields.',
      );
    }

    if (RegExp(r'[0-9]').hasMatch(data.firstName) ||
        RegExp(r'[0-9]').hasMatch(data.lastName)) {
      throw const AccountRepositoryException(
        'First and last name cannot contain numbers.',
      );
    }

    if (roles.contains(AccountRole.aspirant) && roles.length > 1) {
      throw const AccountRepositoryException(
        'Aspirant accounts cannot be combined with Cyclist or Bicycle Fitter roles.',
      );
    }

    final mobileError = PhilippinePhoneUtils.validate(normalizedMobile);
    if (mobileError != null) {
      throw AccountRepositoryException(mobileError);
    }

    final normalizedUsername = _normalizeUsername(data.username);
    final trimmedEmail = data.email.trim();

    try {
      final response = await client.auth.signUp(
        email: trimmedEmail,
        password: data.password,
        emailRedirectTo: SupabaseConfig.redirectUrl,
        data: {
          'first_name': data.firstName.trim(),
          'last_name': data.lastName.trim(),
          'username': normalizedUsername,
          'mobile_number': normalizedMobile,
          'date_of_birth': RegistrationData.formatDateForApi(dob),
          'gender': gender.trim(),
          'roles': roles.map((r) => r.apiValue).toList(),
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AccountRepositoryException(
          'Could not create your account right now. Please try again.',
        );
      }

      // When Confirm Email is enabled in Supabase and an existing confirmed
      // email signs up again, Supabase returns a user with empty identities.
      final identities = user.identities;
      if (identities != null && identities.isEmpty) {
        throw const DuplicateAccountException(
          'An account with this email address already exists.',
        );
      }

      final pendingAccount = _buildPendingAccount(
        userId: user.id,
        roles: roles,
        firstName: data.firstName.trim(),
        lastName: data.lastName.trim(),
        username: normalizedUsername,
        email: trimmedEmail,
        mobileNumber: normalizedMobile,
        dateOfBirth: dob,
        gender: gender.trim(),
      );

      await _prefs.setRememberMe(true);

      if (response.session == null) {
        return RegistrationSubmissionResult(
          account: pendingAccount,
          isLocalOnly: false,
          requiresEmailVerification: true,
          pendingEmail: trimmedEmail,
        );
      }

      await _prefs.setHasSignedInBefore(true);

      final hydrated =
          await accountRepository.fetchAccountById(user.id) ?? pendingAccount;

      return RegistrationSubmissionResult(
        account: hydrated,
        isLocalOnly: false,
        requiresEmailVerification: false,
      );
    } on DuplicateAccountException {
      rethrow;
    } on AccountRepositoryException {
      rethrow;
    } on AuthException catch (e) {
      if (e.code == 'user_already_exists' ||
          e.message.toLowerCase().contains('already registered')) {
        throw DuplicateAccountException(
          SupabaseErrorMapper.mapAuthExceptionMessage(e),
        );
      }
      throw AccountRepositoryException(
        SupabaseErrorMapper.mapAuthExceptionMessage(e),
      );
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } on SocketException {
      throw const AccountRepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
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
          SupabaseAuthService.fallbackAccountFromUser(existingUser);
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
            SupabaseAuthService.fallbackAccountFromUser(user);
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

      await _prefs.setHasSignedInBefore(true);
      await _prefs.setRememberMe(true);

      final account = await accountRepository.fetchAccountById(user.id) ??
          SupabaseAuthService.fallbackAccountFromUser(user);

      final authSession = AuthSession(
        sessionId: session.accessToken,
        accountId: account.id,
        roles: account.roles,
        tokenVersion: 1,
        rememberMe: true,
        createdAt: DateTime.now(),
        expiresAt: session.expiresAt != null
            ? DateTime.fromMillisecondsSinceEpoch(session.expiresAt! * 1000)
            : DateTime.now().add(const Duration(days: 7)),
      );

      return AuthResult.authenticated(account: account, session: authSession);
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
  Future<void> resendSignUpConfirmation({required String email}) async {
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

  LocalAccount _buildPendingAccount({
    required String userId,
    required List<AccountRole> roles,
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required String mobileNumber,
    required DateTime dateOfBirth,
    required String gender,
  }) {
    final now = DateTime.now();
    return LocalAccount(
      id: userId,
      roles: roles,
      firstName: firstName,
      lastName: lastName,
      username: username,
      email: email,
      mobileNumber: mobileNumber,
      dateOfBirth: dateOfBirth,
      gender: gender,
      createdAt: now,
      aspirantProfile: roles.contains(AccountRole.aspirant)
          ? AspirantProfile(createdAt: now)
          : null,
      cyclistProfile: roles.contains(AccountRole.cyclist)
          ? CyclistProfile(createdAt: now)
          : null,
      bicycleFitterProfile: roles.contains(AccountRole.fitter)
          ? const BicycleFitterProfile()
          : null,
    );
  }

  static String _normalizeUsername(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
  }
}
