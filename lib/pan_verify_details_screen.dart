import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/pan_scanner/pan_scanner_screen.dart';
import 'package:tryeatdelivery/selfie/screens/selfie_camera_screen.dart';
import 'package:tryeatdelivery/store_selection_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/pan_card_data.dart';
import 'constants/pref_keys.dart';
import 'more_options_sheet.dar.dart';

class PanVerifyDetailsScreen extends StatefulWidget {
  final PanCardData panData;
  final File imageFile;
  final VoidCallback onRetake;
  final Function(PanCardData) onNext;

  const PanVerifyDetailsScreen({
    super.key,
    required this.panData,
    required this.imageFile,
    required this.onRetake,
    required this.onNext,
  });

  @override
  State<PanVerifyDetailsScreen> createState() => _PanVerifyDetailsScreenState();
}

class _PanVerifyDetailsScreenState extends State<PanVerifyDetailsScreen> {
  late PanCardData _panData;
  final TextEditingController _panController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _fatherController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _genderController = TextEditingController();

  bool _isEditing = false;

  // Translation variables
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _translationsLoaded = false;

  // Fallback translations for ALL 8 languages - SHORTENED VERSION
  final Map<String, Map<String, String>> _fallbackTranslations = {
    'en': {
      'verify_pan_details': 'Verify PAN Details',
      'retake': 'Retake',
      'continue': 'Continue',
      'pan_card_verified': 'PAN Card Verified',
      'please_verify_details': 'Please verify details',
      'edit': 'Edit',
      'save': 'Save',
      'pan_number': 'PAN Number',
      'full_name': 'Full Name',
      'fathers_name': "Father's Name",
      'date_of_birth': 'Date of Birth',
      'gender': 'Gender',
      'skip_pan_verification': 'Skip PAN verification?',
      'submit_pan_document': 'Submit PAN document to continue onboarding',
      'skip': 'Skip',
      'cancel': 'Cancel',
    },
    'hi': {
      'verify_pan_details': 'पैन विवरण सत्यापित करें',
      'retake': 'पुनः लें',
      'continue': 'जारी रखें',
      'pan_card_verified': 'पैन कार्ड सत्यापित',
      'please_verify_details': 'कृपया विवरण सत्यापित करें',
      'edit': 'संपादित करें',
      'save': 'सहेजें',
      'pan_number': 'पैन नंबर',
      'full_name': 'पूरा नाम',
      'fathers_name': 'पिता का नाम',
      'date_of_birth': 'जन्म तिथि',
      'gender': 'लिंग',
      'skip_pan_verification': 'पैन सत्यापन छोड़ें?',
      'submit_pan_document': 'ऑनबोर्डिंग जारी रखने के लिए पैन दस्तावेज़ जमा करें',
      'skip': 'छोड़ें',
      'cancel': 'रद्द करें',
    },
    'te': {
      'verify_pan_details': 'PAN వివరాలను ధృవీకరించండి',
      'retake': 'మళ్ళీ తీయండి',
      'continue': 'కొనసాగించండి',
      'pan_card_verified': 'PAN కార్డ్ ధృవీకరించబడింది',
      'please_verify_details': 'దయచేసి వివరాలను ధృవీకరించండి',
      'edit': 'సవరించండి',
      'save': 'సేవ్ చేయండి',
      'pan_number': 'PAN నంబర్',
      'full_name': 'పూర్తి పేరు',
      'fathers_name': 'తండ్రి పేరు',
      'date_of_birth': 'పుట్టిన తేదీ',
      'gender': 'లింగం',
      'skip_pan_verification': 'PAN ధృవీకరణను దాటవేయాలా?',
      'submit_pan_document': 'ఆన్బోర్డింగ్ కొనసాగించడానికి PAN డాక్యుమెంట్ను సమర్పించండి',
      'skip': 'దాటవేయండి',
      'cancel': 'రద్దు చేయండి',
    },
    'kn': {
      'verify_pan_details': 'PAN ವಿವರಗಳನ್ನು ಪರಿಶೀಲಿಸಿ',
      'retake': 'ಮರು ತೆಗೆದುಕೊಳ್ಳಿ',
      'continue': 'ಮುಂದುವರಿಸಿ',
      'pan_card_verified': 'PAN ಕಾರ್ಡ್ ಪರಿಶೀಲಿಸಲಾಗಿದೆ',
      'please_verify_details': 'ದಯವಿಟ್ಟು ವಿವರಗಳನ್ನು ಪರಿಶೀಲಿಸಿ',
      'edit': 'ಸಂಪಾದಿಸಿ',
      'save': 'ಉಳಿಸಿ',
      'pan_number': 'PAN ಸಂಖ್ಯೆ',
      'full_name': 'ಪೂರ್ಣ ಹೆಸರು',
      'fathers_name': 'ತಂದೆಯ ಹೆಸರು',
      'date_of_birth': 'ಹುಟ್ಟಿದ ದಿನಾಂಕ',
      'gender': 'ಲಿಂಗ',
      'skip_pan_verification': 'PAN ಪರಿಶೀಲನೆಯನ್ನು ಬಿಟ್ಟುಬಿಡುವುದೇ?',
      'submit_pan_document': 'ಆನ್ಬೋರ್ಡಿಂಗ್ ಮುಂದುವರಿಸಲು PAN ಡಾಕ್ಯುಮೆಂಟ್ ಅನ್ನು ಸಲ್ಲಿಸಿ',
      'skip': 'ಬಿಟ್ಟುಬಿಡಿ',
      'cancel': 'ರದ್ದುಮಾಡಿ',
    },
    'ta': {
      'verify_pan_details': 'PAN விவரங்களை சரிபார்க்கவும்',
      'retake': 'மீண்டும் எடுக்கவும்',
      'continue': 'தொடரவும்',
      'pan_card_verified': 'PAN அட்டை சரிபார்க்கப்பட்டது',
      'please_verify_details': 'தயவுசெய்து விவரங்களை சரிபார்க்கவும்',
      'edit': 'தொகு',
      'save': 'சேமி',
      'pan_number': 'PAN எண்',
      'full_name': 'முழு பெயர்',
      'fathers_name': 'தந்தையின் பெயர்',
      'date_of_birth': 'பிறந்த தேதி',
      'gender': 'பாலினம்',
      'skip_pan_verification': 'PAN சரிபார்ப்பை தவிர்க்கவும்?',
      'submit_pan_document': 'ஆன்போர்டிங்கை தொடர PAN ஆவணத்தை சமர்ப்பிக்கவும்',
      'skip': 'தவிர்க்கவும்',
      'cancel': 'ரத்துசெய்',
    },
    'mr': {
      'verify_pan_details': 'PAN तपशील सत्यापित करा',
      'retake': 'पुन्हा घ्या',
      'continue': 'सुरू ठेवा',
      'pan_card_verified': 'PAN कार्ड सत्यापित',
      'please_verify_details': 'कृपया तपशील सत्यापित करा',
      'edit': 'संपादित करा',
      'save': 'जतन करा',
      'pan_number': 'PAN क्रमांक',
      'full_name': 'पूर्ण नाव',
      'fathers_name': 'वडिलांचे नाव',
      'date_of_birth': 'जन्मतारीख',
      'gender': 'लिंग',
      'skip_pan_verification': 'PAN सत्यापन वगळायचे?',
      'submit_pan_document': 'ऑनबोर्डिंग सुरू ठेवण्यासाठी PAN दस्तऐवज सबमिट करा',
      'skip': 'वगळा',
      'cancel': 'रद्द करा',
    },
    'bn': {
      'verify_pan_details': 'PAN বিবরণ যাচাই করুন',
      'retake': 'পুনরায় নিন',
      'continue': 'চালিয়ে যান',
      'pan_card_verified': 'PAN কার্ড যাচাই করা হয়েছে',
      'please_verify_details': 'অনুগ্রহ করে বিবরণ যাচাই করুন',
      'edit': 'সম্পাদনা করুন',
      'save': 'সংরক্ষণ করুন',
      'pan_number': 'PAN নম্বর',
      'full_name': 'পুরো নাম',
      'fathers_name': 'পিতার নাম',
      'date_of_birth': 'জন্ম তারিখ',
      'gender': 'লিঙ্গ',
      'skip_pan_verification': 'PAN যাচাই বাদ দিতে চান?',
      'submit_pan_document': 'অনবোর্ডিং চালিয়ে যেতে PAN নথি জমা দিন',
      'skip': 'বাদ দিন',
      'cancel': 'বাতিল করুন',
    },
    'ml': {
      'verify_pan_details': 'PAN വിശദാംശങ്ങൾ പരിശോധിക്കുക',
      'retake': 'വീണ്ടും എടുക്കുക',
      'continue': 'തുടരുക',
      'pan_card_verified': 'PAN കാർഡ് പരിശോധിച്ചു',
      'please_verify_details': 'ദയവായി വിശദാംശങ്ങൾ പരിശോധിക്കുക',
      'edit': 'എഡിറ്റ് ചെയ്യുക',
      'save': 'സേവ് ചെയ്യുക',
      'pan_number': 'PAN നമ്പർ',
      'full_name': 'പൂർണ്ണ നാമം',
      'fathers_name': 'പിതാവിന്റെ നാമം',
      'date_of_birth': 'ജനന തീയതി',
      'gender': 'ലിംഗം',
      'skip_pan_verification': 'PAN പരിശോധന ഒഴിവാക്കണോ?',
      'submit_pan_document': 'ഓൺബോർഡിംഗ് തുടരാൻ PAN ഡോക്യുമെന്റ് സമർപ്പിക്കുക',
      'skip': 'ഒഴിവാക്കുക',
      'cancel': 'റദ്ദാക്കുക',
    },
  };

