import 'account_permissions.dart';
import 'professional_document.dart';
import 'registration_data.dart';

class AspirantProfile {
  final DateTime createdAt;

  const AspirantProfile({
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'createdAt': createdAt.toIso8601String(),
      };

  factory AspirantProfile.fromJson(Map<String, dynamic> json) {
    return AspirantProfile(
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class CyclistProfile {
  final DateTime createdAt;

  const CyclistProfile({
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'createdAt': createdAt.toIso8601String(),
      };

  factory CyclistProfile.fromJson(Map<String, dynamic> json) {
    return CyclistProfile(
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class BicycleFitterProfile {
  final String? professionalDisplayName;
  final String? shopOrBusinessName;
  final String? businessAddress;
  final String? yearsOfExperience;
  final String? specialization;
  final List<ProfessionalDocument> certifications;
  final List<ProfessionalDocument> supportingDocuments;
  final bool professionalSubmitted;

  const BicycleFitterProfile({
    this.professionalDisplayName,
    this.shopOrBusinessName,
    this.businessAddress,
    this.yearsOfExperience,
    this.specialization,
    this.certifications = const [],
    this.supportingDocuments = const [],
    this.professionalSubmitted = false,
  });

  BicycleFitterProfile copyWith({
    String? professionalDisplayName,
    String? shopOrBusinessName,
    String? businessAddress,
    String? yearsOfExperience,
    String? specialization,
    List<ProfessionalDocument>? certifications,
    List<ProfessionalDocument>? supportingDocuments,
    bool? professionalSubmitted,
  }) {
    return BicycleFitterProfile(
      professionalDisplayName:
          professionalDisplayName ?? this.professionalDisplayName,
      shopOrBusinessName: shopOrBusinessName ?? this.shopOrBusinessName,
      businessAddress: businessAddress ?? this.businessAddress,
      yearsOfExperience: yearsOfExperience ?? this.yearsOfExperience,
      specialization: specialization ?? this.specialization,
      certifications: certifications ?? this.certifications,
      supportingDocuments: supportingDocuments ?? this.supportingDocuments,
      professionalSubmitted:
          professionalSubmitted ?? this.professionalSubmitted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'professionalDisplayName': professionalDisplayName,
      'shopOrBusinessName': shopOrBusinessName,
      'businessAddress': businessAddress,
      'yearsOfExperience': yearsOfExperience,
      'specialization': specialization,
      'certifications': certifications.map((c) => c.toJson()).toList(),
      'supportingDocuments':
          supportingDocuments.map((d) => d.toJson()).toList(),
      'professionalSubmitted': professionalSubmitted,
    };
  }

  factory BicycleFitterProfile.fromJson(Map<String, dynamic> json) {
    final rawCerts = json['certifications'];
    final certs = rawCerts is List
        ? rawCerts
            .whereType<Map<String, dynamic>>()
            .map(ProfessionalDocument.fromJson)
            .toList()
        : const <ProfessionalDocument>[];

    final rawSupporting = json['supportingDocuments'];
    final supporting = rawSupporting is List
        ? rawSupporting
            .whereType<Map<String, dynamic>>()
            .map(ProfessionalDocument.fromJson)
            .toList()
        : const <ProfessionalDocument>[];

    return BicycleFitterProfile(
      professionalDisplayName: json['professionalDisplayName'] as String?,
      shopOrBusinessName: json['shopOrBusinessName'] as String?,
      businessAddress: json['businessAddress'] as String?,
      yearsOfExperience: json['yearsOfExperience'] as String?,
      specialization: json['specialization'] as String?,
      certifications: certs,
      supportingDocuments: supporting,
      professionalSubmitted: json['professionalSubmitted'] as bool? ?? false,
    );
  }
}

class LocalAccount {
  final String id;
  final List<AccountRole> roles;
  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final String mobileNumber;
  final String? avatarUrl;
  final DateTime dateOfBirth;
  final String gender;
  final DateTime createdAt;
  final int loginCount;
  final DateTime? faceVerifiedAt;

  // Role-specific sub-profiles
  final AspirantProfile? aspirantProfile;
  final CyclistProfile? cyclistProfile;
  final BicycleFitterProfile? bicycleFitterProfile;

  // Backward-compatible Bicycle Fitter professional registration details
  final String? professionalDisplayName;
  final String? shopOrBusinessName;
  final String? businessAddress;
  final String? yearsOfExperience;
  final String? specialization;
  final List<ProfessionalDocument> certifications;
  final List<ProfessionalDocument> supportingDocuments;
  final bool professionalSubmitted;

  LocalAccount({
    required this.id,
    List<AccountRole>? roles,
    AccountRole? accountType,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.mobileNumber,
    this.avatarUrl,
    required this.dateOfBirth,
    required this.gender,
    required this.createdAt,
    this.loginCount = 0,
    this.faceVerifiedAt,
    this.aspirantProfile,
    this.cyclistProfile,
    this.bicycleFitterProfile,
    this.professionalDisplayName,
    this.shopOrBusinessName,
    this.businessAddress,
    this.yearsOfExperience,
    this.specialization,
    this.certifications = const [],
    this.supportingDocuments = const [],
    this.professionalSubmitted = false,
  }) : roles = List<AccountRole>.unmodifiable(
          (roles != null && roles.isNotEmpty)
              ? roles
              : [accountType ?? AccountRole.cyclist],
        );

  AccountRole get accountType => defaultRole;
  AccountRole get defaultRole =>
      roles.isNotEmpty ? roles.first : AccountRole.cyclist;

  bool get isReturningUser => loginCount > 0;

  bool hasRole(AccountRole role) => roles.contains(role);

  bool get isAspirantOnly =>
      roles.length == 1 && roles.first == AccountRole.aspirant;
  bool get isCyclistOnly =>
      roles.length == 1 && roles.first == AccountRole.cyclist;
  bool get isFitterOnly =>
      roles.length == 1 && roles.first == AccountRole.fitter;
  bool get isMultiRole =>
      hasRole(AccountRole.cyclist) && hasRole(AccountRole.fitter);

  bool hasPermission(AppFeaturePermission permission) =>
      AccountPermissions.hasPermission(roles, permission);

  String get fullName => '$firstName $lastName'.trim();

  LocalAccount copyWith({
    List<AccountRole>? roles,
    int? loginCount,
    DateTime? faceVerifiedAt,
    bool clearFaceVerifiedAt = false,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    AspirantProfile? aspirantProfile,
    bool clearAspirantProfile = false,
    CyclistProfile? cyclistProfile,
    bool clearCyclistProfile = false,
    BicycleFitterProfile? bicycleFitterProfile,
    bool clearBicycleFitterProfile = false,
    String? professionalDisplayName,
    String? shopOrBusinessName,
    String? businessAddress,
    String? yearsOfExperience,
    String? specialization,
    List<ProfessionalDocument>? certifications,
    List<ProfessionalDocument>? supportingDocuments,
    bool? professionalSubmitted,
  }) {
    final nextFitterProfile = clearBicycleFitterProfile
        ? null
        : (bicycleFitterProfile ?? this.bicycleFitterProfile);

    return LocalAccount(
      id: id,
      roles: roles ?? this.roles,
      firstName: firstName,
      lastName: lastName,
      username: username,
      email: email,
      mobileNumber: mobileNumber,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      dateOfBirth: dateOfBirth,
      gender: gender,
      createdAt: createdAt,
      loginCount: loginCount ?? this.loginCount,
      faceVerifiedAt:
          clearFaceVerifiedAt ? null : (faceVerifiedAt ?? this.faceVerifiedAt),
      aspirantProfile: clearAspirantProfile
          ? null
          : (aspirantProfile ?? this.aspirantProfile),
      cyclistProfile: clearCyclistProfile
          ? null
          : (cyclistProfile ?? this.cyclistProfile),
      bicycleFitterProfile: nextFitterProfile,
      professionalDisplayName:
          professionalDisplayName ??
          nextFitterProfile?.professionalDisplayName ??
          this.professionalDisplayName,
      shopOrBusinessName:
          shopOrBusinessName ??
          nextFitterProfile?.shopOrBusinessName ??
          this.shopOrBusinessName,
      businessAddress:
          businessAddress ??
          nextFitterProfile?.businessAddress ??
          this.businessAddress,
      yearsOfExperience:
          yearsOfExperience ??
          nextFitterProfile?.yearsOfExperience ??
          this.yearsOfExperience,
      specialization:
          specialization ??
          nextFitterProfile?.specialization ??
          this.specialization,
      certifications:
          certifications ??
          nextFitterProfile?.certifications ??
          this.certifications,
      supportingDocuments:
          supportingDocuments ??
          nextFitterProfile?.supportingDocuments ??
          this.supportingDocuments,
      professionalSubmitted:
          professionalSubmitted ??
          nextFitterProfile?.professionalSubmitted ??
          this.professionalSubmitted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'accountType': defaultRole.apiValue,
      'roles': roles.map((r) => r.apiValue).toList(),
      'firstName': firstName,
      'lastName': lastName,
      'username': username,
      'email': email,
      'mobileNumber': mobileNumber,
      'avatarUrl': avatarUrl,
      'dateOfBirth': RegistrationData.formatDateForApi(dateOfBirth),
      'gender': gender,
      'createdAt': createdAt.toIso8601String(),
      'loginCount': loginCount,
      if (faceVerifiedAt != null)
        'faceVerifiedAt': faceVerifiedAt!.toIso8601String(),
      if (aspirantProfile != null) 'aspirantProfile': aspirantProfile!.toJson(),
      if (cyclistProfile != null) 'cyclistProfile': cyclistProfile!.toJson(),
      if (bicycleFitterProfile != null)
        'bicycleFitterProfile': bicycleFitterProfile!.toJson(),
      'professionalDisplayName': professionalDisplayName,
      'shopOrBusinessName': shopOrBusinessName,
      'businessAddress': businessAddress,
      'yearsOfExperience': yearsOfExperience,
      'specialization': specialization,
      'certifications': certifications.map((c) => c.toJson()).toList(),
      'supportingDocuments':
          supportingDocuments.map((d) => d.toJson()).toList(),
      'professionalSubmitted': professionalSubmitted,
    };
  }

  factory LocalAccount.fromJson(Map<String, dynamic> json) {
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
      final legacyRole = AccountRole.values.firstWhere(
        (r) => r.apiValue == roleValue,
        orElse: () => AccountRole.cyclist,
      );
      parsedRoles.add(legacyRole);
    }

    final createdAt =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now();

    final rawCerts = json['certifications'];
    final certs = rawCerts is List
        ? rawCerts
            .whereType<Map<String, dynamic>>()
            .map(ProfessionalDocument.fromJson)
            .toList()
        : const <ProfessionalDocument>[];

    final rawSupporting = json['supportingDocuments'];
    final supporting = rawSupporting is List
        ? rawSupporting
            .whereType<Map<String, dynamic>>()
            .map(ProfessionalDocument.fromJson)
            .toList()
        : const <ProfessionalDocument>[];

    final rawAspirant = json['aspirantProfile'];
    final aspirantProfile = rawAspirant is Map<String, dynamic>
        ? AspirantProfile.fromJson(rawAspirant)
        : (parsedRoles.contains(AccountRole.aspirant)
            ? AspirantProfile(createdAt: createdAt)
            : null);

    final rawCyclist = json['cyclistProfile'];
    final cyclistProfile = rawCyclist is Map<String, dynamic>
        ? CyclistProfile.fromJson(rawCyclist)
        : (parsedRoles.contains(AccountRole.cyclist)
            ? CyclistProfile(createdAt: createdAt)
            : null);

    final rawFitter = json['bicycleFitterProfile'];
    final BicycleFitterProfile? fitterProfile = rawFitter is Map<String, dynamic>
        ? BicycleFitterProfile.fromJson(rawFitter)
        : (parsedRoles.contains(AccountRole.fitter)
            ? BicycleFitterProfile(
                professionalDisplayName:
                    json['professionalDisplayName'] as String?,
                shopOrBusinessName: json['shopOrBusinessName'] as String?,
                businessAddress: json['businessAddress'] as String?,
                yearsOfExperience: json['yearsOfExperience'] as String?,
                specialization: json['specialization'] as String?,
                certifications: certs,
                supportingDocuments: supporting,
                professionalSubmitted:
                    json['professionalSubmitted'] as bool? ?? false,
              )
            : null);

    return LocalAccount(
      id: json['id'] as String? ?? '',
      roles: parsedRoles,
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      mobileNumber: json['mobileNumber'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      dateOfBirth: DateTime.tryParse(json['dateOfBirth'] as String? ?? '') ??
          DateTime(2000, 1, 1),
      gender: json['gender'] as String? ?? '',
      createdAt: createdAt,
      loginCount: json['loginCount'] as int? ?? 0,
      faceVerifiedAt: DateTime.tryParse(json['faceVerifiedAt'] as String? ?? ''),
      aspirantProfile: aspirantProfile,
      cyclistProfile: cyclistProfile,
      bicycleFitterProfile: fitterProfile,
      professionalDisplayName:
          json['professionalDisplayName'] as String? ??
          fitterProfile?.professionalDisplayName,
      shopOrBusinessName:
          json['shopOrBusinessName'] as String? ??
          fitterProfile?.shopOrBusinessName,
      businessAddress:
          json['businessAddress'] as String? ??
          fitterProfile?.businessAddress,
      yearsOfExperience:
          json['yearsOfExperience'] as String? ??
          fitterProfile?.yearsOfExperience,
      specialization:
          json['specialization'] as String? ?? fitterProfile?.specialization,
      certifications:
          certs.isNotEmpty ? certs : (fitterProfile?.certifications ?? const []),
      supportingDocuments: supporting.isNotEmpty
          ? supporting
          : (fitterProfile?.supportingDocuments ?? const []),
      professionalSubmitted:
          json['professionalSubmitted'] as bool? ??
          fitterProfile?.professionalSubmitted ??
          false,
    );
  }
}
