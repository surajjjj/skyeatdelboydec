/// Model class representing PAN card data extracted from OCR
class PanCardData {
  final String panNumber;
  final String fullName;
  final String fatherName;
  final String dob;
  final String gender; // ADDED THIS
  final bool isValid;
  final String? rawText;

  const PanCardData({
    required this.panNumber,
    required this.fullName,
    required this.fatherName,
    required this.dob,
    required this.gender, // ADDED THIS
    required this.isValid,
    this.rawText,
  });

  factory PanCardData.empty() {
    return const PanCardData(
      panNumber: '',
      fullName: '',
      fatherName: '',
      dob: '',
      gender: 'Not Specified', // ADDED THIS
      isValid: false,
    );
  }

  PanCardData copyWith({
    String? panNumber,
    String? fullName,
    String? fatherName,
    String? dob,
    String? gender, // ADDED THIS
    bool? isValid,
    String? rawText,
  }) {
    return PanCardData(
      panNumber: panNumber ?? this.panNumber,
      fullName: fullName ?? this.fullName,
      fatherName: fatherName ?? this.fatherName,
      dob: dob ?? this.dob,
      gender: gender ?? this.gender, // ADDED THIS
      isValid: isValid ?? this.isValid,
      rawText: rawText ?? this.rawText,
    );
  }
}