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
      final textsToTranslate = [
        // ==================== LANGUAGE SELECTION (0-2) ====================
        'Select language',
        'Select one from below',
        'Proceed',

        // ==================== LOGIN SCREEN (3-16) ====================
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

        // ==================== OTP SCREEN (17-25) ====================
        'Enter OTP',
        'OTP sent to',
        "Didn't get the OTP? Resend SMS",
        'Resend SMS in',
        'Get updates on Whatsapp',
        'Submit',
        'Please enter a valid 6-digit OTP',
        'Invalid OTP. Please try again.',
        'in',

        // ==================== VEHICLE SELECTION (26-31) ====================
        'Select vehicle',
        'Motorcycle',
        'Bicycle',
        'Electric scooter',
        "I don't have a vehicle",
        "No vehicle? We'll help!",

        // ==================== CITY SELECTION (32-40) ====================
        'Select city',
        'Search your work city',
        'CURRENT LOCATION',
        'Detecting your location...',
        'Location detected outside service areas',
        'Please select a city manually from the list below',
        'ALL CITIES',
        'No cities found',
        'Retry',

        // ==================== STORE SELECTION (41-45) ====================
        'Select store',
        'Search stores in your city',
        'How to Select\nStore?',
        'NEARBY STORES IN',
        'Recommended',

        // ==================== SUBMIT AADHAAR (46-68) ====================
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

        // ==================== COMMON (69-71) ====================
        'Next',
        'Help',
        'Submit',

        // ==================== AADHAAR VERIFICATION (72-86) ====================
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

        // ==================== SUBMIT OTP (87) ====================
        'Submit OTP',

        // ==================== PAN SCANNER (88-90) ====================
        'Scan PAN Card',
        'Place PAN on a flat surface. Hold camera still and capture picture',
        'Back',

        // ==================== PAN LOADING (91-98) ====================
        'Processing',
        'Extracting PAN details...',
        'Please wait while we process your image',
        'Checking image quality',
        'Detecting PAN card',
        'Extracting text',
        'Validating information',
        'Cancel',

        // ==================== PAN VERIFY (99-102) ====================
        'PAN Details',
        'PAN Number',
        'Name',
        'Date of Birth',

        // ==================== ADDITIONAL (103-106) ====================
        'Verify & Continue',
        'Invalid PAN format',
        'Please enter a valid PAN number',
        'Full Name',

        // ==================== PAN PREVIEW (107-112) ====================
        'Verify PAN details',
        'Is your document easy to read?',
        'Please make sure the text is clear and your entire document is visible',
        'Retake',
        'PAN details saved successfully!',
        'Error saving PAN details: ',

        // ==================== PAN VERIFY DETAILS (113-120) ====================
        'Skip PAN verification?',
        'Submit PAN document to continue onboarding',
        'Save',
        'Edit',
        'PAN Card Verified',
        'Please verify details',
        "Father's Name",
        'Gender',

        // ==================== PERSONAL DETAILS (121-135) ====================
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

        // ==================== ADDRESS DOCUMENTS (136-149) ====================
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

        // ==================== FACE DETECTION (150-158) ====================
        'Detecting face...',
        'Face not detected',
        'Only one face allowed',
        'Move closer',
        'Move away',
        'Center your face',
        'Look straight',
        'Open your eyes',
        'Face Detected, Please Wait...',

        // ==================== SELFIE SUCCESS (159-160) ====================
        'Selfie Verified Successfully',
        'Your identity has been authenticated\nand uploaded securely.',

        // ==================== SELFIE CAMERA (161-164) ====================
        'Take selfie',
        'Photo submitted',
        'Retake',
        'Selfie submitted successfully',

        // ==================== PAYMENT (165-185) ====================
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

        // ==================== MORE OPTIONS (186-192) ====================
        'More options',
        'Logout',
        'Your progress will be saved',
        'Are you sure you want to logout?',
        'Cancel',
        'Logging out...',
        'logout_failed',

        // ==================== REGISTRATION FORM SECTION TITLES (193-200) ====================
        'Registration Details',
        'Personal Information',
        'Login Credentials',
        'Address Information',
        'Vehicle Information',
        'Documents',
        'Bank Details',
        'Upload Documents',

        // ==================== REGISTRATION FORM FIELD LABELS (201-222) ====================
        'Full Name',
        'Username',
        'Email',
        'Mobile Number',
        'Alternate Number',
        'Joined Date',
        'Password',
        'Confirm Password',
        'Address',
        'Pincode',
        'City/District',
        'State',
        'Vehicle Type',
        'Vehicle Number',
        'Vehicle Model',
        'License Number',
        'License Expiry',
        'Aadhar Number',
        'Bank Name',
        'Account Number',
        'IFSC Code',
        'UPI ID',

        // ==================== REGISTRATION FORM FIELD HINTS (223-242) ====================
        'Enter full name',
        'Enter username',
        'Enter email address',
        'Enter mobile number',
        'Enter alternate number',
        'DD-MM-YYYY',
        'Enter password',
        'Confirm password',
        'Enter full address',
        'Enter 6-digit pincode',
        'City',
        'State',
        'e.g., MH-12-AB-1234',
        'e.g., Honda Activa',
        'Enter license number',
        'Enter Aadhar number',
        'Enter bank name',
        'Enter account number',
        'Enter IFSC code',
        'e.g., name@upi',

        // ==================== REGISTRATION FORM MESSAGES (243-258) ====================
        'Required field',
        'Passwords do not match',
        'Profile Photo',
        'ID Proof',
        'Driving License',
        'Click to upload photo\nJPG, PNG (Max 2MB)',
        'Click to upload ID proof\nJPG, PNG, PDF (Max 2MB)',
        'Click to upload license\nJPG, PNG, PDF (Max 2MB)',
        'Select Image Source',
        'Camera',
        'Gallery',
        'Uploaded successfully!',
        'Upload failed on server.',
        'Server error',
        'Failed to process image',
        'Unable to fetch city/state. Please check pincode.',
        'Network error while fetching pincode data.',
      ];

      final translations = await Future.wait(
          textsToTranslate.map((text) => translator.translate(text, to: targetLang)).toList()
      );

      print('✅ Translations received: ${translations.length}');

      final Map<String, String> translatedMap = {
        // ==================== LANGUAGE SELECTION (0-2) ====================
        'select_language': translations[0].text,
        'select_one': translations[1].text,
        'proceed': translations[2].text,

        // ==================== LOGIN (3-16) ====================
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

        // ==================== OTP (17-25) ====================
        'enter_otp': translations[17].text,
        'otp_sent_to': translations[18].text,
        'didnt_get_otp': translations[19].text,
        'resend_in': translations[20].text,
        'get_updates_whatsapp': translations[21].text,
        'submit': translations[22].text,
        'enter_valid_otp': translations[23].text,
        'invalid_otp': translations[24].text,
        'in': translations[25].text,

        // ==================== VEHICLE (26-31) ====================
        'select_vehicle': translations[26].text,
        'motorcycle': translations[27].text,
        'bicycle': translations[28].text,
        'electric_scooter': translations[29].text,
        'no_vehicle': translations[30].text,
        'no_vehicle_subtitle': translations[31].text,

        // ==================== CITY (32-40) ====================
        'select_city': translations[32].text,
        'search_city': translations[33].text,
        'current_location': translations[34].text,
        'detecting_location': translations[35].text,
        'location_outside': translations[36].text,
        'please_select_city': translations[37].text,
        'all_cities': translations[38].text,
        'no_cities_found': translations[39].text,
        'retry': translations[40].text,

        // ==================== STORE (41-45) ====================
        'select_store': translations[41].text,
        'search_store': translations[42].text,
        'how_to_select_store': translations[43].text,
        'nearby_stores': translations[44].text,
        'recommended': translations[45].text,

        // ==================== AADHAAR (46-68) ====================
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
        'no_extra_benefits': translations[57].text,
        'are_you_sure': translations[58].text,
        'verify_aadhaar': translations[59].text,
        'skip': translations[60].text,
        'store_contact_info': translations[61].text,
        'store_manager': translations[62].text,
        'store_support_desk': translations[63].text,
        'go_to_store': translations[64].text,
        'need_help': translations[65].text,
        'no_dont_call': translations[66].text,
        'yes_call_support': translations[67].text,
        'want_to_call_support': translations[68].text,

        // ==================== COMMON (69-71) ====================
        'next': translations[69].text,
        'help': translations[70].text,
        'submit_common': translations[71].text,

        // ==================== AADHAAR VERIFICATION (72-86) ====================
        'aadhaar_verification': translations[72].text,
        'enter_aadhaar_details': translations[73].text,
        'aadhaar_number': translations[74].text,
        'enter_aadhaar_hint': translations[75].text,
        'aadhaar_linked_mobile': translations[76].text,
        'send_otp': translations[77].text,
        'otp': translations[78].text,
        'enter_otp_hint': translations[79].text,
        'otp_sent_to_aadhaar': translations[80].text,
        'complete_verification': translations[81].text,
        'seconds': translations[82].text,
        'disclaimer1': translations[83].text,
        'surepass': translations[84].text,
        'disclaimer2': translations[85].text,
        'terms_conditions_link': translations[86].text,

        // ==================== SUBMIT OTP (87) ====================
        'submit_otp': translations[87].text,

        // ==================== PAN SCANNER (88-90) ====================
        'scan_pan': translations[88].text,
        'place_pan_instruction': translations[89].text,
        'back': translations[90].text,

        // ==================== PAN LOADING (91-98) ====================
        'processing': translations[91].text,
        'extracting_pan': translations[92].text,
        'please_wait_processing': translations[93].text,
        'checking_quality': translations[94].text,
        'detecting_pan': translations[95].text,
        'extracting_text': translations[96].text,
        'validating_info': translations[97].text,
        'cancel': translations[98].text,

        // ==================== PAN VERIFY (99-102) ====================
        'pan_details': translations[99].text,
        'pan_number': translations[100].text,
        'name': translations[101].text,
        'date_of_birth': translations[102].text,

        // ==================== ADDITIONAL (103-106) ====================
        'verify_continue': translations[103].text,
        'invalid_pan': translations[104].text,
        'enter_valid_pan': translations[105].text,
        'full_name': translations[106].text,

        // ==================== PAN PREVIEW (107-112) ====================
        'verify_pan_details': translations[107].text,
        'is_your_document_easy': translations[108].text,
        'make_sure_text': translations[109].text,
        'retake': translations[110].text,
        'saved_success': translations[111].text,
        'saving_error': translations[112].text,

        // ==================== PAN VERIFY DETAILS (113-120) ====================
        'skip_pan_verification': translations[113].text,
        'submit_pan_to_continue': translations[114].text,
        'save': translations[115].text,
        'edit': translations[116].text,
        'pan_card_verified': translations[117].text,
        'please_verify': translations[118].text,
        'fathers_name': translations[119].text,
        'gender': translations[120].text,

        // ==================== PERSONAL DETAILS (121-135) ====================
        'personal_details': translations[121].text,
        'aadhaar_verification_skipped': translations[122].text,
        'pan_details_skipped': translations[123].text,
        'personal_details_submitted': translations[124].text,
        'not_specified': translations[125].text,
        'no_pan_submitted': translations[126].text,
        'address': translations[127].text,
        'submit_pan_details': translations[128].text,
        'edit_details': translations[129].text,
        'submit_address_documents': translations[130].text,
        'submit_address_details': translations[131].text,
        'photo_of_voter_id': translations[132].text,
        'submit_doc_photo': translations[133].text,
        'document_photo': translations[134].text,
        'front_side': translations[135].text,

        // ==================== ADDRESS DOCUMENTS (136-149) ====================
        'back_side': translations[136].text,
        'take_selfie': translations[137].text,
        'complete_face_visible': translations[138].text,
        'sit_straight': translations[139].text,
        'no_mask': translations[140].text,
        'select_option': translations[141].text,
        'select_from_gallery': translations[142].text,
        'take_photo': translations[143].text,
        'invalid_document': translations[144].text,
        'invalid_document_message': translations[145].text,
        'verifying_document': translations[146].text,
        'loading_store_info': translations[147].text,
        'unable_to_load': translations[148].text,
        'please_try_again': translations[149].text,

        // ==================== FACE DETECTION (150-158) ====================
        'detecting_face': translations[150].text,
        'face_not_detected': translations[151].text,
        'only_one_face': translations[152].text,
        'move_closer': translations[153].text,
        'move_away': translations[154].text,
        'center_face': translations[155].text,
        'look_straight': translations[156].text,
        'open_eyes': translations[157].text,
        'face_detected_wait': translations[158].text,

        // ==================== SELFIE SUCCESS (159-160) ====================
        'selfie_verified_successfully': translations[159].text,
        'identity_authenticated': translations[160].text,

        // ==================== SELFIE CAMERA (161-164) ====================
        'take_selfie': translations[161].text,
        'photo_submitted': translations[162].text,
        'retake': translations[163].text,
        'selfie_submitted_successfully': translations[164].text,

        // ==================== PAYMENT (165-185) ====================
        'make_payment': translations[165].text,
        'pay_full_amount': translations[166].text,
        'off': translations[167].text,
        'popular': translations[168].text,
        'pay_now': translations[169].text,
        'select_your_plan': translations[170].text,
        'payment_init_failed': translations[171].text,
        'delivery_boy_id_not_found': translations[172].text,
        'payment_cancelled': translations[173].text,
        'payment_failed': translations[174].text,
        'external_wallet_selected': translations[175].text,
        'plan_not_loaded': translations[176].text,
        'phone_required': translations[177].text,
        'store_selection_required': translations[178].text,
        'registration_failed': translations[179].text,
        'failed_to_get_id': translations[180].text,
        'invalid_amount': translations[181].text,
        'full_payment': translations[182].text,
        'installment': translations[183].text,
        'failed_to_load_plans': translations[184].text,
        'error': translations[185].text,

        // ==================== MORE OPTIONS (186-192) ====================
        'more_options': translations[186].text,
        'logout': translations[187].text,
        'progress_saved': translations[188].text,
        'logout_confirmation': translations[189].text,
        'cancel': translations[190].text,
        'logging_out': translations[191].text,
        'logout_failed': translations[192].text,

        // ==================== REGISTRATION FORM SECTION TITLES (193-200) ====================
        'registration_form': translations[193].text,
        'personal_information': translations[194].text,
        'login_credentials': translations[195].text,
        'address_information': translations[196].text,
        'vehicle_information': translations[197].text,
        'documents': translations[198].text,
        'bank_details': translations[199].text,
        'upload_documents': translations[200].text,

        // ==================== REGISTRATION FORM FIELD LABELS (201-222) ====================
        'full_name': translations[201].text,
        'username': translations[202].text,
        'email': translations[203].text,
        'mobile_number': translations[204].text,
        'alternate_number': translations[205].text,
        'joined_date': translations[206].text,
        'password': translations[207].text,
        'confirm_password': translations[208].text,
        'address': translations[209].text,
        'pincode': translations[210].text,
        'city': translations[211].text,
        'state': translations[212].text,
        'vehicle_type': translations[213].text,
        'vehicle_number': translations[214].text,
        'vehicle_model': translations[215].text,
        'license_number': translations[216].text,
        'license_expiry': translations[217].text,
        'aadhaar_number': translations[218].text,
        'bank_name': translations[219].text,
        'account_number': translations[220].text,
        'ifsc_code': translations[221].text,
        'upi_id': translations[222].text,

        // ==================== REGISTRATION FORM FIELD HINTS (223-242) ====================
        'enter_full_name': translations[223].text,
        'enter_username': translations[224].text,
        'enter_email': translations[225].text,
        'enter_mobile_number': translations[226].text,
        'enter_alternate_number': translations[227].text,
        'date_format': translations[228].text,
        'enter_password': translations[229].text,
        'confirm_password_hint': translations[230].text,
        'enter_full_address': translations[231].text,
        'enter_pincode': translations[232].text,
        'city_hint': translations[233].text,
        'state_hint': translations[234].text,
        'vehicle_number_hint': translations[235].text,
        'vehicle_model_hint': translations[236].text,
        'enter_license_number': translations[237].text,
        'enter_aadhaar_number': translations[238].text,
        'enter_bank_name': translations[239].text,
        'enter_account_number': translations[240].text,
        'enter_ifsc_code': translations[241].text,
        'enter_upi_id': translations[242].text,

        // ==================== REGISTRATION FORM MESSAGES (243-258) ====================
        'required_field': translations[243].text,
        'password_mismatch': translations[244].text,
        'profile_photo': translations[245].text,
        'id_proof': translations[246].text,
        'driving_license': translations[247].text,
        'upload_photo_hint': translations[248].text,
        'upload_id_hint': translations[249].text,
        'upload_license_hint': translations[250].text,
        'select_image_source': translations[251].text,
        'camera': translations[252].text,
        'gallery': translations[253].text,
        'upload_success': translations[254].text,
        'upload_failed': translations[255].text,
        'server_error': translations[256].text,
        'upload_failed_process': translations[257].text,
        'pincode_error': translations[258].text,
        'network_error_fetch': translations[259].text,
      };

      setState(() {
        _translatedTexts = translatedMap;
        _isLoading = false;
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(PrefKeys.translations, json.encode(translatedMap));
      await prefs.setString(PrefKeys.selectedLanguage, targetLang);

      print('✅ Saved ${translatedMap.keys.length} translations');
      print('📝 full_name: ${translatedMap['full_name']}');
      print('📝 next: ${translatedMap['next']}');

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