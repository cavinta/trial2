import 'package:flutter/foundation.dart';
import '../utils/philippine_phone_utils.dart';
import 'professional_document.dart';

enum AccountRole {
  aspirant('aspirant', "I'm an Aspirant", 'Aspirant'),
  cyclist('cyclist', "I'm a Cyclist", 'Cyclist'),
  fitter('fitter', "I'm a Bicycle Fitter", 'Bicycle Fitter');

  final String apiValue;
  final String displayName;
  final String shortLabel;

  const AccountRole(this.apiValue, this.displayName, this.shortLabel);
}

class RegistrationData extends ChangeNotifier {
  final List<AccountRole> _roles = [];
  String _firstName = '';
  String _lastName = '';
  String _username = '';
  String _email = '';
  String _mobileNumber = '';
  DateTime? _dateOfBirth;
  String? _gender;
  String _password = '';
  String _confirmPassword = '';
  bool _acceptedTerms = false;

  // Bicycle Fitter professional registration fields
  String _professionalDisplayName = '';
  String _shopOrBusinessName = '';
  String _businessAddress = '';
  String? _yearsOfExperience;
  String? _specialization;
  final List<ProfessionalDocument> _certifications = [];
  final List<ProfessionalDocument> _supportingDocuments = [];
  bool _professionalSubmitted = false;

  static const List<String> genderOptions = [
    'Woman',
    'Man',
    'Non-binary',
    'Prefer not to say',
  ];

  static final List<String> yearsOfExperienceOptions = List<String>.unmodifiable(
    List.generate(
      20,
      (index) {
        if (index == 0) return '1 Year';
        if (index == 19) return '20+ Years';
        return '${index + 1} Years';
      },
    ),
  );

  static const List<String> specializationOptions = [
    'Road & Endurance',
    'Triathlon & Time Trial (Aero)',
    'Off-Road (MTB, Gravel, Cyclocross)',
  ];

  List<AccountRole> get roles => List<AccountRole>.unmodifiable(_roles);
  AccountRole? get role => _roles.isEmpty ? null : _roles.first;
  bool get hasAnyRole => _roles.isNotEmpty;
  bool get hasAspirantRole => _roles.contains(AccountRole.aspirant);
  bool get hasCyclistRole => _roles.contains(AccountRole.cyclist);
  bool get hasFitterRole => _roles.contains(AccountRole.fitter);
  bool get isMultiRole => hasCyclistRole && hasFitterRole;

  bool hasRole(AccountRole target) => _roles.contains(target);

  String get selectedRolesSummary {
    if (_roles.isEmpty) return '';
    if (isMultiRole) return "I'm a Cyclist and a Bicycle Fitter";
    return _roles.first.displayName;
  }

  String get firstName => _firstName;
  String get lastName => _lastName;
  String get username => _username;
  String get email => _email;
  String get mobileNumber => _mobileNumber;
  DateTime? get dateOfBirth => _dateOfBirth;
  String? get gender => _gender;
  String get password => _password;
  String get confirmPassword => _confirmPassword;
  bool get acceptedTerms => _acceptedTerms;

  String get professionalDisplayName => _professionalDisplayName;
  String get shopOrBusinessName => _shopOrBusinessName;
  String get businessAddress => _businessAddress;
  String? get yearsOfExperience => _yearsOfExperience;
  String? get specialization => _specialization;
  List<ProfessionalDocument> get certifications =>
      List<ProfessionalDocument>.unmodifiable(_certifications);
  List<ProfessionalDocument> get supportingDocuments =>
      List<ProfessionalDocument>.unmodifiable(_supportingDocuments);
  bool get professionalSubmitted => _professionalSubmitted;

  void setRole(AccountRole? value) {
    setRoles(value == null ? const [] : [value]);
  }

  void setRoles(Iterable<AccountRole> value) {
    final normalized = _normalizeRoles(value);
    if (listEquals(_roles, normalized)) return;
    _roles
      ..clear()
      ..addAll(normalized);
    notifyListeners();
  }

  void toggleRole(AccountRole value) {
    if (value == AccountRole.aspirant) {
      if (hasAspirantRole) {
        setRoles(const []);
      } else {
        setRoles(const [AccountRole.aspirant]);
      }
      return;
    }

    final next = _roles
        .where((existing) => existing != AccountRole.aspirant)
        .toList();
    if (next.contains(value)) {
      next.remove(value);
    } else {
      next.add(value);
    }
    setRoles(next);
  }

  static List<AccountRole> _normalizeRoles(Iterable<AccountRole> value) {
    final unique = value.toSet();
    if (unique.isEmpty) return const [];
    if (unique.contains(AccountRole.aspirant)) {
      return const [AccountRole.aspirant];
    }
    final ordered = <AccountRole>[];
    if (unique.contains(AccountRole.cyclist)) {
      ordered.add(AccountRole.cyclist);
    }
    if (unique.contains(AccountRole.fitter)) {
      ordered.add(AccountRole.fitter);
    }
    return ordered;
  }

