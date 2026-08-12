import '../models/pan_card_data.dart';

/// Utility class for PAN card validation
class PanValidator {
  /// Strict regex for validating a clean string
  static final RegExp _panExactRegex = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$');

  /// Loose regex for extracting the PAN from a messy OCR text block (Removed ^ and $)
  static final RegExp _panSearchRegex = RegExp(r'[A-Z]{5}[0-9]{4}[A-Z]{1}');

  /// Regex for date format DD/MM/YYYY
  static final RegExp _dateRegex = RegExp(r'^\d{2}/\d{2}/\d{4}$');

  /// Validate PAN number format
  static bool isValidPanNumber(String panNumber) {
    if (panNumber.isEmpty) return false;
    // Remove any spaces or special characters
    final cleaned = panNumber.replaceAll(RegExp(r'[\s\-_]'), '');
    return _panExactRegex.hasMatch(cleaned.toUpperCase());
  }

  /// Validate date of birth format
  static bool isValidDob(String dob) {
    if (dob.isEmpty) return false;
    return _dateRegex.hasMatch(dob);
  }

  /// Validate name (should not be empty and should have at least 2 characters)
  static bool isValidName(String name) {
    if (name.isEmpty) return false;
    return name.trim().length >= 2;
  }

  /// Validate father's name
  static bool isValidFatherName(String fatherName) {
    return isValidName(fatherName);
  }

  /// Validate complete PAN card data
  static PanCardData validatePanData({
    required String panNumber,
    required String fullName,
    required String fatherName,
    required String dob,
    String gender = 'Not Specified', // ADDED THIS
    String? rawText,
  }) {
    // Rely primarily on the PAN Number detection to pass the screen
    final isValid = isValidPanNumber(panNumber);

    return PanCardData(
      panNumber: panNumber.toUpperCase().trim(),
      fullName: fullName.trim(),
      fatherName: fatherName.trim(),
      dob: dob.trim(),
      gender: gender, // ADDED THIS
      isValid: isValid,
      rawText: rawText,
    );
  }

  /// Format PAN number for display
  static String formatPanNumber(String panNumber) {
    final cleaned = panNumber.replaceAll(RegExp(r'[\s\-_]'), '').toUpperCase();
    if (cleaned.length != 10) return panNumber;

    // Format as: ABCDE1234F
    return '${cleaned.substring(0, 5)}${cleaned.substring(5, 9)}${cleaned.substring(9)}';
  }

  /// Extract PAN number from text using the search regex
  static String? extractPanNumber(String text) {
    // UPDATED: Using the loose search regex to find the PAN anywhere in the text
    final matches = _panSearchRegex.allMatches(text.toUpperCase());
    if (matches.isNotEmpty) {
      return matches.first.group(0);
    }
    return null;
  }
}