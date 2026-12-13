import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/extracted_id_data.dart';
import '../models/id_document_type.dart';

class OcrService {
  OcrService._();

  static final OcrService instance = OcrService._();

  final _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  /// Dispose when the app no longer needs OCR (e.g. on widget dispose).
  Future<void> dispose() => _textRecognizer.close();

  /// Processes [imageFile] using ML Kit on-device OCR, then automatically
  /// recognizes supported ID types (UMID, PRC, Postal, Voter's, TIN) or uses
  /// [idType] if explicitly supplied.
  ///
  /// Returns [ExtractedIdData] with confidently identified fields.
  /// Fields that cannot be reliably identified are null — the caller
  /// must NOT overwrite existing form values with null.
  Future<ExtractedIdData> processId({
    required File imageFile,
    IdDocumentType? idType,
  }) async {
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final recognizedText = await _textRecognizer.processImage(inputImage);
      final raw = recognizedText.text;

      if (raw.trim().isEmpty) {
        return ExtractedIdData.failure(
          'No text could be detected on the document. '
          'Make sure all four corners are visible and the image is sharp.',
        );
      }

      return extractFieldsFromText(raw, idType: idType);
    } on FileSystemException catch (e) {
      return ExtractedIdData.failure(
        'Could not read the document image: ${e.message}',
      );
    } catch (e) {
      return ExtractedIdData.failure(
        'OCR processing failed. Please try again with a clearer image.',
      );
    }
  }

  /// Extracts confidently identifiable personal details from recognized [raw]
  /// OCR text. Automatically detects supported ID formats when [idType] is null.
  ExtractedIdData extractFieldsFromText(
    String raw, {
    IdDocumentType? idType,
  }) {
    if (idType != null) {
      return _extractFields(raw, idType);
    }
    return _extractFieldsAuto(raw);
  }

  /// Attempts to identify which supported Philippine ID produced [raw].
  IdDocumentType? detectIdType(String raw) {
    final upper = raw.toUpperCase();

    if (upper.contains('UNIFIED MULTI-PURPOSE') ||
        RegExp(r'\bUMID\b').hasMatch(upper) ||
        upper.contains('COMMON REFERENCE NUMBER') ||
        RegExp(r'\bCRN\b').hasMatch(upper) ||
        RegExp(r'\bSSS\b').hasMatch(upper) ||
        RegExp(r'\bGSIS\b').hasMatch(upper) ||
        upper.contains('APELYIDO') ||
        upper.contains('PETSA NG KAPANGANAKAN')) {
      return IdDocumentType.umid;
    }

    if (upper.contains('PROFESSIONAL REGULATION') ||
        RegExp(r'\bPRC\b').hasMatch(upper) ||
        upper.contains('DATE OF REGISTRATION')) {
      return IdDocumentType.prc;
    }

    if (upper.contains('POSTAL') ||
        upper.contains('PHLPOST') ||
        upper.contains('PHILPOST')) {
      return IdDocumentType.postal;
    }

    if (upper.contains('COMMISSION ON ELECTIONS') ||
        upper.contains('COMELEC') ||
        upper.contains('VOTER') ||
        upper.contains('PRECINCT')) {
      return IdDocumentType.voters;
    }

    if (upper.contains('BUREAU OF INTERNAL REVENUE') ||
        upper.contains('INTERNAL REVENUE') ||
        RegExp(r'\bBIR\b').hasMatch(upper) ||
        RegExp(r'\bTIN\b').hasMatch(upper) ||
        RegExp(r'\b\d{3}-\d{3}-\d{3}\b').hasMatch(upper)) {
      return IdDocumentType.tin;
    }

    return null;
  }

  // ─── Field extraction ───────────────────────────────────────────────────────

  ExtractedIdData _extractFieldsAuto(String raw) {
    final detected = detectIdType(raw);
    if (detected != null) {
      return _extractFields(raw, detected);
    }

    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final upper = raw.toUpperCase();
    if (upper.contains('SURNAME') ||
        upper.contains('FIRST NAME') ||
        upper.contains('GIVEN NAME')) {
      return _extractUmid(lines, raw);
    }

    final candidates = [
      _extractUmid(lines, raw),
      _extractVoters(lines, raw),
      _extractPostal(lines, raw),
    ];

    ExtractedIdData best = candidates.first;
    var bestScore = _confidenceScore(best);
    for (final candidate in candidates.skip(1)) {
      final score = _confidenceScore(candidate);
      if (score > bestScore) {
        best = candidate;
        bestScore = score;
      }
    }
    return best;
  }

  int _confidenceScore(ExtractedIdData data) {
    var score = 0;
    if (data.firstName != null && data.firstName!.isNotEmpty) score += 2;
    if (data.lastName != null && data.lastName!.isNotEmpty) score += 2;
    if (data.dateOfBirth != null) score += 2;
    if (data.gender != null && data.gender!.isNotEmpty) score += 1;
    return score;
  }

  ExtractedIdData _extractFields(String raw, IdDocumentType idType) {
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    return switch (idType) {
      IdDocumentType.umid => _extractUmid(lines, raw),
      IdDocumentType.prc => _extractPrc(lines, raw),
      IdDocumentType.postal => _extractPostal(lines, raw),
      IdDocumentType.voters => _extractVoters(lines, raw),
      IdDocumentType.tin => _extractTin(lines, raw),
    };
  }

  /// UMID: "SURNAME", "FIRST NAME", "MIDDLE NAME", "DATE OF BIRTH", "SEX"
  ExtractedIdData _extractUmid(List<String> lines, String raw) {
    String? lastName;
    String? firstName;
    DateTime? dob;
    String? gender;

    for (int i = 0; i < lines.length; i++) {
      final upper = lines[i].toUpperCase();

      if (_matchesLabel(upper, ['SURNAME', 'LAST NAME', 'APELYIDO'])) {
        lastName = _valueAfterLabel(lines, i);
      }
      if (_matchesLabel(upper,
          ['FIRST NAME', 'GIVEN NAME', 'PANGALAN', 'GIVEN NAMES'])) {
        firstName = _valueAfterLabel(lines, i);
      }
      if (_matchesLabel(upper, ['DATE OF BIRTH', 'BIRTHDATE', 'PETSA NG KAPANGANAKAN'])) {
        dob = _parseDateLine(_valueAfterLabel(lines, i) ?? lines[i]);
      }
      if (_matchesLabel(upper, ['SEX', 'GENDER', 'KASARIAN'])) {
        gender = _parseGender(_valueAfterLabel(lines, i) ?? lines[i]);
      }
    }

    // Fallback: scan for inline label patterns like "SURNAME: DELA CRUZ"
    lastName ??= _extractInline(raw, ['SURNAME:', 'LAST NAME:']);
    firstName ??= _extractInline(raw, ['FIRST NAME:', 'GIVEN NAME:']);
    dob ??= _extractDateAnywhere(raw);
    gender ??= _extractGenderAnywhere(raw);

    return ExtractedIdData(
      firstName: _cleanName(firstName),
      lastName: _cleanName(lastName),
      dateOfBirth: dob,
      gender: gender,
      rawText: raw,
    );
  }

  /// PRC: Names appear on first prominent lines after the PRC header
  ExtractedIdData _extractPrc(List<String> lines, String raw) {
    String? firstName;
    String? lastName;
    DateTime? dob;

    // Skip header lines (PRC, REPUBLIC OF THE PHILIPPINES, etc.)
    final nameLines = lines
        .where((l) =>
            !l.toUpperCase().contains('PROFESSIONAL') &&
            !l.toUpperCase().contains('COMMISSION') &&
            !l.toUpperCase().contains('REPUBLIC') &&
            !l.toUpperCase().contains('PHILIPPINES') &&
            !l.toUpperCase().contains('REGISTRATION') &&
            l.length > 3 &&
            !RegExp(r'^\d').hasMatch(l))
        .toList();

    if (nameLines.isNotEmpty) {
      // PRC cards typically show "FIRST NAME MIDDLE LAST" on one or two lines
      final fullName = nameLines.first;
      final parts = fullName.trim().split(RegExp(r'\s+'));
      if (parts.length >= 2) {
        firstName = _cleanName(parts.first);
        lastName = _cleanName(parts.last);
      }
    }

    for (int i = 0; i < lines.length; i++) {
      final upper = lines[i].toUpperCase();
      if (_matchesLabel(upper, ['DATE OF BIRTH', 'BIRTHDATE', 'DATE OF REGISTRATION'])) {
        dob = _parseDateLine(_valueAfterLabel(lines, i) ?? '');
      }
    }

    dob ??= _extractDateAnywhere(raw);

    return ExtractedIdData(
      firstName: firstName,
      lastName: lastName,
      dateOfBirth: dob,
      rawText: raw,
    );
  }

  /// Postal ID: "NAME:", "BIRTHDATE:" labels
  ExtractedIdData _extractPostal(List<String> lines, String raw) {
    String? firstName;
    String? lastName;
    DateTime? dob;
    String? gender;

    for (int i = 0; i < lines.length; i++) {
      final upper = lines[i].toUpperCase();
      if (_matchesLabel(upper, ['NAME', 'PANGALAN'])) {
        final nameLine = _valueAfterLabel(lines, i) ?? '';
        final parts = nameLine.trim().split(RegExp(r'\s+'));
        if (parts.length >= 2) {
          firstName = _cleanName(parts.first);
          lastName = _cleanName(parts.last);
        }
      }
      if (_matchesLabel(upper, ['BIRTHDATE', 'DATE OF BIRTH', 'DATE OF BIRTHDAY'])) {
        dob = _parseDateLine(_valueAfterLabel(lines, i) ?? lines[i]);
      }
      if (_matchesLabel(upper, ['SEX', 'GENDER'])) {
        gender = _parseGender(_valueAfterLabel(lines, i) ?? lines[i]);
      }
    }

    if (firstName == null && lastName == null) {
      final inlineName = _extractInline(raw, ['NAME:']);
      if (inlineName != null) {
        final parts = inlineName.trim().split(RegExp(r'\s+'));
        if (parts.length >= 2) {
          firstName = _cleanName(parts.first);
          lastName = _cleanName(parts.last);
        }
      }
    }
    dob ??= _extractDateAnywhere(raw);
    gender ??= _extractGenderAnywhere(raw);

    return ExtractedIdData(
      firstName: firstName,
      lastName: lastName,
      dateOfBirth: dob,
      gender: gender,
      rawText: raw,
    );
  }

  /// Voter's ID: COMELEC layout — "LASTNAME, FIRSTNAME MI", "SEX", "DATE OF BIRTH"
  ExtractedIdData _extractVoters(List<String> lines, String raw) {
    String? firstName;
    String? lastName;
    DateTime? dob;
    String? gender;

    for (int i = 0; i < lines.length; i++) {
      final upper = lines[i].toUpperCase();

      if (_matchesLabel(upper, ['NAME', 'PANGALAN', 'VOTER'])) {
        final nameLine = _valueAfterLabel(lines, i) ?? '';
        // Voter ID format: "DELA CRUZ, JUAN P"
        if (nameLine.contains(',')) {
          final parts = nameLine.split(',');
          lastName = _cleanName(parts[0]);
          final givenParts = parts[1].trim().split(RegExp(r'\s+'));
          firstName = givenParts.isNotEmpty ? _cleanName(givenParts.first) : null;
        }
      }
      if (_matchesLabel(upper, ['SEX', 'GENDER', 'KASARIAN'])) {
        gender = _parseGender(_valueAfterLabel(lines, i) ?? lines[i]);
      }
      if (_matchesLabel(upper, ['DATE OF BIRTH', 'BIRTHDATE', 'BIRTH DATE'])) {
        dob = _parseDateLine(_valueAfterLabel(lines, i) ?? lines[i]);
      }
    }

    dob ??= _extractDateAnywhere(raw);
    gender ??= _extractGenderAnywhere(raw);

    return ExtractedIdData(
      firstName: firstName,
      lastName: lastName,
      dateOfBirth: dob,
      gender: gender,
      rawText: raw,
    );
  }

  /// TIN ID: BIR layout — name on prominent lines after header
  ExtractedIdData _extractTin(List<String> lines, String raw) {
    String? firstName;
    String? lastName;
    DateTime? dob;

    // Skip BIR / government header lines
    final nameLines = lines
        .where((l) =>
            !l.toUpperCase().contains('BUREAU') &&
            !l.toUpperCase().contains('INTERNAL REVENUE') &&
            !l.toUpperCase().contains('BIR') &&
            !l.toUpperCase().contains('REPUBLIC') &&
            !l.toUpperCase().contains('PHILIPPINES') &&
            !l.toUpperCase().contains('TIN') &&
            !RegExp(r'^\d{3}-\d{3}').hasMatch(l) &&
            l.length > 3)
        .toList();

    if (nameLines.isNotEmpty) {
      final fullName = nameLines.first;
      if (fullName.contains(',')) {
        final parts = fullName.split(',');
        lastName = _cleanName(parts[0]);
        final givenParts = parts[1].trim().split(RegExp(r'\s+'));
        firstName = givenParts.isNotEmpty ? _cleanName(givenParts.first) : null;
      } else {
        final parts = fullName.trim().split(RegExp(r'\s+'));
        if (parts.length >= 2) {
          firstName = _cleanName(parts.first);
          lastName = _cleanName(parts.last);
        }
      }
    }

    for (int i = 0; i < lines.length; i++) {
      final upper = lines[i].toUpperCase();
      if (_matchesLabel(upper, ['DATE OF BIRTH', 'BIRTHDATE'])) {
        dob = _parseDateLine(_valueAfterLabel(lines, i) ?? '');
      }
    }

    dob ??= _extractDateAnywhere(raw);

    return ExtractedIdData(
      firstName: firstName,
      lastName: lastName,
      dateOfBirth: dob,
      rawText: raw,
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  bool _matchesLabel(String upper, List<String> labels) {
    return labels.any((l) => upper.startsWith(l) || upper == l || upper.contains(l));
  }

  /// Returns the value from the NEXT non-empty line after [index],
  /// or the portion after the colon on the same line.
  String? _valueAfterLabel(List<String> lines, int index) {
    final current = lines[index];
    // Inline colon: "SURNAME: DELA CRUZ"
    final colonIdx = current.indexOf(':');
    if (colonIdx >= 0 && colonIdx < current.length - 1) {
      final val = current.substring(colonIdx + 1).trim();
      if (val.isNotEmpty) return val;
    }
    // Next line
    if (index + 1 < lines.length) {
      return lines[index + 1].trim();
    }
    return null;
  }

  String? _extractInline(String raw, List<String> prefixes) {
    for (final prefix in prefixes) {
      final pattern = RegExp(
        '${RegExp.escape(prefix)}\\s*(.+)',
        caseSensitive: false,
      );
      final match = pattern.firstMatch(raw);
      if (match != null) {
        return match.group(1)?.trim();
      }
    }
    return null;
  }

  /// Attempts to parse a date string using common Philippine ID date formats.
  DateTime? _parseDateLine(String text) {
    // Formats seen on IDs: "15 JUN 1997", "15/06/1997", "JUN 15, 1997",
    // "1997-06-15", "June 15, 1997", "15-06-1997"
    final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');

    // ISO 8601 / YYYY/MM/DD (used on UMID cards)
    final iso = RegExp(r'(\d{4})[\/\-](\d{2})[\/\-](\d{2})').firstMatch(cleaned);
    if (iso != null) {
      return _tryDate(
        int.tryParse(iso.group(1)!),
        int.tryParse(iso.group(2)!),
        int.tryParse(iso.group(3)!),
      );
    }

    // DD/MM/YYYY or MM/DD/YYYY
    final slashDmy = RegExp(r'(\d{1,2})/(\d{1,2})/(\d{4})').firstMatch(cleaned);
    if (slashDmy != null) {
      final a = int.tryParse(slashDmy.group(1)!);
      final b = int.tryParse(slashDmy.group(2)!);
      final y = int.tryParse(slashDmy.group(3)!);
      // Try DD/MM first (PH convention); fall back to MM/DD
      final d1 = _tryDate(y, b, a);
      if (d1 != null) return d1;
      return _tryDate(y, a, b);
    }

    // "15 JUN 1997" or "JUN 15 1997" or "June 15, 1997"
    final monthNames = {
      'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4,
      'MAY': 5, 'JUN': 6, 'JUL': 7, 'AUG': 8,
      'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12,
    };

    final wordDate = RegExp(
      r'(\d{1,2})\s+([A-Za-z]{3,9}),?\s+(\d{4})|([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(\d{4})',
    ).firstMatch(cleaned);

    if (wordDate != null) {
      if (wordDate.group(1) != null) {
        final d = int.tryParse(wordDate.group(1)!);
        final mStr = wordDate.group(2)!.toUpperCase().substring(0, 3);
        final y = int.tryParse(wordDate.group(3)!);
        return _tryDate(y, monthNames[mStr], d);
      } else {
        final mStr = wordDate.group(4)!.toUpperCase().substring(0, 3);
        final d = int.tryParse(wordDate.group(5)!);
        final y = int.tryParse(wordDate.group(6)!);
        return _tryDate(y, monthNames[mStr], d);
      }
    }

    // "DD-MM-YYYY"
    final dashDmy = RegExp(r'(\d{1,2})-(\d{1,2})-(\d{4})').firstMatch(cleaned);
    if (dashDmy != null) {
      final a = int.tryParse(dashDmy.group(1)!);
      final b = int.tryParse(dashDmy.group(2)!);
      final y = int.tryParse(dashDmy.group(3)!);
      return _tryDate(y, b, a) ?? _tryDate(y, a, b);
    }

    return null;
  }

  DateTime? _extractDateAnywhere(String raw) {
    // Find any date-like pattern in the raw text
    final datePattern = RegExp(
      r'\b(\d{1,2})\s+([A-Za-z]{3,9}),?\s+(\d{4})\b|'
      r'\b(\d{4})[\/\-](\d{2})[\/\-](\d{2})\b|'
      r'\b(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})\b',
    );
    for (final match in datePattern.allMatches(raw)) {
      final d = _parseDateLine(match.group(0)!);
      if (d != null && d.year >= 1920 && d.year <= DateTime.now().year - 1) {
        return d;
      }
    }
    return null;
  }

  String? _parseGender(String text) {
    final upper = text.toUpperCase().trim();
    final hasFemale = RegExp(r'\bFEMALE\b|\bBABAE\b').hasMatch(upper);
    final hasMale = RegExp(r'\bMALE\b|\bLALAKI\b').hasMatch(upper);
    if (hasFemale && !hasMale) return 'Woman';
    if (hasMale && !hasFemale) return 'Man';
    if (!hasFemale && !hasMale) {
      if (upper == 'M' || RegExp(r'^M(?:\b|\s|/)').hasMatch(upper)) {
        return 'Man';
      }
      if (upper == 'F' || RegExp(r'^F(?:\b|\s|/)').hasMatch(upper)) {
        return 'Woman';
      }
    }
    return null;
  }

  String? _extractGenderAnywhere(String raw) {
    final upper = raw.toUpperCase();
    final hasFemale = RegExp(r'\bFEMALE\b|\bBABAE\b').hasMatch(upper);
    final hasMale = RegExp(r'\bMALE\b|\bLALAKI\b').hasMatch(upper);
    if (hasFemale && !hasMale) return 'Woman';
    if (hasMale && !hasFemale) return 'Man';
    return null;
  }

  String? _cleanName(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final cleaned = raw
        .replaceAll(RegExp(r'[^a-zA-Z\s\-\.]'), '')
        .trim();
    if (cleaned.length < 2) return null;
    final upper = cleaned.toUpperCase().trim();
    const blockedLabels = {
      'NAME',
      'SURNAME',
      'FIRST NAME',
      'LAST NAME',
      'MIDDLE NAME',
      'GIVEN NAME',
      'GIVEN NAMES',
      'GENDER',
      'SEX',
      'ADDRESS',
      'BIRTHDATE',
      'DATE OF BIRTH',
      'BIRTH DATE',
      'PLACE OF BIRTH',
      'NATIONALITY',
      'FILIPINO',
      'PROFESSION',
      'REPUBLIC OF THE PHILIPPINES',
      'PHILIPPINES',
      'CIVIL STATUS',
      'MARITAL STATUS',
      'SINGLE',
      'MARRIED',
      'MALE',
      'FEMALE',
      'SAMPLE',
      'RIDEWISE',
      'VALID UNTIL',
      'DATE ISSUED',
      'DOCUMENT NO',
      'SIGNATURE',
      'ID',
      'NO',
      'NA',
    };
    if (blockedLabels.contains(upper)) {
      return null;
    }
    return _toTitleCase(cleaned);
  }

  String _toTitleCase(String s) {
    return s
        .split(' ')
        .map((w) => w.isEmpty
            ? w
            : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  DateTime? _tryDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (year < 1920 || year > DateTime.now().year) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    try {
      final d = DateTime(year, month, day);
      if (d.isAfter(DateTime.now())) return null;
      return d;
    } catch (_) {
      return null;
    }
  }
}