  void updatePersonalInfo({
    String? firstName,
    String? lastName,
    String? username,
    String? email,
    String? mobileNumber,
    DateTime? dateOfBirth,
    String? gender,
  }) {
    var changed = false;
    if (firstName != null && firstName != _firstName) {
      _firstName = firstName;
      changed = true;
    }
    if (lastName != null && lastName != _lastName) {
      _lastName = lastName;
      changed = true;
    }
    if (username != null && username != _username) {
      _username = username;
      changed = true;
    }
    if (email != null && email != _email) {
      _email = email;
      changed = true;
    }
    if (mobileNumber != null) {
      final normalizedMobile =
          PhilippinePhoneUtils.normalizeForStorage(mobileNumber);
      if (normalizedMobile != _mobileNumber) {
        _mobileNumber = normalizedMobile;
        changed = true;
      }
    }
    if (dateOfBirth != null && dateOfBirth != _dateOfBirth) {
      _dateOfBirth = dateOfBirth;
      changed = true;
    }
    if (gender != null && gender != _gender) {
      _gender = gender;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void updateCredentials({
    String? password,
    String? confirmPassword,
    bool? acceptedTerms,
  }) {
    var changed = false;
    if (password != null && password != _password) {
      _password = password;
      changed = true;
    }
    if (confirmPassword != null && confirmPassword != _confirmPassword) {
      _confirmPassword = confirmPassword;
      changed = true;
    }
    if (acceptedTerms != null && acceptedTerms != _acceptedTerms) {
      _acceptedTerms = acceptedTerms;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void updateProfessionalPractice({
    String? professionalDisplayName,
    String? shopOrBusinessName,
    String? businessAddress,
  }) {
    var changed = false;
    if (professionalDisplayName != null &&
        professionalDisplayName != _professionalDisplayName) {
      _professionalDisplayName = professionalDisplayName;
      changed = true;
    }
    if (shopOrBusinessName != null &&
        shopOrBusinessName != _shopOrBusinessName) {
      _shopOrBusinessName = shopOrBusinessName;
      changed = true;
    }
    if (businessAddress != null && businessAddress != _businessAddress) {
      _businessAddress = businessAddress;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void updateProfessionalDetails({
    String? yearsOfExperience,
    String? specialization,
  }) {
    var changed = false;
    if (yearsOfExperience != null &&
        yearsOfExperience != _yearsOfExperience) {
      _yearsOfExperience = yearsOfExperience;
      changed = true;
    }
    if (specialization != null && specialization != _specialization) {
      _specialization = specialization;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void addCertification(ProfessionalDocument document) {
    final alreadyExists = _certifications.any(
      (existing) =>
          existing.name == document.name && existing.path == document.path,
    );
    if (alreadyExists) return;
    _certifications.add(document);
    notifyListeners();
  }

  void removeCertificationAt(int index) {
    if (index < 0 || index >= _certifications.length) return;
    _certifications.removeAt(index);
    notifyListeners();
  }

  void addSupportingDocument(ProfessionalDocument document) {
    final alreadyExists = _supportingDocuments.any(
      (existing) =>
          existing.name == document.name && existing.path == document.path,
    );
    if (alreadyExists) return;
    _supportingDocuments.add(document);
    notifyListeners();
  }

  void removeSupportingDocumentAt(int index) {
    if (index < 0 || index >= _supportingDocuments.length) return;
    _supportingDocuments.removeAt(index);
    notifyListeners();
  }

  void markProfessionalSubmitted() {
    if (_professionalSubmitted) return;
    _professionalSubmitted = true;
    notifyListeners();
  }

  static String formatDateForDisplay(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$month / $day / $year';
  }

  static String formatDateForApi(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$year-$month-$day';
  }

  Map<String, dynamic> toPayload() {
    final normalizedUsername = _username.trim().startsWith('@')
        ? _username.trim().substring(1)
        : _username.trim();
    return {
      'accountType': role?.apiValue,
      'roles': _roles.map((r) => r.apiValue).toList(),
      'firstName': _firstName.trim(),
      'lastName': _lastName.trim(),
      'username': normalizedUsername,
      'email': _email.trim(),
      'mobileNumber': _mobileNumber.trim(),
      'dateOfBirth':
          _dateOfBirth != null ? formatDateForApi(_dateOfBirth!) : null,
      'gender': _gender,
      'password': _password,
      'acceptedTerms': _acceptedTerms,
      if (hasFitterRole) ...{
        'professionalDisplayName': _professionalDisplayName.trim(),
        'shopOrBusinessName': _shopOrBusinessName.trim(),
        'businessAddress': _businessAddress.trim(),
        'yearsOfExperience': _yearsOfExperience,
        'specialization': _specialization,
        'certifications': _certifications.map((c) => c.toJson()).toList(),
        'supportingDocuments':
            _supportingDocuments.map((d) => d.toJson()).toList(),
        'professionalSubmitted': _professionalSubmitted,
      },
    };
  }
}
