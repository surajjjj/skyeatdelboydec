// lib/screens/language_selection_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:translator/translator.dart';
import '../constants/pref_keys.dart';
import '../modelightanddark/theme_config.dart';

class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  State<LanguageSelectionScreen> createState() => _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  String? _selectedLanguage;
  bool _isProceedEnabled = false;
  final GoogleTranslator translator = GoogleTranslator();
  bool _isLoading = false;
  Map<String, String>? _translatedTexts;

  final List<LanguageModel> languages = [
    LanguageModel(code: 'en', name: 'English', nativeName: 'English'),
    LanguageModel(code: 'hi', name: 'Hindi', nativeName: 'हिन्दी'),
    LanguageModel(code: 'te', name: 'Telugu', nativeName: 'తెలుగు'),
    LanguageModel(code: 'kn', name: 'Kannada', nativeName: 'ಕನ್ನಡ'),
    LanguageModel(code: 'ta', name: 'Tamil', nativeName: 'தமிழ்'),
    LanguageModel(code: 'mr', name: 'Marathi', nativeName: 'मराठी'),
    LanguageModel(code: 'bn', name: 'Bengali', nativeName: 'বাংলা'),
    LanguageModel(code: 'ml', name: 'Malayalam', nativeName: 'മലയാളം'),
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedLanguage();
  }

  Future<void> _loadSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLang = prefs.getString(PrefKeys.selectedLanguage);
    if (savedLang != null) {
      setState(() {
        _selectedLanguage = savedLang;
        _isProceedEnabled = true;
      });

      final savedTranslations = prefs.getString(PrefKeys.translations);
      if (savedTranslations != null) {
        try {
          setState(() {
            _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          });
        } catch (_) {}
      }
    }
  }

  Future<void> _translateTexts(String targetLang) async {
    if (targetLang == 'en') {
      setState(() {
        _translatedTexts = null;
        _isLoading = false;
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(PrefKeys.translations);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // List of ALL texts to translate
      final textsToTranslate = [
        // Language selection screen (0-2)
        'Select language',
        'Select one from below',
        'Proceed',

        // Login screen (3-16)
        'Start delivering orders\nwith TryEat',
        'Enter mobile number',
        'Continue',
        'Sign in to your account',
        'Login or create an account',
        'Please enter a valid 10-digit phone number',
        'Enter a valid 10 digit mobile number',
        'Failed to send OTP',
        'Network error: ',
        'By continuing, you agree to our ',
        'Terms and Conditions',
        'PARTNER',
        'TryEat',
        'Delivery Partner',

        // OTP Screen (17-25)
        'Enter OTP',
        'OTP sent to',
        "Didn't get the OTP? Resend SMS",
        'Resend SMS in',
        'Get updates on Whatsapp',
        'Submit',
        'Please enter a valid 6-digit OTP',
        'Invalid OTP. Please try again.',
        'in',

        // Vehicle Selection (26-31)
        'Select vehicle',
        'Motorcycle',
        'Bicycle',
        'Electric scooter',
        "I don't have a vehicle",
        "No vehicle? We'll help!",

        // City Selection (32-40)
        'Select city',
        'Search your work city',
        'CURRENT LOCATION',
        'Detecting your location...',
        'Location detected outside service areas',
        'Please select a city manually from the list below',
        'ALL CITIES',
        'No cities found',
        'Retry',

        // Store Selection (41-45)
        'Select store',
        'Search stores in your city',
        'How to Select\nStore?',
        'NEARBY STORES IN',
        'Recommended',

        // Submit Aadhaar (46-70)
        'Submit Aadhaar',
        'How to Verify\nAadhaar Card?',
        'BENEFITS OF AADHAAR',
        'ID verification time',
        'Without Aadhaar',
        'Minutes',
        'days',
        'Verify your Aadhaar',
        'Skip Aadhaar verification',
        'Aadhaar not verified, please\ntry again',
        'Okay',
        'Skip Aadhaar verification',
        'You will no longer get extra benefits',
        'Are you sure you want to skip?',
        'Verify Aadhaar',
        'Skip',
        'STORE CONTACT INFORMATION',
        'Store Manager:',
        'Store Support Desk',
        'Go to Store',
        'Need help?',
        "No, don't call",
        'Yes, call support',
        'Want to call Tryeat support?',

        // Common (71-73)
        'Next',
        'Help',
        'Submit',

        // Aadhaar Verification (74-88)
        'Aadhaar verification',
        'Enter Aadhaar details for verification',
        'Aadhaar number',
        'Enter your 12-digit Aadhaar number',
        'Aadhaar ID should be linked to your mobile number.',
        'Send OTP',
        'OTP',
        'Enter OTP',
        'OTP sent to Aadhaar-linked mobile number.\n3 attempts left.',
        'Complete Aadhaar OTP Verification',
        's',
        'Tryeat does not collect or store any Aadhaar information. We assure Real-time ID verification & 100% security with 256 bit encryption. By clicking on Send OTP, you consent to sharing your Aadhaar details with ',
        'Surepass',
        ' for offline verification purposes and agree to the\n\n',
        '"terms and conditions"',

        // Submit OTP (89)
        'Submit OTP',

        // PAN Scanner (90-92)
        'Scan PAN Card',
        'Place PAN on a flat surface. Hold camera still and capture picture',
        'Back',

        // PAN Loading Screen (93-100)
        'Processing',
        'Extracting PAN details...',
        'Please wait while we process your image',
        'Checking image quality',
        'Detecting PAN card',
        'Extracting text',
        'Validating information',
        'Cancel',

        // PAN Verify Details (101-104)
        'PAN Details',
        'PAN Number',
        'Name',
        'Date of Birth',

        // Additional texts (105-108)
        'Verify & Continue',
        'Invalid PAN format',
        'Please enter a valid PAN number',
        'Full Name',

        // PAN Preview (109-114)
        'Verify PAN details',
        'Is your document easy to read?',
        'Please make sure the text is clear and your entire document is visible',
        'Retake',
        'PAN details saved successfully!',
        'Error saving PAN details: ',

        // PAN Verify Details Screen (115-130)
        'Skip PAN verification?',
        'Submit PAN document to continue onboarding',
        'Save',
        'Edit',
        'PAN Card Verified',
        'Please verify details',
        "Father's Name",
        'Gender',

        // Personal Details (131-145)
        'Personal details',
        'Aadhaar verification skipped',
        'PAN Details Skipped',
        'Personal details submitted',
        'Not specified',
        'No PAN document submitted.',
        'Address:',
        'Submit PAN Details ',
        'Edit details ',
        'Submit address documents',
        'Submit address details',
        'Photo of voter ID, driving license, aadhaar card or ration card',
        'SUBMIT DOCUMENT PHOTO',
        'Document photo',
        'Front side',

        // Submit Address Documents (146-158)
        'Back side',
        'Take selfie',
        'Complete face should be visible and inside frame',
        'Sit straight and wear proper clothes',
        'No mask or helmet',
        'Select an option',
        'Select from gallery',
        'Take photo',
        'Invalid Document',
        'We detected an invalid photo.\n\nSelfies, PAN cards, or random gallery photos are not accepted. Please upload a clear photo of your Voter ID, Driving License, Aadhaar Card, or Ration Card.',
        'Verifying document type...',
        'Loading store information...',
        'Unable to load store details',
        'Please try again later',

        // Face Detection (159-167)
        'Detecting face...',
        'Face not detected',
        'Only one face allowed',
        'Move closer',
        'Move away',
        'Center your face',
        'Look straight',
        'Open your eyes',
        'Face Detected, Please Wait...',

        // Selfie Success (168-170)
        'Selfie Verified Successfully',
        'Your identity has been authenticated\nand uploaded securely.',

        // Selfie Camera Screen (171-174)
        'Take selfie',
        'Photo submitted',
        'Retake',
        'Selfie submitted successfully',

        // Payment Screen (175-195)
        'Make payment',
        'Pay full amount',
        'off',
        'POPULAR',
        'Pay now',
        'SELECT YOUR PLAN',
        'payment_init_failed',
        'delivery_boy_id_not_found',
        'payment_cancelled',
        'payment_failed',
        'external_wallet_selected',
        'plan_not_loaded',
        'phone_required',
        'store_selection_required',
        'registration_failed',
        'failed_to_get_id',
        'invalid_amount',
        'Full Payment',
        'Installment',
        'failed_to_load_plans',
        'error',

        // ==================== MISSING KEYS FOR SELFIE SUCCESS ====================
        'Photo submitted',
        'Selfie submitted successfully',
        'Photo submitted',
        'Selfie submitted successfully',

        // ==================== MORE OPTIONS SHEET (196-202) ====================
        'More options',
        'Logout',
        'Your progress will be saved',
        'Are you sure you want to logout?',
        'Cancel',
        'Logging out...',
        'logout_failed',
      ];



      final translations = await Future.wait(
          textsToTranslate.map((text) => translator.translate(text, to: targetLang)).toList()
      );

      print('✅ Translations received: ${translations.length}');

      // Build the translations map with all keys
      final Map<String, String> translatedMap = {
        // Language selection (0-2)
        'select_language': translations[0].text,
        'select_one': translations[1].text,
        'proceed': translations[2].text,

        // Login (3-16)
        'start_delivering': translations[3].text,
        'enter_mobile': translations[4].text,
        'continue': translations[5].text,
        'sign_in': translations[6].text,
        'login_or_create': translations[7].text,
        'enter_valid_phone': translations[8].text,
        'enter_valid_phone_hint': translations[9].text,
        'failed_send_otp': translations[10].text,
        'network_error': translations[11].text,
        'terms_conditions': translations[12].text,
        'terms_link': translations[13].text,
        'partner': translations[14].text,
        'tryeat': translations[15].text,
        'delivery_partner': translations[16].text,

        // OTP (17-25)
        'enter_otp': translations[17].text,
        'otp_sent_to': translations[18].text,
        'didnt_get_otp': translations[19].text,
        'resend_in': translations[20].text,
        'get_updates_whatsapp': translations[21].text,
        'submit': translations[22].text,
        'enter_valid_otp': translations[23].text,
        'invalid_otp': translations[24].text,
        'in': translations[25].text,

        // Vehicle (26-31)
        'select_vehicle': translations[26].text,
        'motorcycle': translations[27].text,
        'bicycle': translations[28].text,
        'electric_scooter': translations[29].text,
        'no_vehicle': translations[30].text,
        'no_vehicle_subtitle': translations[31].text,

        // City (32-40)
        'select_city': translations[32].text,
        'search_city': translations[33].text,
        'current_location': translations[34].text,
        'detecting_location': translations[35].text,
        'location_outside': translations[36].text,
        'please_select_city': translations[37].text,
        'all_cities': translations[38].text,
        'no_cities_found': translations[39].text,
        'retry': translations[40].text,

        // Store (41-45)
        'select_store': translations[41].text,
        'search_store': translations[42].text,
        'how_to_select_store': translations[43].text,
        'nearby_stores': translations[44].text,
        'recommended': translations[45].text,

        // Aadhaar (46-69)
        'submit_aadhaar': translations[46].text,
        'how_to_verify_aadhaar': translations[47].text,
        'benefits_of_aadhaar': translations[48].text,
        'id_verification_time': translations[49].text,
        'without_aadhaar': translations[50].text,
        'minutes': translations[51].text,
        'days': translations[52].text,
        'verify_your_aadhaar': translations[53].text,
        'skip_aadhaar_verification': translations[54].text,
        'aadhaar_not_verified': translations[55].text,
        'okay': translations[56].text,
        'skip_aadhaar': translations[57].text,
        'no_extra_benefits': translations[58].text,
        'are_you_sure': translations[59].text,
        'verify_aadhaar': translations[60].text,
        'skip': translations[61].text,
        'store_contact_info': translations[62].text,
        'store_manager': translations[63].text,
        'store_support_desk': translations[64].text,
        'go_to_store': translations[65].text,
        'need_help': translations[66].text,
        'no_dont_call': translations[67].text,
        'yes_call_support': translations[68].text,
        'want_to_call_support': translations[69].text,

        // Common (70-72)
        'next': translations[70].text,
        'help': translations[71].text,
        'submit_common': translations[72].text,

        // Aadhaar Verification (73-87)
        'aadhaar_verification': translations[73].text,
        'enter_aadhaar_details': translations[74].text,
        'aadhaar_number': translations[75].text,
        'enter_aadhaar_hint': translations[76].text,
        'aadhaar_linked_mobile': translations[77].text,
        'send_otp': translations[78].text,
        'otp': translations[79].text,
        'enter_otp_hint': translations[80].text,
        'otp_sent_to_aadhaar': translations[81].text,
        'complete_verification': translations[82].text,
        'seconds': translations[83].text,
        'disclaimer1': translations[84].text,
        'surepass': translations[85].text,
        'disclaimer2': translations[86].text,
        'terms_conditions_link': translations[87].text,

        // Submit OTP (88)
        'submit_otp': translations[88].text,

        // PAN Scanner (89-91)
        'scan_pan': translations[89].text,
        'place_pan_instruction': translations[90].text,
        'back': translations[91].text,

        // PAN Loading (92-99)
        'processing': translations[92].text,
        'extracting_pan': translations[93].text,
        'please_wait_processing': translations[94].text,
        'checking_quality': translations[95].text,
        'detecting_pan': translations[96].text,
        'extracting_text': translations[97].text,
        'validating_info': translations[98].text,
        'cancel': translations[99].text,

        // PAN Verify (100-103)
        'pan_details': translations[100].text,
        'pan_number': translations[101].text,
        'name': translations[102].text,
        'date_of_birth': translations[103].text,

        // Additional (104-107)
        'verify_continue': translations[104].text,
        'invalid_pan': translations[105].text,
        'enter_valid_pan': translations[106].text,
        'full_name': translations[107].text,

        // PAN Preview (108-113)
        'verify_pan_details': translations[108].text,
        'is_your_document_easy': translations[109].text,
        'make_sure_text': translations[110].text,
        'retake': translations[111].text,
        'saved_success': translations[112].text,
        'saving_error': translations[113].text,

        // PAN Verify Details (114-121)
        'skip_pan_verification': translations[114].text,
        'submit_pan_to_continue': translations[115].text,
        'save': translations[116].text,
        'edit': translations[117].text,
        'pan_card_verified': translations[118].text,
        'please_verify': translations[119].text,
        'fathers_name': translations[120].text,
        'gender': translations[121].text,

        // Personal Details (122-136)
        'personal_details': translations[122].text,
        'aadhaar_verification_skipped': translations[123].text,
        'pan_details_skipped': translations[124].text,
        'personal_details_submitted': translations[125].text,
        'not_specified': translations[126].text,
        'no_pan_submitted': translations[127].text,
        'address': translations[128].text,
        'submit_pan_details': translations[129].text,
        'edit_details': translations[130].text,
        'submit_address_documents': translations[131].text,
        'submit_address_details': translations[132].text,
        'photo_of_voter_id': translations[133].text,
        'submit_doc_photo': translations[134].text,
        'document_photo': translations[135].text,
        'front_side': translations[136].text,

        // Address Documents (137-150)
        'back_side': translations[137].text,
        'take_selfie': translations[138].text,
        'complete_face_visible': translations[139].text,
        'sit_straight': translations[140].text,
        'no_mask': translations[141].text,
        'select_option': translations[142].text,
        'select_from_gallery': translations[143].text,
        'take_photo': translations[144].text,
        'invalid_document': translations[145].text,
        'invalid_document_message': translations[146].text,
        'verifying_document': translations[147].text,
        'loading_store_info': translations[148].text,
        'unable_to_load': translations[149].text,
        'please_try_again': translations[150].text,

        // Face Detection (151-159)
        'detecting_face': translations[151].text,
        'face_not_detected': translations[152].text,
        'only_one_face': translations[153].text,
        'move_closer': translations[154].text,
        'move_away': translations[155].text,
        'center_face': translations[156].text,
        'look_straight': translations[157].text,
        'open_eyes': translations[158].text,
        'face_detected_wait': translations[159].text,

        // Selfie Success (160-161)
        'selfie_verified_successfully': translations[160].text,
        'identity_authenticated': translations[161].text,

        // Selfie Camera (162-165)
        'take_selfie': translations[162].text,
        'photo_submitted': translations[163].text,
        'retake': translations[164].text,
        'selfie_submitted_successfully': translations[165].text,

        // Payment (166-186)
        'make_payment': translations[166].text,
        'pay_full_amount': translations[167].text,
        'off': translations[168].text,
        'popular': translations[169].text,
        'pay_now': translations[170].text,
        'select_your_plan': translations[171].text,
        'payment_init_failed': translations[172].text,
        'delivery_boy_id_not_found': translations[173].text,
        'payment_cancelled': translations[174].text,
        'payment_failed': translations[175].text,
        'external_wallet_selected': translations[176].text,
        'plan_not_loaded': translations[177].text,
        'phone_required': translations[178].text,
        'store_selection_required': translations[179].text,
        'registration_failed': translations[180].text,
        'failed_to_get_id': translations[181].text,
        'invalid_amount': translations[182].text,
        'full_payment': translations[183].text,
        'installment': translations[184].text,
        'failed_to_load_plans': translations[185].text,
        'error': translations[186].text,

        'more_options': translations[187].text,
        'logout': translations[188].text,
        'progress_saved': translations[189].text,
        'logout_confirmation': translations[190].text,
        // 'cancel': translations[191].text,
        'logging_out': translations[191].text,
        'logout_failed': translations[192].text,
      };

      setState(() {
        _translatedTexts = translatedMap;
        _isLoading = false;
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(PrefKeys.translations, json.encode(translatedMap));
      await prefs.setString(PrefKeys.selectedLanguage, targetLang);

      print('✅ Saved ${translatedMap.keys.length} translations');
      print('📝 photo_submitted: ${translatedMap['photo_submitted']}');
      print('📝 selfie_submitted_successfully: ${translatedMap['selfie_submitted_successfully']}');
      print('📝 selfie_verified_successfully: ${translatedMap['selfie_verified_successfully']}');

    } catch (e) {
      print('❌ Translation error: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Translation failed: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;
    final secondaryTextColor = isDark ? Colors.white70 : Colors.black54;

    final selectLanguage = _translatedTexts?['select_language'] ?? 'Select language';
    final selectOne = _translatedTexts?['select_one'] ?? 'Select one from below';
    final proceed = _translatedTexts?['proceed'] ?? 'Proceed';

    const Color activeGreen = Color(0xFF00C853);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textColor),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                selectLanguage,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                selectOne,
                style: TextStyle(
                  fontSize: 16,
                  color: secondaryTextColor,
                  fontWeight: FontWeight.w400,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),

              Expanded(
                child: GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 2.2,
                  ),
                  itemCount: languages.length,
                  itemBuilder: (context, index) {
                    final language = languages[index];
                    final isSelected = _selectedLanguage == language.code;
                    final isEnglish = language.code == 'en';

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _isLoading
                            ? null
                            : () async {
                          setState(() {
                            _selectedLanguage = language.code;
                            _isProceedEnabled = true;
                          });
                          await _translateTexts(language.code);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? activeGreen.withOpacity(isDark ? 0.15 : 0.08)
                                : (isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade50),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? activeGreen
                                  : (isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                              width: isSelected ? 2 : 1.5,
                            ),
                            boxShadow: isSelected
                                ? [
                              BoxShadow(
                                color: activeGreen.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              )
                            ]
                                : [],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (!isEnglish) ...[
                                      Text(
                                        language.nativeName,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: isSelected ? activeGreen : textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                    ],
                                    Text(
                                      language.name,
                                      style: TextStyle(
                                        fontSize: isEnglish ? 18 : 13,
                                        fontWeight: isEnglish ? FontWeight.bold : FontWeight.w600,
                                        color: isEnglish
                                            ? (isSelected ? activeGreen : textColor)
                                            : secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? activeGreen
                                        : (isDark ? Colors.grey.shade600 : Colors.grey.shade400),
                                    width: 1.5,
                                  ),
                                ),
                                child: isSelected
                                    ? Center(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 12,
                                    height: 12,
                                    decoration: const BoxDecoration(
                                      color: activeGreen,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isProceedEnabled
                          ? AppTheme.primaryColor
                          : (isDark ? const Color(0xFF2C2C2C) : Colors.grey.shade200),
                      disabledBackgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.grey.shade200,
                      elevation: _isProceedEnabled ? 4 : 0,
                      shadowColor: AppTheme.primaryColor.withOpacity(0.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: (_isProceedEnabled && !_isLoading)
                        ? () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString(PrefKeys.selectedLanguage, _selectedLanguage!);

                      if (_translatedTexts != null) {
                        await prefs.setString(PrefKeys.translations, json.encode(_translatedTexts));
                      }

                      await Future.delayed(const Duration(milliseconds: 300));

                      if (mounted) {
                        Navigator.pushReplacementNamed(context, '/login');
                      }
                    }
                        : null,
                    child: _isLoading
                        ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                        : Text(
                      proceed,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: _isProceedEnabled
                            ? Colors.white
                            : (isDark ? Colors.grey[600] : Colors.grey.shade500),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LanguageModel {
  final String code;
  final String name;
  final String nativeName;

  LanguageModel({
    required this.code,
    required this.name,
    required this.nativeName,
  });
}