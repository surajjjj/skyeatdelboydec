import '../models/pan_card_data.dart';
import '../models/pan_validator.dart';

class PanExtractor {
  static PanCardData extractPanData(String ocrText) {
    final lines = ocrText.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    String panNumber = '';
    String fullName = '';
    String fatherName = '';
    String dob = '';

    for (int i = 0; i < lines.length; i++) {
      String currentLine = lines[i].toLowerCase();

      if (panNumber.isEmpty) {
        final extractedPan = PanValidator.extractPanNumber(lines[i]);
        if (extractedPan != null) panNumber = extractedPan;
      }

      if (dob.isEmpty) {
        final dobMatch = RegExp(r'\b\d{2}[/.-]\d{2}[/.-]\d{4}\b').firstMatch(lines[i]);
        if (dobMatch != null) dob = dobMatch.group(0)!.replaceAll('.', '/').replaceAll('-', '/');
      }

      if (currentLine.contains('name') && !currentLine.contains('father') && !currentLine.contains('fath')) {
        if (currentLine.contains(':')) {
          String potentialName = lines[i].split(':').last.trim();
          if (potentialName.length > 2) fullName = potentialName;
        }
        if (fullName.isEmpty && i + 1 < lines.length) {
          String nextLine = lines[i + 1];
          if (!nextLine.toLowerCase().contains('father') && !nextLine.toLowerCase().contains('birth')) {
            fullName = nextLine;
          }
        }
      }

      if (currentLine.contains('father') || currentLine.contains('fath')) {
        if (currentLine.contains(':')) {
          String potentialName = lines[i].split(':').last.trim();
          if (potentialName.length > 2) fatherName = potentialName;
        }
        if (fatherName.isEmpty && i + 1 < lines.length) {
          String nextLine = lines[i + 1];
          if (!nextLine.toLowerCase().contains('birth') && !nextLine.toLowerCase().contains('date')) {
            fatherName = nextLine;
          }
        }
      }
    }

    // ==========================================
    // AUTO-DETECT GENDER FROM NAME
    // ==========================================
    String detectedGender = _guessGenderFromName(fullName);

    return PanValidator.validatePanData(
      panNumber: panNumber,
      fullName: fullName,
      fatherName: fatherName,
      dob: dob,
      gender: detectedGender, // Pass the detected gender
      rawText: ocrText,
    );
  }

  /// Algorithm to guess Indian gender based on First Name
  static String _guessGenderFromName(String fullName) {
    if (fullName.isEmpty) return 'Not Specified';

    final lowerName = fullName.toLowerCase().trim();

    // 1. Check explicit titles if OCR accidentally picked them up
    if (lowerName.startsWith('shri ') || lowerName.startsWith('mr.')) return 'Male';
    if (lowerName.startsWith('smt ') || lowerName.startsWith('mrs.') || lowerName.startsWith('kumari')) return 'Female';

    // 2. Analyze the first name
    final firstName = lowerName.split(' ').first;
    if (firstName.isEmpty) return 'Not Specified';

    // Common male Indian names that end in female-sounding vowels
    final maleExceptions = ['aditya', 'shiva', 'krishna', 'surya', 'arya', 'ravi', 'hari', 'rishi'];
    if (maleExceptions.contains(firstName)) {
      return 'Male';
    }

    // General rule: Female names often end in a, i, ee, ya, vi
    if (firstName.endsWith('a') || firstName.endsWith('i') || firstName.endsWith('ee') || firstName.endsWith('ya') || firstName.endsWith('vi')) {
      return 'Female';
    }

    // Default assumption for consonant endings (Rahul, Rohan, Dilip, etc.)
    return 'Male';
  }
}