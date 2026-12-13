import 'local_account.dart';
import 'registration_data.dart';

class LocalCredentialRecord {
  final String accountId;
  final String normalizedEmail;
  final String passwordHash;
  final DateTime passwordUpdatedAt;
  final int tokenVersion;

  const LocalCredentialRecord({
    required this.accountId,
    required this.normalizedEmail,
    required this.passwordHash,
    required this.passwordUpdatedAt,
    this.tokenVersion = 1,
  });

  LocalCredentialRecord copyWith({
    String? normalizedEmail,
    String? passwordHash,
    DateTime? passwordUpdatedAt,
    int? tokenVersion,
  }) {
    return LocalCredentialRecord(
      accountId: accountId,
      normalizedEmail: normalizedEmail ?? this.normalizedEmail,
      passwordHash: passwordHash ?? this.passwordHash,
      passwordUpdatedAt: passwordUpdatedAt ?? this.passwordUpdatedAt,
      tokenVersion: tokenVersion ?? this.tokenVersion,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accountId': accountId,
      'normalizedEmail': normalizedEmail,
      'passwordHash': passwordHash,
      'passwordUpdatedAt': passwordUpdatedAt.toIso8601String(),
      'tokenVersion': tokenVersion,
    };
  }

  factory LocalCredentialRecord.fromJson(Map<String, dynamic> json) {
    return LocalCredentialRecord(
      accountId: json['accountId'] as String? ?? '',
      normalizedEmail: (json['normalizedEmail'] as String? ?? '').toLowerCase(),
      passwordHash: json['passwordHash'] as String? ?? '',
      passwordUpdatedAt:
          DateTime.tryParse(json['passwordUpdatedAt'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
      tokenVersion: json['tokenVersion'] as int? ?? 1,
    );
  }
}

class AuthSession {
  final String sessionId;
  final String accountId;
  final List<AccountRole> roles;
  final int tokenVersion;
  final bool rememberMe;
  final DateTime createdAt;
  final DateTime expiresAt;

  AuthSession({
    required this.sessionId,
    required this.accountId,
    List<AccountRole>? roles,
    AccountRole? accountType,
    required this.tokenVersion,
    required this.rememberMe,
    required this.createdAt,
    required this.expiresAt,
  }) : roles = List<AccountRole>.unmodifiable(
          (roles != null && roles.isNotEmpty)
              ? roles
              : [accountType ?? AccountRole.cyclist],
        );

  AccountRole get accountType =>
      roles.isNotEmpty ? roles.first : AccountRole.cyclist;

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'accountId': accountId,
      'accountType': accountType.apiValue,
      'roles': roles.map((r) => r.apiValue).toList(),
      'tokenVersion': tokenVersion,
      'rememberMe': rememberMe,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
    };
  }

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final parsedRoles = <AccountRole>[];
    final rawRoles = json['roles'];
    if (rawRoles is List) {
      for (final item in rawRoles) {
        if (item is String) {
          for (final role in AccountRole.values) {
            if (role.apiValue == item && !parsedRoles.contains(role)) {
              parsedRoles.add(role);
            }
          }
        }
      }
    }

    if (parsedRoles.isEmpty) {
      final roleValue = json['accountType'] as String?;
      final role = AccountRole.values.firstWhere(
        (r) => r.apiValue == roleValue,
        orElse: () => AccountRole.cyclist,
      );
      parsedRoles.add(role);
    }

