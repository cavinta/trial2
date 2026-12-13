/// Strongly-typed container for OCR-extracted information from an ID.
/// Fields are nullable — a null value means the field could not be
/// reliably identified and the existing form value must be preserved.
class ExtractedIdData {
  final String? firstName;
  final String? lastName;
  final DateTime? dateOfBirth;
  final String? gender;
  final String? rawText;
  final bool wasSuccessful;
  final String? errorMessage;

  const ExtractedIdData({
    this.firstName,
    this.lastName,
    this.dateOfBirth,
    this.gender,
    this.rawText,
    this.wasSuccessful = true,
    this.errorMessage,
  });

  /// Returns true only if at least one field was confidently extracted.
  bool get hasAnyField =>
      firstName != null ||
      lastName != null ||
      dateOfBirth != null ||
      gender != null;

  factory ExtractedIdData.failure(String message) {
    return ExtractedIdData(
      wasSuccessful: false,
      errorMessage: message,
    );
  }

  @override
  String toString() =>
      'ExtractedIdData(firstName: $firstName, lastName: $lastName, '
      'dob: $dateOfBirth, gender: $gender, success: $wasSuccessful)';
}
