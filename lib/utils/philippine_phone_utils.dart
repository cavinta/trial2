import 'package:flutter/services.dart';

/// Utilities for formatting, validating, and normalizing Philippine mobile
/// numbers in national format (`09XX XXX XXXX` display / `09XXXXXXXXX` storage).
class PhilippinePhoneUtils {
  PhilippinePhoneUtils._();

  static const int requiredLength = 11;
  static const String requiredPrefix = '09';
  static const String displayFormatPattern = '09XX XXX XXXX';
  static const String exampleDisplayNumber = '0917 123 4567';

  static final RegExp _nonDigitsRegex = RegExp(r'\D');
  static final RegExp _digitsAndSpacesOnlyRegex = RegExp(r'^[\d\s]+$');
  static final RegExp _validStoredRegex = RegExp(r'^09\d{9}$');

  /// Extracts numeric digits (`0`–`9`) from [input], stripping any spaces or
  /// non-numeric characters. Never prepends `+63`.
  static String extractDigits(String input) {
    return input.replaceAll(_nonDigitsRegex, '');
  }

  /// Normalizes [input] for storage as a digit-only string without spaces,
  /// capped at 11 digits (e.g., `'0917 123 4567'` -> `'09171234567'`).
  static String normalizeForStorage(String input) {
    final digits = extractDigits(input);
    if (digits.length > requiredLength) {
      return digits.substring(0, requiredLength);
    }
    return digits;
  }

  /// Formats [input] into `09XX XXX XXXX` for display, capped at 11 digits.
  static String formatForDisplay(String input) {
    final digits = normalizeForStorage(input);
    if (digits.length <= 4) {
      return digits;
    }
    if (digits.length <= 7) {
      return '${digits.substring(0, 4)} ${digits.substring(4)}';
    }
    return '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
  }

  /// Returns `true` when [input] is a valid Philippine national mobile number
  /// (`09XXXXXXXXX`, optionally formatted as `09XX XXX XXXX`).
  static bool isValid(String? input) => validate(input) == null;

  /// Validates [input] and returns a user-facing error message when invalid,
  /// or `null` when valid.
  static String? validate(String? input) {
    final trimmed = input?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Mobile number is required';
    }

    if (!_digitsAndSpacesOnlyRegex.hasMatch(trimmed)) {
      return 'Enter a valid Philippine mobile number (09XX XXX XXXX)';
    }

    final digits = extractDigits(trimmed);
    if (digits.isEmpty) {
      return 'Mobile number is required';
    }

    if ((digits.length == 1 && digits != '0') ||
        (digits.length >= 2 && !digits.startsWith(requiredPrefix))) {
      return 'Mobile number must start with 09';
    }

    if (digits.length != requiredLength) {
      return 'Mobile number must be 11 digits (09XX XXX XXXX)';
    }

    if (!_validStoredRegex.hasMatch(digits)) {
      return 'Enter a valid Philippine mobile number (09XX XXX XXXX)';
    }

    return null;
  }
}

/// Formats mobile number input as `09XX XXX XXXX` while keeping numeric digits
/// only, limiting to 11 digits, and preserving cursor position across typing,
/// pasting, mid-string editing, and backspacing.
class PhilippineMobileNumberFormatter extends TextInputFormatter {
  const PhilippineMobileNumberFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final oldDigits = PhilippinePhoneUtils.extractDigits(oldValue.text);
    var newDigits = PhilippinePhoneUtils.extractDigits(newValue.text);

    // Prevent typing past the 11-digit limit from shifting/dropping trailing
    // digits when the user inserts into an already-full field.
    if (oldDigits.length >= PhilippinePhoneUtils.requiredLength &&
        oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        newDigits.length > oldDigits.length) {
      return oldValue;
    }

    final selectionEnd = newValue.selection.isValid
        ? newValue.selection.end.clamp(0, newValue.text.length)
        : newValue.text.length;

    var digitsBeforeCursor = _countDigitsBefore(newValue.text, selectionEnd);

    // Handle backspacing right after an auto-inserted space: remove the digit
    // immediately preceding that space so backspace never feels stuck.
    if (oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        newValue.text.length == oldValue.text.length - 1 &&
        newValue.selection.baseOffset == oldValue.selection.baseOffset - 1) {
      final deletedIndex = newValue.selection.baseOffset;
      if (deletedIndex >= 1 &&
          deletedIndex < oldValue.text.length &&
          oldValue.text[deletedIndex] == ' ' &&
          digitsBeforeCursor > 0 &&
          digitsBeforeCursor <= newDigits.length) {
        final removeDigitIndex = digitsBeforeCursor - 1;
        newDigits = newDigits.substring(0, removeDigitIndex) +
            newDigits.substring(removeDigitIndex + 1);
        digitsBeforeCursor--;
      }
    }

    if (newDigits.length > PhilippinePhoneUtils.requiredLength) {
      newDigits = newDigits.substring(0, PhilippinePhoneUtils.requiredLength);
    }

    final formatted = PhilippinePhoneUtils.formatForDisplay(newDigits);
    final clampedDigitsBefore = digitsBeforeCursor.clamp(0, newDigits.length);
    final targetOffset = _cursorOffsetForDigitCount(
      formatted,
      clampedDigitsBefore,
    );

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: targetOffset),
      composing: TextRange.empty,
    );
  }

  static int _countDigitsBefore(String text, int endOffset) {
    var count = 0;
    for (var i = 0; i < endOffset; i++) {
      final code = text.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        count++;
      }
    }
    return count;
  }

  static int _cursorOffsetForDigitCount(String formatted, int digitCount) {
    if (digitCount <= 0) return 0;
    var seen = 0;
    for (var i = 0; i < formatted.length; i++) {
      final code = formatted.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        seen++;
        if (seen == digitCount) {
          return i + 1;
        }
      }
    }
    return formatted.length;
  }
}