  @override
  void initState() {
    super.initState();
    _panData = widget.panData;
    _panController.text = _panData.panNumber;
    _nameController.text = _panData.fullName;
    _fatherController.text = _panData.fatherName;
    _dobController.text = _panData.dob;
    _genderController.text = _panData.gender;
    _loadTranslations();
  }

  @override
  void dispose() {
    _panController.dispose();
    _nameController.dispose();
    _fatherController.dispose();
    _dobController.dispose();
    _genderController.dispose();
    super.dispose();
  }

  // Load translations from SharedPreferences or use fallback
  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString('selected_language') ?? 'en';
      _currentLanguage = lang;

      final savedTranslations = prefs.getString('translations');

      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            // Check if we have the required keys
            final requiredKeys = [
              'verify_pan_details', 'retake', 'continue', 'pan_card_verified',
              'please_verify_details', 'edit', 'save', 'pan_number', 'full_name',
              'fathers_name', 'date_of_birth', 'gender', 'skip_pan_verification',
              'submit_pan_document', 'skip', 'cancel'
            ];

            bool hasAllKeys = true;
            for (var key in requiredKeys) {
              if (!decoded.containsKey(key)) {
                hasAllKeys = false;
                break;
              }
            }

            if (hasAllKeys) {
              setState(() {
                _translations = Map<String, String>.from(decoded);
                _translationsLoaded = true;
              });
              print('✅ PanVerifyDetails: Loaded translations from SharedPreferences');
              return;
            }
          }
        } catch (e) {
          print('❌ PanVerifyDetails: Parse error: $e');
        }
      }

      // Use fallback translations
      if (_fallbackTranslations.containsKey(_currentLanguage)) {
        setState(() {
          _translations = _fallbackTranslations[_currentLanguage];
          _translationsLoaded = true;
        });
        print('✅ PanVerifyDetails: Using fallback translations for $_currentLanguage');
      } else {
        setState(() {
          _translations = _fallbackTranslations['en'];
          _translationsLoaded = true;
        });
        print('✅ PanVerifyDetails: Using English fallback translations');
      }
    } catch (e) {
      print('❌ PanVerifyDetails: Error loading translations: $e');
      setState(() {
        _translations = _fallbackTranslations['en'];
        _translationsLoaded = true;
      });
    }
  }

  // Helper method to get translated text
  String _translate(String key, String fallback) {
    if (_translations != null && _translations!.containsKey(key)) {
      final value = _translations![key]!;
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  void _saveChanges() {
    setState(() {
      _panData = _panData.copyWith(
        panNumber: _panController.text.trim(),
        fullName: _nameController.text.trim(),
        fatherName: _fatherController.text.trim(),
        dob: _dobController.text.trim(),
        gender: _genderController.text.trim(),
      );
      _isEditing = false;
    });
  }

  void _goBackToCamera() {
    Navigator.popUntil(context, (route) => route.isFirst);
    widget.onRetake();
  }

  // ==========================================
  // Skip Warning Bottom Sheet
  // ==========================================
  void _showSkipWarningBottomSheet() {
    final skipPanVerification = _translate('skip_pan_verification', 'Skip PAN verification?');
    final submitPanDocument = _translate('submit_pan_document', 'Submit PAN document to continue onboarding');
    final skip = _translate('skip', 'Skip');
    final cancel = _translate('cancel', 'Cancel');

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF2C2C2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFCE4EC),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.badge, size: 45, color: Colors.grey),
                  ),
                  const Icon(Icons.warning_rounded, color: Colors.deepOrange, size: 28),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                skipPanVerification,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                submitPanDocument,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(bottomSheetContext);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString('reg_screen', 'personal_details');
                        if (!mounted) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PersonalDetailsScreen(panData: _panData),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E1E1E),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(color: Colors.white24),
                        ),
                      ),
                      child: Text(
                        skip,
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        cancel,
                        style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_translationsLoaded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00C853)),
        ),
      );
    }

    // Get translated texts
    final verifyPanDetails = _translate('verify_pan_details', 'Verify PAN Details');
    final retake = _translate('retake', 'Retake');
    final continueText = _translate('continue', 'Continue');
    final panCardVerified = _translate('pan_card_verified', 'PAN Card Verified');
    final pleaseVerifyDetails = _translate('please_verify_details', 'Please verify details');
    final edit = _translate('edit', 'Edit');
    final save = _translate('save', 'Save');
    final panNumber = _translate('pan_number', 'PAN Number');
    final fullName = _translate('full_name', 'Full Name');
    final fathersName = _translate('fathers_name', "Father's Name");
    final dateOfBirth = _translate('date_of_birth', 'Date of Birth');
    final gender = _translate('gender', 'Gender');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _showSkipWarningBottomSheet,
        ),
        title: Text(
          verifyPanDetails,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        actions: [
          if (_isEditing)
            TextButton(
              onPressed: _saveChanges,
              child: Text(
                save,
                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
              ),
            )
          else
            TextButton(
              onPressed: () => setState(() => _isEditing = true),
              child: Text(
                edit,
                style: const TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  widget.imageFile,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _panData.isValid ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _panData.isValid ? Colors.green : Colors.red,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _panData.isValid ? Icons.check_circle : Icons.warning,
                    color: _panData.isValid ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _panData.isValid ? panCardVerified : pleaseVerifyDetails,
                    style: TextStyle(
                      color: _panData.isValid ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            _buildInfoField(panNumber, _panController, _isEditing),
            _buildInfoField(fullName, _nameController, _isEditing),
            _buildInfoField(fathersName, _fatherController, _isEditing),
            _buildInfoField(dateOfBirth, _dobController, _isEditing),
            _buildInfoField(gender, _genderController, _isEditing),

            const SizedBox(height: 32),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: Colors.white),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      retake,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (_isEditing) _saveChanges();
                      _savePanData();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PersonalDetailsScreen(
                            panData: _panData,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      continueText,
                      style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _savePanData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pan_data', json.encode({
      'panNumber': _panData.panNumber,
      'fullName': _panData.fullName,
      'fatherName': _panData.fatherName,
      'dob': _panData.dob,
      'gender': _panData.gender,
    }));
    await prefs.setString('pan_image_path', widget.imageFile.path);
  }

  Widget _buildInfoField(String label, TextEditingController controller, bool isEditing) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isEditing ? Colors.white24 : Colors.transparent),
            ),
            child: TextField(
              controller: controller,
              enabled: isEditing,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: InputDecoration(
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                hintText: isEditing ? 'Enter $label' : null,
                hintStyle: const TextStyle(color: Colors.white38),
              ),
            ),
          ),
        ],
      ),
    );
  }
}