    return AuthSession(
      sessionId: json['sessionId'] as String? ?? '',
      accountId: json['accountId'] as String? ?? '',
      roles: parsedRoles,
      tokenVersion: json['tokenVersion'] as int? ?? 1,
      rememberMe: json['rememberMe'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class LocalRecoveryChallenge {
  final String accountId;
  final String normalizedEmail;
  final String codeHash;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int failedAttempts;
  final int maxAttempts;
  final bool verified;

  const LocalRecoveryChallenge({
    required this.accountId,
    required this.normalizedEmail,
    required this.codeHash,
    required this.createdAt,
    required this.expiresAt,
    this.failedAttempts = 0,
    this.maxAttempts = 5,
    this.verified = false,
  });

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  bool get isLockedOut => failedAttempts >= maxAttempts;

  int get remainingAttempts =>
      (maxAttempts - failedAttempts).clamp(0, maxAttempts);

  LocalRecoveryChallenge copyWith({
    int? failedAttempts,
    bool? verified,
  }) {
    return LocalRecoveryChallenge(
      accountId: accountId,
      normalizedEmail: normalizedEmail,
      codeHash: codeHash,
      createdAt: createdAt,
      expiresAt: expiresAt,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      maxAttempts: maxAttempts,
      verified: verified ?? this.verified,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accountId': accountId,
      'normalizedEmail': normalizedEmail,
      'codeHash': codeHash,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'failedAttempts': failedAttempts,
      'maxAttempts': maxAttempts,
      'verified': verified,
    };
  }

  factory LocalRecoveryChallenge.fromJson(Map<String, dynamic> json) {
    return LocalRecoveryChallenge(
      accountId: json['accountId'] as String? ?? '',
      normalizedEmail: (json['normalizedEmail'] as String? ?? '').toLowerCase(),
      codeHash: json['codeHash'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      failedAttempts: json['failedAttempts'] as int? ?? 0,
      maxAttempts: json['maxAttempts'] as int? ?? 5,
      verified: json['verified'] as bool? ?? false,
    );
  }
}

class AuthResult {
  final bool success;
  final LocalAccount? account;
  final AuthSession? session;
  final String? errorMessage;
  final bool requiresEmailVerification;
  final String? pendingEmail;

  const AuthResult._({
    required this.success,
    this.account,
    this.session,
    this.errorMessage,
    this.requiresEmailVerification = false,
    this.pendingEmail,
  });

  factory AuthResult.authenticated({
    required LocalAccount account,
    required AuthSession session,
  }) {
    return AuthResult._(
      success: true,
      account: account,
      session: session,
    );
  }

  factory AuthResult.emailVerificationRequired({
    required String email,
    String? errorMessage,
  }) {
    return AuthResult._(
      success: false,
      requiresEmailVerification: true,
      pendingEmail: email,
      errorMessage: errorMessage ??
          'Please verify your email address before signing in.',
    );
  }

  factory AuthResult.failure(String message) {
    return AuthResult._(
      success: false,
      errorMessage: message,
    );
  }
}

class PasswordRecoveryChallengeResult {
  final bool success;
  final String? normalizedEmail;
  final String? developmentRecoveryCode;
  final DateTime? expiresAt;
  final int maxAttempts;
  final String? errorMessage;

  const PasswordRecoveryChallengeResult._({
    required this.success,
    this.normalizedEmail,
    this.developmentRecoveryCode,
    this.expiresAt,
    this.maxAttempts = 5,
    this.errorMessage,
  });

  factory PasswordRecoveryChallengeResult.issued({
    required String normalizedEmail,
    String? developmentRecoveryCode,
    required DateTime expiresAt,
    required int maxAttempts,
  }) {
    return PasswordRecoveryChallengeResult._(
      success: true,
      normalizedEmail: normalizedEmail,
      developmentRecoveryCode: developmentRecoveryCode,
      expiresAt: expiresAt,
      maxAttempts: maxAttempts,
    );
  }

  factory PasswordRecoveryChallengeResult.failure(String message) {
    return PasswordRecoveryChallengeResult._(
      success: false,
      errorMessage: message,
    );
  }
}

class RecoveryVerificationResult {
  final bool success;
  final int? remainingAttempts;
  final bool isExpired;
  final bool isLockedOut;
  final String? errorMessage;

  const RecoveryVerificationResult._({
    required this.success,
    this.remainingAttempts,
    this.isExpired = false,
    this.isLockedOut = false,
    this.errorMessage,
  });

  factory RecoveryVerificationResult.verified() {
    return const RecoveryVerificationResult._(success: true);
  }

  factory RecoveryVerificationResult.failure(
    String message, {
    int? remainingAttempts,
    bool isExpired = false,
    bool isLockedOut = false,
  }) {
    return RecoveryVerificationResult._(
      success: false,
      remainingAttempts: remainingAttempts,
      isExpired: isExpired,
      isLockedOut: isLockedOut,
      errorMessage: message,
    );
  }
}

class PasswordResetResult {
  final bool success;
  final String? errorMessage;

  const PasswordResetResult._({
    required this.success,
    this.errorMessage,
  });

  factory PasswordResetResult.succeeded() {
    return const PasswordResetResult._(success: true);
  }

  factory PasswordResetResult.failure(String message) {
    return PasswordResetResult._(
      success: false,
      errorMessage: message,
    );
  }
}