class PersonalDetailsScreen extends StatelessWidget {
  final PanCardData panData;

  const PersonalDetailsScreen({
    super.key,
    required this.panData,
  });

  Future<Map<String, String>> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final translationsJson = prefs.getString('translations');
      if (translationsJson != null && translationsJson.isNotEmpty) {
        final Map<String, String> translations = Map<String, String>.from(
            json.decode(translationsJson)
        );
        // Check if we have the required keys
        final requiredKeys = [
          'personal_details', 'aadhaar_verification_skipped', 'submit_aadhaar',
          'pan_details_skipped', 'personal_details_submitted', 'name', 'pan_number',
          'not_specified', 'no_pan_submitted', 'address', 'submit_pan_details',
          'edit_details', 'help', 'next', 'need_help', 'store_contact_info',
          'store_manager', 'store_support_desk', 'go_to_store'
        ];

        bool hasAllKeys = true;
        for (var key in requiredKeys) {
          if (!translations.containsKey(key)) {
            hasAllKeys = false;
            break;
          }
        }

        if (hasAllKeys) {
          return translations;
        }
      }
    } catch (e) {
      print('Error loading translations: $e');
    }
    return {};
  }

  // Fallback translations for PersonalDetailsScreen
  Map<String, String> _getFallbackTranslations(String languageCode) {
    final fallbacks = {
      'en': {
        'personal_details': 'Personal details',
        'aadhaar_verification_skipped': 'Aadhaar verification\nskipped',
        'submit_aadhaar': 'Submit aadhaar ',
        'pan_details_skipped': 'PAN Details Skipped',
        'personal_details_submitted': 'Personal details submitted',
        'name': 'Name: ',
        'pan_number': 'PAN number: ',
        'not_specified': 'Not specified',
        'no_pan_submitted': 'No PAN document submitted.',
        'address': 'Address:',
        'submit_pan_details': 'Submit PAN Details ',
        'edit_details': 'Edit details ',
        'help': 'Help',
        'next': 'Next',
        'need_help': 'Need help?',
        'store_contact_info': 'STORE CONTACT INFORMATION',
        'store_manager': 'Store Manager:',
        'store_support_desk': 'Store Support Desk',
        'go_to_store': 'Go to Store',
        'loading_store_info': 'Loading store information...',
        'unable_to_load': 'Unable to load store details',
        'please_try_again': 'Please try again later',
        'retry': 'Retry',
      },
      'hi': {
        'personal_details': 'व्यक्तिगत विवरण',
        'aadhaar_verification_skipped': 'आधार सत्यापन\nछोड़ दिया गया',
        'submit_aadhaar': 'आधार सबमिट करें ',
        'pan_details_skipped': 'पैन विवरण छोड़ दिया गया',
        'personal_details_submitted': 'व्यक्तिगत विवरण सबमिट किया गया',
        'name': 'नाम: ',
        'pan_number': 'पैन नंबर: ',
        'not_specified': 'निर्दिष्ट नहीं',
        'no_pan_submitted': 'कोई पैन दस्तावेज़ सबमिट नहीं किया गया।',
        'address': 'पता:',
        'submit_pan_details': 'पैन विवरण सबमिट करें ',
        'edit_details': 'विवरण संपादित करें ',
        'help': 'सहायता',
        'next': 'आगे',
        'need_help': 'सहायता चाहिए?',
        'store_contact_info': 'स्टोर संपर्क जानकारी',
        'store_manager': 'स्टोर मैनेजर:',
        'store_support_desk': 'स्टोर सपोर्ट डेस्क',
        'go_to_store': 'स्टोर पर जाएं',
        'loading_store_info': 'स्टोर की जानकारी लोड हो रही है...',
        'unable_to_load': 'स्टोर विवरण लोड नहीं हो सके',
        'please_try_again': 'कृपया बाद में पुनः प्रयास करें',
        'retry': 'पुनः प्रयास करें',
      },
      'te': {
        'personal_details': 'వ్యక్తిగత వివరాలు',
        'aadhaar_verification_skipped': 'ఆధార్ ధృవీకరణ\nదాటవేయబడింది',
        'submit_aadhaar': 'ఆధార్ సమర్పించండి ',
        'pan_details_skipped': 'PAN వివరాలు దాటవేయబడ్డాయి',
        'personal_details_submitted': 'వ్యక్తిగత వివరాలు సమర్పించబడ్డాయి',
        'name': 'పేరు: ',
        'pan_number': 'PAN నంబర్: ',
        'not_specified': 'పేర్కొనబడలేదు',
        'no_pan_submitted': 'PAN డాక్యుమెంట్ సమర్పించబడలేదు.',
        'address': 'చిరునామా:',
        'submit_pan_details': 'PAN వివరాలను సమర్పించండి ',
        'edit_details': 'వివరాలను సవరించండి ',
        'help': 'సహాయం',
        'next': 'తదుపరి',
        'need_help': 'సహాయం కావాలా?',
        'store_contact_info': 'స్టోర్ కాంటాక్ట్ సమాచారం',
        'store_manager': 'స్టోర్ మేనేజర్:',
        'store_support_desk': 'స్టోర్ సపోర్ట్ డెస్క్',
        'go_to_store': 'స్టోర్ కి వెళ్ళండి',
        'loading_store_info': 'స్టోర్ సమాచారం లోడ్ అవుతోంది...',
        'unable_to_load': 'స్టోర్ వివరాలను లోడ్ చేయలేకపోయాము',
        'please_try_again': 'దయచేసి తర్వాత మళ్ళీ ప్రయత్నించండి',
        'retry': 'మళ్ళీ ప్రయత్నించండి',
      },
      'kn': {
        'personal_details': 'ವೈಯಕ್ತಿಕ ವಿವರಗಳು',
        'aadhaar_verification_skipped': 'ಆಧಾರ್ ಪರಿಶೀಲನೆ\nಬಿಟ್ಟುಬಿಡಲಾಗಿದೆ',
        'submit_aadhaar': 'ಆಧಾರ್ ಸಲ್ಲಿಸಿ ',
        'pan_details_skipped': 'PAN ವಿವರಗಳನ್ನು ಬಿಟ್ಟುಬಿಡಲಾಗಿದೆ',
        'personal_details_submitted': 'ವೈಯಕ್ತಿಕ ವಿವರಗಳನ್ನು ಸಲ್ಲಿಸಲಾಗಿದೆ',
        'name': 'ಹೆಸರು: ',
        'pan_number': 'PAN ಸಂಖ್ಯೆ: ',
        'not_specified': 'ನಿರ್ದಿಷ್ಟಪಡಿಸಲಾಗಿಲ್ಲ',
        'no_pan_submitted': 'PAN ಡಾಕ್ಯುಮೆಂಟ್ ಸಲ್ಲಿಸಲಾಗಿಲ್ಲ.',
        'address': 'ವಿಳಾಸ:',
        'submit_pan_details': 'PAN ವಿವರಗಳನ್ನು ಸಲ್ಲಿಸಿ ',
        'edit_details': 'ವಿವರಗಳನ್ನು ಸಂಪಾದಿಸಿ ',
        'help': 'ಸಹಾಯ',
        'next': 'ಮುಂದೆ',
        'need_help': 'ಸಹಾಯ ಬೇಕೇ?',
        'store_contact_info': 'ಸ್ಟೋರ್ ಸಂಪರ್ಕ ಮಾಹಿತಿ',
        'store_manager': 'ಸ್ಟೋರ್ ಮ್ಯಾನೇಜರ್:',
        'store_support_desk': 'ಸ್ಟೋರ್ ಸಪೋರ್ಟ್ ಡೆಸ್ಕ್',
        'go_to_store': 'ಸ್ಟೋರ್ ಗೆ ಹೋಗಿ',
        'loading_store_info': 'ಸ್ಟೋರ್ ಮಾಹಿತಿಯನ್ನು ಲೋಡ್ ಮಾಡಲಾಗುತ್ತಿದೆ...',
        'unable_to_load': 'ಸ್ಟೋರ್ ವಿವರಗಳನ್ನು ಲೋಡ್ ಮಾಡಲು ಸಾಧ್ಯವಿಲ್ಲ',
        'please_try_again': 'ದಯವಿಟ್ಟು ನಂತರ ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ',
        'retry': 'ಮರುಪ್ರಯತ್ನಿಸಿ',
      },
      'ta': {
        'personal_details': 'தனிப்பட்ட விவரங்கள்',
        'aadhaar_verification_skipped': 'ஆதார் சரிபார்ப்பு\nதவிர்க்கப்பட்டது',
        'submit_aadhaar': 'ஆதார் சமர்ப்பிக்கவும் ',
        'pan_details_skipped': 'PAN விவரங்கள் தவிர்க்கப்பட்டன',
        'personal_details_submitted': 'தனிப்பட்ட விவரங்கள் சமர்ப்பிக்கப்பட்டன',
        'name': 'பெயர்: ',
        'pan_number': 'PAN எண்: ',
        'not_specified': 'குறிப்பிடப்படவில்லை',
        'no_pan_submitted': 'PAN ஆவணம் சமர்ப்பிக்கப்படவில்லை.',
        'address': 'முகவரி:',
        'submit_pan_details': 'PAN விவரங்களை சமர்ப்பிக்கவும் ',
        'edit_details': 'விவரங்களை தொகுக்கவும் ',
        'help': 'உதவி',
        'next': 'அடுத்து',
        'need_help': 'உதவி தேவையா?',
        'store_contact_info': 'ஸ்டோர் தொடர்பு தகவல்',
        'store_manager': 'ஸ்டோர் மேனேஜர்:',
        'store_support_desk': 'ஸ்டோர் சப்போர்ட் டெஸ்க்',
        'go_to_store': 'ஸ்டோருக்கு செல்லவும்',
        'loading_store_info': 'ஸ்டோர் தகவல் ஏற்றப்படுகிறது...',
        'unable_to_load': 'ஸ்டோர் விவரங்களை ஏற்ற முடியவில்லை',
        'please_try_again': 'தயவுசெய்து பின்னர் மீண்டும் முயற்சிக்கவும்',
        'retry': 'மீண்டும் முயற்சிக்கவும்',
      },
      'mr': {
        'personal_details': 'वैयक्तिक तपशील',
        'aadhaar_verification_skipped': 'आधार सत्यापन\nवगळले',
        'submit_aadhaar': 'आधार सबमिट करा ',
        'pan_details_skipped': 'PAN तपशील वगळले',
        'personal_details_submitted': 'वैयक्तिक तपशील सबमिट केले',
        'name': 'नाव: ',
        'pan_number': 'PAN क्रमांक: ',
        'not_specified': 'निर्दिष्ट नाही',
        'no_pan_submitted': 'PAN दस्तऐवज सबमिट केलेला नाही.',
        'address': 'पत्ता:',
        'submit_pan_details': 'PAN तपशील सबमिट करा ',
        'edit_details': 'तपशील संपादित करा ',
        'help': 'मदत',
        'next': 'पुढे',
        'need_help': 'मदत हवी आहे?',
        'store_contact_info': 'स्टोर संपर्क माहिती',
        'store_manager': 'स्टोर मॅनेजर:',
        'store_support_desk': 'स्टोर सपोर्ट डेस्क',
        'go_to_store': 'स्टोरवर जा',
        'loading_store_info': 'स्टोर माहिती लोड होत आहे...',
        'unable_to_load': 'स्टोर तपशील लोड करू शकत नाही',
        'please_try_again': 'कृपया नंतर पुन्हा प्रयत्न करा',
        'retry': 'पुन्हा प्रयत्न करा',
      },
      'bn': {
        'personal_details': 'ব্যক্তিগত বিবরণ',
        'aadhaar_verification_skipped': 'আধার যাচাই\nবাদ দেওয়া হয়েছে',
        'submit_aadhaar': 'আধার জমা দিন ',
        'pan_details_skipped': 'PAN বিবরণ বাদ দেওয়া হয়েছে',
        'personal_details_submitted': 'ব্যক্তিগত বিবরণ জমা দেওয়া হয়েছে',
        'name': 'নাম: ',
        'pan_number': 'PAN নম্বর: ',
        'not_specified': 'নির্দিষ্ট করা হয়নি',
        'no_pan_submitted': 'কোন PAN নথি জমা দেওয়া হয়নি।',
        'address': 'ঠিকানা:',
        'submit_pan_details': 'PAN বিবরণ জমা দিন ',
        'edit_details': 'বিবরণ সম্পাদনা করুন ',
        'help': 'সাহায্য',
        'next': 'পরবর্তী',
        'need_help': 'সাহায্য প্রয়োজন?',
        'store_contact_info': 'স্টোর যোগাযোগের তথ্য',
        'store_manager': 'স্টোর ম্যানেজার:',
        'store_support_desk': 'স্টোর সাপোর্ট ডেস্ক',
        'go_to_store': 'স্টোরে যান',
        'loading_store_info': 'স্টোর তথ্য লোড হচ্ছে...',
        'unable_to_load': 'স্টোর বিবরণ লোড করতে অক্ষম',
        'please_try_again': 'অনুগ্রহ করে পরে আবার চেষ্টা করুন',
        'retry': 'আবার চেষ্টা করুন',
      },
      'ml': {
        'personal_details': 'വ്യക്തിഗത വിശദാംശങ്ങൾ',
        'aadhaar_verification_skipped': 'ആധാർ പരിശോധന\nഒഴിവാക്കി',
        'submit_aadhaar': 'ആധാർ സമർപ്പിക്കുക ',
        'pan_details_skipped': 'PAN വിശദാംശങ്ങൾ ഒഴിവാക്കി',
        'personal_details_submitted': 'വ്യക്തിഗത വിശദാംശങ്ങൾ സമർപ്പിച്ചു',
        'name': 'പേര്: ',
        'pan_number': 'PAN നമ്പർ: ',
        'not_specified': 'വ്യക്തമാക്കിയിട്ടില്ല',
        'no_pan_submitted': 'PAN ഡോക്യുമെന്റ് സമർപ്പിച്ചിട്ടില്ല.',
        'address': 'വിലാസം:',
        'submit_pan_details': 'PAN വിശദാംശങ്ങൾ സമർപ്പിക്കുക ',
        'edit_details': 'വിശദാംശങ്ങൾ എഡിറ്റ് ചെയ്യുക ',
        'help': 'സഹായം',
        'next': 'അടുത്തത്',
        'need_help': 'സഹായം വേണോ?',
        'store_contact_info': 'സ്റ്റോർ കോൺടാക്റ്റ് വിവരങ്ങൾ',
        'store_manager': 'സ്റ്റോർ മാനേജർ:',
        'store_support_desk': 'സ്റ്റോർ സപ്പോർട്ട് ഡെസ്ക്',
        'go_to_store': 'സ്റ്റോറിലേക്ക് പോകുക',
        'loading_store_info': 'സ്റ്റോർ വിവരങ്ങൾ ലോഡ് ചെയ്യുന്നു...',
        'unable_to_load': 'സ്റ്റോർ വിശദാംശങ്ങൾ ലോഡ് ചെയ്യാനായില്ല',
        'please_try_again': 'ദയവായി പിന്നീട് വീണ്ടും ശ്രമിക്കുക',
        'retry': 'വീണ്ടും ശ്രമിക്കുക',
      },
    };
    return fallbacks[languageCode] ?? fallbacks['en']!;
  }

  Future<Map<String, dynamic>?> _fetchStoreData() async {
    try {
      final response = await http.get(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores'),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> stores = data['data'];
          if (stores.isNotEmpty) {
            return stores.first as Map<String, dynamic>;
          }
        }
      }
      return null;
    } catch (e) {
      debugPrint('Error fetching store data: $e');
      return null;
    }
  }

  void _showStoreHelpBottomSheet(BuildContext context, Map<String, String> translations) {
    final bool isDark = MediaQuery.of(context).platformBrightness == Brightness.dark;

    final Color backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final Color textColor = isDark ? Colors.white : Colors.black87;
    final Color secondaryTextColor = isDark ? Colors.white70 : Colors.black54;
    final Color dividerColor = isDark ? Colors.white24 : Colors.grey[300]!;
    final Color cardBgColor = isDark ? const Color(0xFF454545) : const Color(0xFFE0E0E0);
    final Color buttonTextColor = isDark ? Colors.white : Colors.black;

    final needHelp = translations['need_help'] ?? 'Need help?';
    final storeContactInfo = translations['store_contact_info'] ?? 'STORE CONTACT INFORMATION';
    final storeManager = translations['store_manager'] ?? 'Store Manager:';
    final storeSupportDesk = translations['store_support_desk'] ?? 'Store Support Desk';
    final goToStore = translations['go_to_store'] ?? 'Go to Store';
    final loadingStoreInfo = translations['loading_store_info'] ?? 'Loading store information...';
    final unableToLoad = translations['unable_to_load'] ?? 'Unable to load store details';
    final pleaseTryAgain = translations['please_try_again'] ?? 'Please try again later';
    final retry = translations['retry'] ?? 'Retry';

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
        return FutureBuilder<Map<String, dynamic>?>(
          future: _fetchStoreData(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Padding(
                padding: const EdgeInsets.all(40.0),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: Color(0xFF00C853),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        loadingStoreInfo,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (snapshot.hasError || snapshot.data == null) {
              return Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Colors.red[400],
                      size: 48,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      unableToLoad,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      pleaseTryAgain,
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                        _showStoreHelpBottomSheet(context, translations);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00C853),
                      ),
                      child: Text(retry),
                    ),
                  ],
                ),
              );
            }

            final storeData = snapshot.data!;

            String storeName = storeData['store_name'] ?? 'Tryeat Store';
            String fullAddress = storeData['full_address'] ?? 'Address not available';
            String managerName = storeData['store_manager_name'] ?? 'Store Manager';
            String managerPhone = storeData['store_manager_phone'] ?? '';
            String alternatePhone = storeData['store_phone'] ?? '';

            double storeLat = double.tryParse(storeData['latitude']?.toString() ?? '0') ?? 18.59648303;
            double storeLng = double.tryParse(storeData['longitude']?.toString() ?? '0') ?? 73.71798623;

            return Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          needHelp,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.close,
                            color: textColor,
                          ),
                          onPressed: () => Navigator.pop(bottomSheetContext),
                        )
                      ],
                    ),
                  ),
                  Divider(
                    color: dividerColor,
                    thickness: 1,
                    height: 1,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          storeName,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          fullAddress,
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          storeContactInfo,
                          style: TextStyle(
                            color: isDark ? Colors.white54 : Colors.grey[600],
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (managerPhone.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                                color: cardBgColor,
                                borderRadius: BorderRadius.circular(8)
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    "$storeManager $managerName",
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.phone_in_talk, color: Color(0xFF00C853)),
                                  onPressed: () => _openDialer(context, managerPhone),
                                ),
                              ],
                            ),
                          ),
                        if (alternatePhone.isNotEmpty && alternatePhone != managerPhone)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                                color: cardBgColor,
                                borderRadius: BorderRadius.circular(8)
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    storeSupportDesk,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.phone_in_talk, color: Color(0xFF00C853)),
                                  onPressed: () => _openDialer(context, alternatePhone),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Divider(
                    color: dividerColor,
                    thickness: 1,
                    height: 1,
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(bottomSheetContext);
                          _openStoreMap(context, storeLat, storeLng, storeName);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00C853),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          goToStore,
                          style: TextStyle(
                            color: buttonTextColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openStoreMap(BuildContext context, double lat, double lng, String storeName) async {
    String encodedStoreName = Uri.encodeComponent(storeName);
    final String url =
        'https://www.google.com/maps/dir/?api=1'
        '&destination=$lat,$lng'
        '&destination_place_id='
        '&travelmode=driving'
        '&destination_name=$encodedStoreName';

    final Uri uri = Uri.parse(url);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open maps: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _openDialer(BuildContext context, String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Unable to open dialer."),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Call Error : $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, String>>(
      future: _loadTranslations(),
      builder: (context, snapshot) {
        // Get translations from SharedPreferences or use fallback
        Map<String, String> translations = snapshot.data ?? {};

        // If no translations loaded, get the current language and use fallback
        if (translations.isEmpty) {
          final prefs = SharedPreferences.getInstance();
          // We need to get the language synchronously or use a different approach
          // For now, we'll use a FutureBuilder inside or just use English fallback
          // Let's use a simpler approach - get language from shared_preferences
          // We'll use a different method since we can't use await in build
        }

        const Color blinkitGreen = Color(0xFF00C853);
        const Color cardColor = Color(0xFF2C2C2E);

        bool isPanSkipped = panData.panNumber.isEmpty;

        // Use translations or fallback to English
        final personalDetails = translations['personal_details'] ?? 'Personal details';
        final aadhaarVerificationSkipped = translations['aadhaar_verification_skipped'] ?? 'Aadhaar verification\nskipped';
        final submitAadhaar = translations['submit_aadhaar'] ?? 'Submit aadhaar ';
        final panDetailsSkipped = translations['pan_details_skipped'] ?? 'PAN Details Skipped';
        final personalDetailsSubmitted = translations['personal_details_submitted'] ?? 'Personal details submitted';
        final name = translations['name'] ?? 'Name: ';
        final panNumber = translations['pan_number'] ?? 'PAN number: ';
        final notSpecified = translations['not_specified'] ?? 'Not specified';
        final noPanSubmitted = translations['no_pan_submitted'] ?? 'No PAN document submitted.';
        final address = translations['address'] ?? 'Address:';
        final submitPanDetails = translations['submit_pan_details'] ?? 'Submit PAN Details ';
        final editDetails = translations['edit_details'] ?? 'Edit details ';
        final help = translations['help'] ?? 'Help';
        final next = translations['next'] ?? 'Next';

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('reg_screen', 'pan');

                if (!context.mounted) return;
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const PanScannerScreen()),
                  );
                }
              },
            ),
            title: Text(personalDetails, style: const TextStyle(color: Colors.white, fontSize: 18)),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(color: Color(0xFF8A2BE2), shape: BoxShape.circle),
                width: 24,
                height: 24,
              ),
              IconButton(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                onPressed: () {
                  MoreOptionsSheet.show(context);
                },
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            aadhaarVerificationSkipped,
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, height: 1.3),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const SubmitAadhaarScreen(
                                        storeData: {},
                                      ),
                                    ),
                                  );
                                },
                                child: Row(
                                  children: [
                                    Text(submitAadhaar, style: const TextStyle(color: blinkitGreen, fontSize: 14)),
                                    const Icon(Icons.play_arrow, color: blinkitGreen, size: 14),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Image.asset(
                        'assets/images/id_card_icon.png',
                        width: 150,
                        fit: BoxFit.contain,
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        color: isPanSkipped ? Colors.grey[800] : blinkitGreen,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isPanSkipped ? panDetailsSkipped : personalDetailsSubmitted,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            if (!isPanSkipped)
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                child: const Icon(Icons.check, color: blinkitGreen, size: 18),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isPanSkipped) ...[
                              Text('$name${panData.fullName.isNotEmpty ? panData.fullName : notSpecified}', style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.8)),
                              Text('$panNumber${panData.panNumber.isNotEmpty ? panData.panNumber : notSpecified}', style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.8)),
                            ] else ...[
                              Text(noPanSubmitted, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.8)),
                            ],
                            Text(address, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.8)),
                            const SizedBox(height: 16),
                            const Divider(color: Colors.white12, height: 1),
                            const SizedBox(height: 16),
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              behavior: HitTestBehavior.opaque,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.0),
                                child: Row(
                                  children: [
                                    Text(
                                      isPanSkipped ? submitPanDetails : editDetails,
                                      style: const TextStyle(color: blinkitGreen, fontSize: 14, fontWeight: FontWeight.w600),
                                    ),
                                    const Icon(Icons.play_arrow, color: blinkitGreen, size: 14),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          floatingActionButton: ElevatedButton.icon(
            onPressed: () => _showStoreHelpBottomSheet(context, translations),
            icon: const Icon(Icons.phone_in_talk, color: Colors.white, size: 20),
            label: Text(help, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: blinkitGreen,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,

          bottomNavigationBar: Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.black,
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: SafeArea(
              child: ElevatedButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('reg_screen', 'address');

                  if (!context.mounted) return;

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SubmitAddressDocumentsScreen(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: blinkitGreen,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  next,
                  style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
class SubmitAddressDocumentsScreen extends StatefulWidget {
  const SubmitAddressDocumentsScreen({super.key});

  @override
  State<SubmitAddressDocumentsScreen> createState() => _SubmitAddressDocumentsScreenState();
}

class _SubmitAddressDocumentsScreenState extends State<SubmitAddressDocumentsScreen> {
  File? _frontImage;
  File? _backImage;
  final ImagePicker _picker = ImagePicker();
  Map<String, String> _translations = {};

  @override
  void initState() {
    super.initState();
    _loadTranslations();
  }

  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final translationsJson = prefs.getString(PrefKeys.translations);
      if (translationsJson != null) {
        final Map<String, String> translations = Map<String, String>.from(
            json.decode(translationsJson)
        );
        setState(() {
          _translations = translations;
        });
      }
    } catch (e) {
      print('Error loading translations: $e');
    }
  }

  Future<void> _pickImage(bool isFront, ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(source: source, imageQuality: 80);

      if (pickedFile != null) {
        final verifyingDoc = _translations['verifying_document'] ?? 'Verifying document type...';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(verifyingDoc), duration: const Duration(seconds: 2)),
        );

        bool isValidDocument = await _isValidAddressProof(pickedFile.path);

        if (!isValidDocument) {
          if (mounted) _showErrorDialog();
          return;
        }

        setState(() {
          if (isFront) {
            _frontImage = File(pickedFile.path);
          } else {
            _backImage = File(pickedFile.path);
          }
        });
      }
    } catch (e) {
      debugPrint("Error picking image: $e");
    }
  }

  Future<bool> _isValidAddressProof(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);

      String extractedText = recognizedText.text.toUpperCase();
      textRecognizer.close();

      if (extractedText.contains('INCOME TAX DEPARTMENT') ||
          extractedText.contains('PERMANENT ACCOUNT NUMBER') ||
          RegExp(r'\b[A-Z]{5}[0-9]{4}[A-Z]{1}\b').hasMatch(extractedText)) {
        return false;
      }

      bool isVoterId = extractedText.contains('ELECTION COMMISSION') ||
          extractedText.contains('ELECTOR PHOTO IDENTITY') ||
          extractedText.contains('EPIC');

      bool isDrivingLicense = extractedText.contains('DRIVING LICENCE') ||
          extractedText.contains('DRIVING LICENSE') ||
          extractedText.contains('DL NO') ||
          extractedText.contains('TRANSPORT DEPARTMENT');

      bool isAadhaar = extractedText.contains('AADHAAR') ||
          extractedText.contains('UNIQUE IDENTIFICATION AUTHORITY');

      bool isRationCard = extractedText.contains('RATION CARD') ||
          extractedText.contains('FOOD AND CIVIL SUPPLIES') ||
          extractedText.contains('PUBLIC DISTRIBUTION');

      if (isVoterId || isDrivingLicense || isAadhaar || isRationCard) {
        return true;
      }

      return false;
    } catch (e) {
      debugPrint("OCR Error: $e");
      return false;
    }
  }

  void _showErrorDialog() {
    final invalidDoc = _translations['invalid_document'] ?? 'Invalid Document';
    final invalidDocMessage = _translations['invalid_document_message'] ??
        'We detected an invalid photo.\n\nSelfies, PAN cards, or random gallery photos are not accepted. Please upload a clear photo of your Voter ID, Driving License, Aadhaar Card, or Ration Card.';
    final okay = _translations['okay'] ?? 'Okay';

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 50),
                const SizedBox(height: 16),
                Text(
                  invalidDoc,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  invalidDocMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C853),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(okay, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showImageSourceBottomSheet(bool isFront) {
    final selectOption = _translations['select_option'] ?? 'Select an option';
    final selectFromGallery = _translations['select_from_gallery'] ?? 'Select from gallery';
    final takePhoto = _translations['take_photo'] ?? 'Take photo';

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      selectOption,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(bottomSheetContext),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                      _pickImage(isFront, ImageSource.gallery);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      side: const BorderSide(color: Colors.white24, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(selectFromGallery, style: const TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                      _pickImage(isFront, ImageSource.camera);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      side: const BorderSide(color: Colors.white24, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(takePhoto, style: const TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color blinkitGreen = Color(0xFF00C853);
    const Color cardColor = Color(0xFF2C2C2E);
    const Color navyBlueBox = Color(0xFF14244B);
    const Color dashedBorderColor = Color(0xFF3354F4);

    bool isFormValid = _frontImage != null && _backImage != null;

    final submitAddressDocs = _translations['submit_address_documents'] ?? 'Submit address documents';
    final submitAddressDetails = _translations['submit_address_details'] ?? 'Submit address details';
    final photoOfVoterId = _translations['photo_of_voter_id'] ?? 'Photo of voter ID, driving license, aadhaar card or ration card';
    final submitDocPhoto = _translations['submit_doc_photo'] ?? 'SUBMIT DOCUMENT PHOTO';
    final documentPhoto = _translations['document_photo'] ?? 'Document photo';
    final frontSide = _translations['front_side'] ?? 'Front side';
    final backSide = _translations['back_side'] ?? 'Back side';
    final retake = _translations['retake'] ?? 'Retake';
    final next = _translations['next'] ?? 'Next';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              await prefs.setString('reg_screen', 'personal_details');
              Navigator.pop(context);
            } else {
              await prefs.setString('reg_screen', 'pan');
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const PanScannerScreen()),
              );
            }
          },
        ),
        title: Text(submitAddressDocs, style: const TextStyle(color: Colors.white, fontSize: 18)),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(submitAddressDetails, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(photoOfVoterId, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      const Expanded(child: Divider(color: Colors.white24)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(submitDocPhoto, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                      ),
                      const Expanded(child: Divider(color: Colors.white24)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _buildPhotoBox(
                    title: documentPhoto,
                    subtitle: frontSide,
                    imageFile: _frontImage,
                    onTap: () => _showImageSourceBottomSheet(true),
                    boxColor: navyBlueBox,
                    borderColor: dashedBorderColor,
                    retakeText: retake,
                  ),
                  const SizedBox(height: 16),

                  _buildPhotoBox(
                    title: documentPhoto,
                    subtitle: backSide,
                    imageFile: _backImage,
                    onTap: () => _showImageSourceBottomSheet(false),
                    boxColor: navyBlueBox,
                    borderColor: dashedBorderColor,
                    retakeText: retake,
                  ),
                ],
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(color: Colors.black, border: Border(top: BorderSide(color: Colors.white12))),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isFormValid ? () async {
                    final prefs = await SharedPreferences.getInstance();

                    if (_frontImage != null) {
                      await prefs.setString('document_front_path', _frontImage!.path);
                      await prefs.setString('document_type', 'address_proof');
                    }
                    if (_backImage != null) {
                      await prefs.setString('document_back_path', _backImage!.path);
                    }

                    await prefs.setString('reg_screen', 'selfie');

                    if (!mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const TakeSelfieScreen(),
                      ),
                    );
                  } : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blinkitGreen,
                    disabledBackgroundColor: const Color(0xFF424242),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    next,
                    style: TextStyle(
                      color: isFormValid ? Colors.black : Colors.white54,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoBox({
    required String title,
    required String subtitle,
    required File? imageFile,
    required VoidCallback onTap,
    required Color boxColor,
    required Color borderColor,
    required String retakeText,
  }) {
    if (imageFile != null) {
      return Container(
        width: double.infinity,
        height: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white24),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(imageFile, fit: BoxFit.cover),
            Positioned(
              top: 16,
              left: 16,
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cameraswitch, size: 16, color: Colors.black),
                      const SizedBox(width: 6),
                      Text(retakeText, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final takePhoto = _translations['take_photo'] ?? 'Take photo';

    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: DashedRectPainter(color: borderColor, strokeWidth: 1.5, gap: 6.0),
        child: Container(
          width: double.infinity,
          height: 160,
          decoration: BoxDecoration(color: boxColor, borderRadius: BorderRadius.circular(8)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 14)),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 18),
                label: Text(takePhoto, style: const TextStyle(color: Colors.white)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  DashedRectPainter({required this.color, required this.strokeWidth, required this.gap});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color..strokeWidth = strokeWidth..style = PaintingStyle.stroke;
    final Path path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), const Radius.circular(8)));
    final Path dashedPath = Path();
    for (PathMetric pathMetric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < pathMetric.length) {
        dashedPath.addPath(pathMetric.extractPath(distance, distance + gap), Offset.zero);
        distance += gap * 2;
      }
    }
    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class TakeSelfieScreen extends StatelessWidget {
  const TakeSelfieScreen({super.key});

  Future<Map<String, String>> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final translationsJson = prefs.getString(PrefKeys.translations);
      if (translationsJson != null) {
        final Map<String, String> translations = Map<String, String>.from(
            json.decode(translationsJson)
        );
        return translations;
      }
    } catch (e) {
      print('Error loading translations: $e');
    }
    return {};
  }

  void _showHelpBottomSheet(BuildContext context, Map<String, String> translations) {
    const backgroundColor = Color(0xFF1E1E1E);
    const textColor = Colors.white;
    const iconBgColor = Color(0xFF2C2C2E);
    const iconColor = Colors.white;
    const outlinedButtonBorderColor = Colors.white54;
    const outlinedButtonTextColor = Colors.white;
    const yesButtonBgColor = Colors.white;
    const yesButtonTextColor = Colors.black;

    final needHelp = translations['need_help'] ?? 'Need help?';
    final wantToCall = translations['want_to_call_support'] ?? 'Want to call Tryeat support?';
    final noDontCall = translations['no_dont_call'] ?? "No, don't call";
    final yesCallSupport = translations['yes_call_support'] ?? 'Yes, call support';

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(16),
        ),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    needHelp,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: textColor,
                    ),
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                    },
                  )
                ],
              ),
              const SizedBox(height: 25),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.phone_in_talk_outlined,
                  color: iconColor,
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                wantToCall,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 30),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: outlinedButtonBorderColor,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      child: Text(
                        noDontCall,
                        style: TextStyle(
                          color: outlinedButtonTextColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: yesButtonBgColor,
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      onPressed: () async {
                        Navigator.pop(bottomSheetContext);
                        const String supportNumber = "8767070841";
                        final Uri phoneUri = Uri(scheme: 'tel', path: supportNumber);

                        try {
                          if (await canLaunchUrl(phoneUri)) {
                            await launchUrl(phoneUri);
                          } else {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Unable to open dialer."),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        } catch (e) {
                          debugPrint("Call Error : $e");
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text("Error: $e"),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      child: Text(
                        yesCallSupport,
                        style: TextStyle(
                          color: yesButtonTextColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, String>>(
      future: _loadTranslations(),
      builder: (context, snapshot) {
        final translations = snapshot.data ?? {};

        const Color blinkitGreen = Color(0xFF00C853);

        final takeSelfie = translations['take_selfie'] ?? 'Take selfie';
        final completeFaceVisible = translations['complete_face_visible'] ?? 'Complete face should be visible and inside frame';
        final sitStraight = translations['sit_straight'] ?? 'Sit straight and wear proper clothes';
        final noMask = translations['no_mask'] ?? 'No mask or helmet';
        final help = translations['help'] ?? 'Help';
        final takeSelfieBtn = translations['take_selfie'] ?? 'Take selfie';

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('reg_screen', 'address');

                if (!context.mounted) return;
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const SubmitAddressDocumentsScreen()),
                  );
                }
              },
            ),
            title: Text(takeSelfie, style: const TextStyle(color: Colors.white, fontSize: 18)),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFF8A2BE2),
                  shape: BoxShape.circle,
                ),
                width: 24,
                height: 24,
              ),
              IconButton(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                onPressed: () {
                  MoreOptionsSheet.show(context);
                },
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(
                height: 1,
                thickness: 1,
                color: Colors.white12,
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
            child: Column(
              children: [
                _buildInstructionRow(
                  isValid: true,
                  text: completeFaceVisible,
                  imageWidget: Image.asset(
                    'assets/images/face_frame.jpeg',
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                  ),
                ),
                const CustomPaint(
                  size: Size(double.infinity, 1),
                  painter: DashedLinePainter(),
                ),
                _buildInstructionRow(
                  isValid: true,
                  text: sitStraight,
                  imageWidget: Image.asset(
                    'assets/images/sit_straight.png',
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                  ),
                ),
                const CustomPaint(
                  size: Size(double.infinity, 1),
                  painter: DashedLinePainter(),
                ),
                _buildInstructionRow(
                  isValid: false,
                  text: noMask,
                  imageWidget: Image.asset(
                    'assets/images/no_mask.png',
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ),
          ),
          floatingActionButton: ElevatedButton.icon(
            onPressed: () => _showHelpBottomSheet(context, translations),
            icon: const Icon(Icons.phone_in_talk, color: Colors.white, size: 20),
            label: Text(help, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: blinkitGreen,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
          bottomNavigationBar: Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.black,
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SelfieCameraScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blinkitGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    takeSelfieBtn,
                    style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInstructionRow({
    required bool isValid,
    required String text,
    required Widget imageWidget,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: const Color(0xFF9E9E9E),
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: Center(child: imageWidget),
              ),
            ],
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}



class DashedLinePainter extends CustomPainter {
  const DashedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    double dashWidth = 6, dashSpace = 4, startX = 0;
    final paint = Paint()
      ..color = Colors.white24 // Faint white line
      ..strokeWidth = 1;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}



