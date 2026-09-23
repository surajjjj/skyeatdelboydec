import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:geolocator/geolocator.dart'; // Import geolocator to read GPS coordinates
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/pan_scanner/pan_scanner_screen.dart';
import 'dart:convert';

import 'package:url_launcher/url_launcher.dart';

import 'constants/pref_keys.dart';
import 'modelightanddark/theme_helper.dart';
import 'more_options_sheet.dar.dart';

const Color brandGreen = Color(0xFF00C853);
const Color darkBg = Color(0xFF121212);
const Color cardBg = Color(0xFF1E1E1E);


// Assuming you have these colors defined somewhere, if not, here they are:
const Color darkCardBg = Color(0xFF2C2C2C); // Unselected background
const Color selectedCardBg = Color(0xFF1C3A27); // Selected dark green background



// PrefKeys for SharedPreferences
// class PrefKeys {
//   static const String selectedLanguage = 'selected_language';
//   static const String translations = 'translations';
//   static const String regScreen = 'reg_screen';
//   static const String regPhone = 'reg_phone';
//   static const String regVehicle = 'reg_vehicle';
//   static const String regCity = 'reg_city';
//   static const String regStoreData = 'reg_storeData';
//   static const String isLoggedIn = 'is_logged_in';
//   static const String deliveryBoyData = 'delivery_boy_data';
// }

class VehicleSelectionScreen extends StatefulWidget {
  final String phoneNumber;
  const VehicleSelectionScreen({super.key, required this.phoneNumber});

  @override
  State<VehicleSelectionScreen> createState() => _VehicleSelectionScreenState();
}

class _VehicleSelectionScreenState extends State<VehicleSelectionScreen> {
  String? selectedVehicle = 'motorcycle';

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  final List<Map<String, dynamic>> vehicles = [
    {
      'id': 'motorcycle',
      'title': 'Motorcycle',
      'image': 'assets/images/Firstimage.png'
    },
    {
      'id': 'bicycle',
      'title': 'Bicycle',
      'image': 'assets/images/secondtryeat.png'
    },
    {
      'id': 'electric_scooter',
      'title': 'Electric scooter',
      'image': 'assets/images/thirdtyreat.png'
    },
    {
      'id': 'none',
      'title': 'I don\'t have a vehicle',
      'subtitle': 'No vehicle? We\'ll help!',
      'image': 'assets/images/fourthimage.png'
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    print('🔍 VehicleScreen - Loading translations');
    print('🔍 Raw data: $savedTranslations');

    if (savedTranslations != null) {
      try {
        final decoded = json.decode(savedTranslations);
        setState(() {
          _translatedTexts = Map<String, String>.from(decoded);
          _isLanguageLoaded = true;
        });
        print('✅ VehicleScreen - Translations loaded!');
        print('📝 select_vehicle: ${_translatedTexts?['select_vehicle']}');
      } catch (e) {
        print('❌ VehicleScreen - Error: $e');
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      print('⚠️ VehicleScreen - No translations found');
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF121212) : Colors.white;
    final appBarColor = isDark ? const Color(0xFF121212) : Colors.black;
    final cardBg = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final selectedBg = isDark ? const Color(0xFF1C3A27) : const Color(0xFFE8F5E9);
    final textColor = isDark ? Colors.white : Colors.black87;
    final subtitleColor = isDark ? Colors.grey[400] : Colors.grey[600];
    final imageBgColor = isDark ? Colors.grey[900] : Colors.white;
    final disabledBtnBg = isDark ? Colors.grey[700] : Colors.grey[400];
    final btnTextColor = isDark ? Colors.white : Colors.black;

    // Get translated texts
    final selectVehicle = _getTranslatedText('select_vehicle', 'Select vehicle');
    final next = _getTranslatedText('next', 'Next');
    final motorcycle = _getTranslatedText('motorcycle', 'Motorcycle');
    final bicycle = _getTranslatedText('bicycle', 'Bicycle');
    final electricScooter = _getTranslatedText('electric_scooter', 'Electric scooter');
    final noVehicle = _getTranslatedText('no_vehicle', 'I don\'t have a vehicle');
    final noVehicleSubtitle = _getTranslatedText('no_vehicle_subtitle', 'No vehicle? We\'ll help!');

    print('📝 VehicleScreen - selectVehicle: $selectVehicle');
    print('📝 VehicleScreen - motorcycle: $motorcycle');

    // Update vehicle titles with translations
    final translatedVehicles = vehicles.map((vehicle) {
      String title = vehicle['title'];
      if (vehicle['id'] == 'motorcycle') title = motorcycle;
      else if (vehicle['id'] == 'bicycle') title = bicycle;
      else if (vehicle['id'] == 'electric_scooter') title = electricScooter;
      else if (vehicle['id'] == 'none') title = noVehicle;

      return {
        ...vehicle,
        'title': title,
        'subtitle': vehicle['id'] == 'none' ? noVehicleSubtitle : vehicle['subtitle'],
      };
    }).toList();

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: appBarColor,
        title: Text(
          selectVehicle,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Color(0xFF7B51D3),
              shape: BoxShape.circle,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              MoreOptionsSheet.show(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: translatedVehicles.length,
              itemBuilder: (context, index) {
                final vehicle = translatedVehicles[index];
                final isSelected = selectedVehicle == vehicle['id'];

                return GestureDetector(
                  onTap: () => setState(() => selectedVehicle = vehicle['id']),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: isSelected ? selectedBg : cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? brandGreen : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          height: 110,
                          width: double.infinity,
                          color: imageBgColor,
                          child: Center(
                            child: Image.asset(
                              vehicle['image'],
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) => Center(
                                child: Text(
                                  'Image Missing',
                                  style: TextStyle(
                                    color: isDark ? Colors.white54 : Colors.red,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 18.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    vehicle['title'],
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (vehicle['subtitle'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4.0),
                                      child: Text(
                                        vehicle['subtitle'],
                                        style: TextStyle(
                                          color: subtitleColor,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Icon(
                                isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                color: brandGreen,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: selectedVehicle == null
                    ? null
                    : () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString(PrefKeys.regScreen, 'city');
                  await prefs.setString(PrefKeys.regVehicle, selectedVehicle!);
                  await prefs.setString(PrefKeys.regPhone, widget.phoneNumber);

                  if (mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DeliveryBoyRegistrationFormScreen(
                          phoneNumber: widget.phoneNumber,
                          vehicle: selectedVehicle!,
                        ),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandGreen,
                  disabledBackgroundColor: disabledBtnBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  next,
                  style: TextStyle(
                    color: btnTextColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// ==========================================
// 2. CITY SELECTION SCREEN (100% DYNAMIC LOCATION)
// ==========================================
// lib/city_selection_screen.dart

class City {
  final int id;
  final String cityName;
  final int status;
  final String createdAt;
  final String updatedAt;

  City({
    required this.id,
    required this.cityName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory City.fromJson(Map<String, dynamic> json) {
    return City(
      id: json['id'] ?? 0,
      cityName: json['city_name'] ?? '',
      status: json['status'] ?? 0,
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
    );
  }
}


class DeliveryBoyRegistrationFormScreen extends StatefulWidget {
  final String vehicle;
  final String phoneNumber;

  const DeliveryBoyRegistrationFormScreen({
    super.key,
    required this.vehicle,
    required this.phoneNumber
  });

  @override
  State<DeliveryBoyRegistrationFormScreen> createState() => _DeliveryBoyRegistrationFormScreenState();
}

class _DeliveryBoyRegistrationFormScreenState extends State<DeliveryBoyRegistrationFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers - Personal
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _altMobileCtrl = TextEditingController();
  final _joinedDateCtrl = TextEditingController();

  // Controllers - Login
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  // Controllers - Address
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();

  // Controllers - Vehicle
  final _vehicleTypeCtrl = TextEditingController();
  final _vehicleNumberCtrl = TextEditingController();
  final _vehicleModelCtrl = TextEditingController();

  // Controllers - Documents
  final _licenseNumCtrl = TextEditingController();
  final _licenseExpiryCtrl = TextEditingController();
  final _aadhaarCtrl = TextEditingController();

  // Controllers - Bank
  final _bankNameCtrl = TextEditingController();
  final _accNumberCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();

  bool _cityStateAutoFilled = false;
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  // File & Upload State Variables
  File? _profilePhotoFile;
  File? _idProofFile;
  File? _drivingLicenseFile;

  String? _profilePhotoPath;
  String? _idProofPath;
  String? _drivingLicensePath;

  final Map<String, bool> _isUploading = {
    'Profile_Photo': false,
    'ID_Proof': false,
    'Driving_License': false,
  };

  // ==================== FALLBACK TRANSLATIONS FOR ALL 8 LANGUAGES ====================
  final Map<String, Map<String, String>> _fallbackTranslations = {
    'hi': {
      'registration_form': 'पंजीकरण विवरण',
      'personal_information': 'व्यक्तिगत जानकारी',
      'login_credentials': 'लॉगिन विवरण',
      'address_information': 'पता विवरण',
      'vehicle_information': 'वाहन विवरण',
      'documents': 'दस्तावेज़',
      'bank_details': 'बैंक विवरण',
      'upload_documents': 'दस्तावेज़ अपलोड करें',
      'next': 'आगे',
      'full_name': 'पूरा नाम',
      'username': 'उपयोगकर्ता नाम',
      'email': 'ईमेल',
      'mobile_number': 'मोबाइल नंबर',
      'alternate_number': 'वैकल्पिक नंबर',
      'joined_date': 'शामिल होने की तारीख',
      'password': 'पासवर्ड',
      'confirm_password': 'पासवर्ड की पुष्टि करें',
      'address': 'पता',
      'pincode': 'पिन कोड',
      'city': 'शहर/जिला',
      'state': 'राज्य',
      'vehicle_type': 'वाहन का प्रकार',
      'vehicle_number': 'वाहन नंबर',
      'vehicle_model': 'वाहन मॉडल',
      'license_number': 'लाइसेंस नंबर',
      'license_expiry': 'लाइसेंस समाप्ति',
      'aadhaar_number': 'आधार नंबर',
      'bank_name': 'बैंक का नाम',
      'account_number': 'खाता नंबर',
      'ifsc_code': 'IFSC कोड',
      'upi_id': 'UPI आईडी',
      'profile_photo': 'प्रोफ़ाइल फोटो',
      'id_proof': 'पहचान प्रमाण',
      'driving_license': 'ड्राइविंग लाइसेंस',
      'required_field': 'आवश्यक फ़ील्ड',
      'password_mismatch': 'पासवर्ड मेल नहीं खाते',
      'upload_success': 'सफलतापूर्वक अपलोड हुआ!',
      'upload_failed': 'सर्वर पर अपलोड विफल हुआ।',
      'server_error': 'सर्वर त्रुटि',
      'upload_failed_process': 'इमेज प्रोसेस करने में विफल',
      'pincode_error': 'शहर/राज्य प्राप्त नहीं हो सका। कृपया पिनकोड जांचें।',
      'network_error_fetch': 'पिनकोड डेटा प्राप्त करते समय नेटवर्क त्रुटि।',
      'enter_full_name': 'पूरा नाम दर्ज करें',
      'enter_username': 'उपयोगकर्ता नाम दर्ज करें',
      'enter_email': 'ईमेल पता दर्ज करें',
      'enter_mobile_number': 'मोबाइल नंबर दर्ज करें',
      'enter_alternate_number': 'वैकल्पिक नंबर दर्ज करें',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'पासवर्ड दर्ज करें',
      'confirm_password_hint': 'पासवर्ड की पुष्टि करें',
      'enter_full_address': 'पूरा पता दर्ज करें',
      'enter_pincode': '6 अंकों का पिनकोड दर्ज करें',
      'city_hint': 'शहर',
      'state_hint': 'राज्य',
      'vehicle_number_hint': 'जैसे, MH-12-AB-1234',
      'vehicle_model_hint': 'जैसे, Honda Activa',
      'enter_license_number': 'लाइसेंस नंबर दर्ज करें',
      'enter_aadhaar_number': 'आधार नंबर दर्ज करें',
      'enter_bank_name': 'बैंक का नाम दर्ज करें',
      'enter_account_number': 'खाता नंबर दर्ज करें',
      'enter_ifsc_code': 'IFSC कोड दर्ज करें',
      'enter_upi_id': 'जैसे, name@upi',
      'upload_photo_hint': 'फोटो अपलोड करने के लिए क्लिक करें\nJPG, PNG (अधिकतम 2MB)',
      'upload_id_hint': 'पहचान प्रमाण अपलोड करने के लिए क्लिक करें\nJPG, PNG, PDF (अधिकतम 2MB)',
      'upload_license_hint': 'लाइसेंस अपलोड करने के लिए क्लिक करें\nJPG, PNG, PDF (अधिकतम 2MB)',
      'select_image_source': 'इमेज स्रोत चुनें',
      'camera': 'कैमरा',
      'gallery': 'गैलरी',
      'motorcycle': 'मोटरसाइकिल',
      'bicycle': 'साइकिल',
      'electric_scooter': 'इलेक्ट्रिक स्कूटर',
      'no_vehicle': 'मेरे पास वाहन नहीं है',
      'no_vehicle_subtitle': 'कोई वाहन नहीं? हम मदद करेंगे!',
    },
    'te': {
      'registration_form': 'నమోదు వివరాలు',
      'personal_information': 'వ్యక్తిగత సమాచారం',
      'login_credentials': 'లాగిన్ వివరాలు',
      'address_information': 'చిరునామా సమాచారం',
      'vehicle_information': 'వాహన సమాచారం',
      'documents': 'పత్రాలు',
      'bank_details': 'బ్యాంక్ వివరాలు',
      'upload_documents': 'పత్రాలను అప్‌లోడ్ చేయండి',
      'next': 'తదుపరి',
      'full_name': 'పూర్తి పేరు',
      'username': 'వినియోగదారు పేరు',
      'email': 'ఇమెయిల్',
      'mobile_number': 'మొబైల్ నంబర్',
      'alternate_number': 'ప్రత్యామ్నాయ నంబర్',
      'joined_date': 'చేరిన తేదీ',
      'password': 'పాస్‌వర్డ్',
      'confirm_password': 'పాస్‌వర్డ్ నిర్ధారించండి',
      'address': 'చిరునామా',
      'pincode': 'పిన్‌కోడ్',
      'city': 'నగరం/జిల్లా',
      'state': 'రాష్ట్రం',
      'vehicle_type': 'వాహనం రకం',
      'vehicle_number': 'వాహన నంబర్',
      'vehicle_model': 'వాహన మోడల్',
      'license_number': 'లైసెన్స్ నంబర్',
      'license_expiry': 'లైసెన్స్ గడువు',
      'aadhaar_number': 'ఆధార్ నంబర్',
      'bank_name': 'బ్యాంక్ పేరు',
      'account_number': 'ఖాతా నంబర్',
      'ifsc_code': 'IFSC కోడ్',
      'upi_id': 'UPI ID',
      'profile_photo': 'ప్రొఫైల్ ఫోటో',
      'id_proof': 'గుర్తింపు రుజువు',
      'driving_license': 'డ్రైవింగ్ లైసెన్స్',
      'required_field': 'అవసరమైన ఫీల్డ్',
      'password_mismatch': 'పాస్‌వర్డ్‌లు సరిపోలడం లేదు',
      'upload_success': 'విజయవంతంగా అప్‌లోడ్ చేయబడింది!',
      'upload_failed': 'సర్వర్‌లో అప్‌లోడ్ విఫలమైంది.',
      'server_error': 'సర్వర్ లోపం',
      'upload_failed_process': 'ఇమేజ్ ప్రాసెస్ చేయడంలో విఫలమైంది',
      'pincode_error': 'నగరం/రాష్ట్రం పొందలేకపోయింది. దయచేసి పిన్‌కోడ్ తనిఖీ చేయండి.',
      'network_error_fetch': 'పిన్‌కోడ్ డేటాను పొందడంలో నెట్‌వర్క్ లోపం.',
      'enter_full_name': 'పూర్తి పేరు నమోదు చేయండి',
      'enter_username': 'వినియోగదారు పేరు నమోదు చేయండి',
      'enter_email': 'ఇమెయిల్ చిరునామా నమోదు చేయండి',
      'enter_mobile_number': 'మొబైల్ నంబర్ నమోదు చేయండి',
      'enter_alternate_number': 'ప్రత్యామ్నాయ నంబర్ నమోదు చేయండి',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'పాస్‌వర్డ్ నమోదు చేయండి',
      'confirm_password_hint': 'పాస్‌వర్డ్ నిర్ధారించండి',
      'enter_full_address': 'పూర్తి చిరునామా నమోదు చేయండి',
      'enter_pincode': '6 అంకెల పిన్‌కోడ్ నమోదు చేయండి',
      'city_hint': 'నగరం',
      'state_hint': 'రాష్ట్రం',
      'vehicle_number_hint': 'ఉదా, MH-12-AB-1234',
      'vehicle_model_hint': 'ఉదా, Honda Activa',
      'enter_license_number': 'లైసెన్స్ నంబర్ నమోదు చేయండి',
      'enter_aadhaar_number': 'ఆధార్ నంబర్ నమోదు చేయండి',
      'enter_bank_name': 'బ్యాంక్ పేరు నమోదు చేయండి',
      'enter_account_number': 'ఖాతా నంబర్ నమోదు చేయండి',
      'enter_ifsc_code': 'IFSC కోడ్ నమోదు చేయండి',
      'enter_upi_id': 'ఉదా, name@upi',
      'upload_photo_hint': 'ఫోటో అప్‌లోడ్ చేయడానికి క్లిక్ చేయండి\nJPG, PNG (గరిష్టంగా 2MB)',
      'upload_id_hint': 'గుర్తింపు రుజువు అప్‌లోడ్ చేయడానికి క్లిక్ చేయండి\nJPG, PNG, PDF (గరిష్టంగా 2MB)',
      'upload_license_hint': 'లైసెన్స్ అప్‌లోడ్ చేయడానికి క్లిక్ చేయండి\nJPG, PNG, PDF (గరిష్టంగా 2MB)',
      'select_image_source': 'ఇమేజ్ మూలాన్ని ఎంచుకోండి',
      'camera': 'కెమెరా',
      'gallery': 'గ్యాలరీ',
      'motorcycle': 'మోటార్ సైకిల్',
      'bicycle': 'సైకిల్',
      'electric_scooter': 'ఎలక్ట్రిక్ స్కూటర్',
      'no_vehicle': 'నా దగ్గర వాహనం లేదు',
      'no_vehicle_subtitle': 'వాహనం లేదా? మేము సహాయం చేస్తాము!',
    },
    'kn': {
      'registration_form': 'ನೋಂದಣಿ ವಿವರಗಳು',
      'personal_information': 'ವೈಯಕ್ತಿಕ ಮಾಹಿತಿ',
      'login_credentials': 'ಲಾಗಿನ್ ವಿವರಗಳು',
      'address_information': 'ವಿಳಾಸ ಮಾಹಿತಿ',
      'vehicle_information': 'ವಾಹನ ಮಾಹಿತಿ',
      'documents': 'ದಾಖಲೆಗಳು',
      'bank_details': 'ಬ್ಯಾಂಕ್ ವಿವರಗಳು',
      'upload_documents': 'ದಾಖಲೆಗಳನ್ನು ಅಪ್‌ಲೋಡ್ ಮಾಡಿ',
      'next': 'ಮುಂದೆ',
      'full_name': 'ಪೂರ್ಣ ಹೆಸರು',
      'username': 'ಬಳಕೆದಾರ ಹೆಸರು',
      'email': 'ಇಮೇಲ್',
      'mobile_number': 'ಮೊಬೈಲ್ ಸಂಖ್ಯೆ',
      'alternate_number': 'ಪರ್ಯಾಯ ಸಂಖ್ಯೆ',
      'joined_date': 'ಸೇರಿದ ದಿನಾಂಕ',
      'password': 'ಪಾಸ್‌ವರ್ಡ್',
      'confirm_password': 'ಪಾಸ್‌ವರ್ಡ್ ದೃಢೀಕರಿಸಿ',
      'address': 'ವಿಳಾಸ',
      'pincode': 'ಪಿನ್‌ಕೋಡ್',
      'city': 'ನಗರ/ಜಿಲ್ಲೆ',
      'state': 'ರಾಜ್ಯ',
      'vehicle_type': 'ವಾಹನದ ಪ್ರಕಾರ',
      'vehicle_number': 'ವಾಹನ ಸಂಖ್ಯೆ',
      'vehicle_model': 'ವಾಹನ ಮಾದರಿ',
      'license_number': 'ಪರವಾನಗಿ ಸಂಖ್ಯೆ',
      'license_expiry': 'ಪರವಾನಗಿ ಅವಧಿ',
      'aadhaar_number': 'ಆಧಾರ್ ಸಂಖ್ಯೆ',
      'bank_name': 'ಬ್ಯಾಂಕ್ ಹೆಸರು',
      'account_number': 'ಖಾತೆ ಸಂಖ್ಯೆ',
      'ifsc_code': 'IFSC ಕೋಡ್',
      'upi_id': 'UPI ID',
      'profile_photo': 'ಪ್ರೊಫೈಲ್ ಫೋಟೋ',
      'id_proof': 'ಗುರುತಿನ ಪುರಾವೆ',
      'driving_license': 'ಚಾಲನಾ ಪರವಾನಗಿ',
      'required_field': 'ಅಗತ್ಯ ಕ್ಷೇತ್ರ',
      'password_mismatch': 'ಪಾಸ್‌ವರ್ಡ್‌ಗಳು ಹೊಂದಿಕೆಯಾಗುತ್ತಿಲ್ಲ',
      'upload_success': 'ಯಶಸ್ವಿಯಾಗಿ ಅಪ್‌ಲೋಡ್ ಮಾಡಲಾಗಿದೆ!',
      'upload_failed': 'ಸರ್ವರ್‌ನಲ್ಲಿ ಅಪ್‌ಲೋಡ್ ವಿಫಲವಾಗಿದೆ.',
      'server_error': 'ಸರ್ವರ್ ದೋಷ',
      'upload_failed_process': 'ಚಿತ್ರ ಪ್ರಕ್ರಿಯೆಗೊಳಿಸುವಲ್ಲಿ ವಿಫಲವಾಗಿದೆ',
      'pincode_error': 'ನಗರ/ರಾಜ್ಯವನ್ನು ಪಡೆಯಲು ಸಾಧ್ಯವಾಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಪಿನ್‌ಕೋಡ್ ಪರಿಶೀಲಿಸಿ.',
      'network_error_fetch': 'ಪಿನ್‌ಕೋಡ್ ಡೇಟಾ ಪಡೆಯುವಾಗ ನೆಟ್‌ವರ್ಕ್ ದೋಷ.',
      'enter_full_name': 'ಪೂರ್ಣ ಹೆಸರು ನಮೂದಿಸಿ',
      'enter_username': 'ಬಳಕೆದಾರ ಹೆಸರು ನಮೂದಿಸಿ',
      'enter_email': 'ಇಮೇಲ್ ವಿಳಾಸ ನಮೂದಿಸಿ',
      'enter_mobile_number': 'ಮೊಬೈಲ್ ಸಂಖ್ಯೆ ನಮೂದಿಸಿ',
      'enter_alternate_number': 'ಪರ್ಯಾಯ ಸಂಖ್ಯೆ ನಮೂದಿಸಿ',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'ಪಾಸ್‌ವರ್ಡ್ ನಮೂದಿಸಿ',
      'confirm_password_hint': 'ಪಾಸ್‌ವರ್ಡ್ ದೃಢೀಕರಿಸಿ',
      'enter_full_address': 'ಪೂರ್ಣ ವಿಳಾಸ ನಮೂದಿಸಿ',
      'enter_pincode': '6-ಅಂಕಿಯ ಪಿನ್‌ಕೋಡ್ ನಮೂದಿಸಿ',
      'city_hint': 'ನಗರ',
      'state_hint': 'ರಾಜ್ಯ',
      'vehicle_number_hint': 'ಉದಾ, MH-12-AB-1234',
      'vehicle_model_hint': 'ಉದಾ, Honda Activa',
      'enter_license_number': 'ಪರವಾನಗಿ ಸಂಖ್ಯೆ ನಮೂದಿಸಿ',
      'enter_aadhaar_number': 'ಆಧಾರ್ ಸಂಖ್ಯೆ ನಮೂದಿಸಿ',
      'enter_bank_name': 'ಬ್ಯಾಂಕ್ ಹೆಸರು ನಮೂದಿಸಿ',
      'enter_account_number': 'ಖಾತೆ ಸಂಖ್ಯೆ ನಮೂದಿಸಿ',
      'enter_ifsc_code': 'IFSC ಕೋಡ್ ನಮೂದಿಸಿ',
      'enter_upi_id': 'ಉದಾ, name@upi',
      'upload_photo_hint': 'ಫೋಟೋ ಅಪ್‌ಲೋಡ್ ಮಾಡಲು ಕ್ಲಿಕ್ ಮಾಡಿ\nJPG, PNG (ಗರಿಷ್ಠ 2MB)',
      'upload_id_hint': 'ಗುರುತಿನ ಪುರಾವೆ ಅಪ್‌ಲೋಡ್ ಮಾಡಲು ಕ್ಲಿಕ್ ಮಾಡಿ\nJPG, PNG, PDF (ಗರಿಷ್ಠ 2MB)',
      'upload_license_hint': 'ಪರವಾನಗಿ ಅಪ್‌ಲೋಡ್ ಮಾಡಲು ಕ್ಲಿಕ್ ಮಾಡಿ\nJPG, PNG, PDF (ಗರಿಷ್ಠ 2MB)',
      'select_image_source': 'ಚಿತ್ರ ಮೂಲವನ್ನು ಆಯ್ಕೆಮಾಡಿ',
      'camera': 'ಕ್ಯಾಮೆರಾ',
      'gallery': 'ಗ್ಯಾಲರಿ',
      'motorcycle': 'ಮೋಟಾರ್ ಸೈಕಲ್',
      'bicycle': 'ಸೈಕಲ್',
      'electric_scooter': 'ಎಲೆಕ್ಟ್ರಿಕ್ ಸ್ಕೂಟರ್',
      'no_vehicle': 'ನನ್ನ ಬಳಿ ವಾಹನವಿಲ್ಲ',
      'no_vehicle_subtitle': 'ವಾಹನವಿಲ್ಲವೇ? ನಾವು ಸಹಾಯ ಮಾಡುತ್ತೇವೆ!',
    },
    'ta': {
      'registration_form': 'பதிவு விவரங்கள்',
      'personal_information': 'தனிப்பட்ட தகவல்',
      'login_credentials': 'உள்நுழைவு விவரங்கள்',
      'address_information': 'முகவரி தகவல்',
      'vehicle_information': 'வாகன தகவல்',
      'documents': 'ஆவணங்கள்',
      'bank_details': 'வங்கி விவரங்கள்',
      'upload_documents': 'ஆவணங்களை பதிவேற்றவும்',
      'next': 'அடுத்து',
      'full_name': 'முழு பெயர்',
      'username': 'பயனர் பெயர்',
      'email': 'மின்னஞ்சல்',
      'mobile_number': 'மொபைல் எண்',
      'alternate_number': 'மாற்று எண்',
      'joined_date': 'சேர்ந்த தேதி',
      'password': 'கடவுச்சொல்',
      'confirm_password': 'கடவுச்சொல்லை உறுதிப்படுத்தவும்',
      'address': 'முகவரி',
      'pincode': 'அஞ்சல் குறியீடு',
      'city': 'நகரம்/மாவட்டம்',
      'state': 'மாநிலம்',
      'vehicle_type': 'வாகன வகை',
      'vehicle_number': 'வாகன எண்',
      'vehicle_model': 'வாகன மாடல்',
      'license_number': 'உரிம எண்',
      'license_expiry': 'உரிமம் காலாவதி',
      'aadhaar_number': 'ஆதார் எண்',
      'bank_name': 'வங்கி பெயர்',
      'account_number': 'கணக்கு எண்',
      'ifsc_code': 'IFSC குறியீடு',
      'upi_id': 'UPI ID',
      'profile_photo': 'சுயவிவரப் புகைப்படம்',
      'id_proof': 'அடையாளச் சான்று',
      'driving_license': 'ஓட்டுநர் உரிமம்',
      'required_field': 'தேவையான புலம்',
      'password_mismatch': 'கடவுச்சொற்கள் பொருந்தவில்லை',
      'upload_success': 'வெற்றிகரமாக பதிவேற்றப்பட்டது!',
      'upload_failed': 'சர்வரில் பதிவேற்றம் தோல்வியடைந்தது.',
      'server_error': 'சர்வர் பிழை',
      'upload_failed_process': 'படத்தை செயலாக்க முடியவில்லை',
      'pincode_error': 'நகரம்/மாநிலத்தை பெற முடியவில்லை. தயவுசெய்து அஞ்சல் குறியீட்டை சரிபார்க்கவும்.',
      'network_error_fetch': 'அஞ்சல் குறியீடு தரவைப் பெறும்போது நெட்வொர்க் பிழை.',
      'enter_full_name': 'முழு பெயரை உள்ளிடவும்',
      'enter_username': 'பயனர் பெயரை உள்ளிடவும்',
      'enter_email': 'மின்னஞ்சல் முகவரியை உள்ளிடவும்',
      'enter_mobile_number': 'மொபைல் எண்ணை உள்ளிடவும்',
      'enter_alternate_number': 'மாற்று எண்ணை உள்ளிடவும்',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'கடவுச்சொல்லை உள்ளிடவும்',
      'confirm_password_hint': 'கடவுச்சொல்லை உறுதிப்படுத்தவும்',
      'enter_full_address': 'முழு முகவரியை உள்ளிடவும்',
      'enter_pincode': '6 இலக்க அஞ்சல் குறியீட்டை உள்ளிடவும்',
      'city_hint': 'நகரம்',
      'state_hint': 'மாநிலம்',
      'vehicle_number_hint': 'எ.கா, MH-12-AB-1234',
      'vehicle_model_hint': 'எ.கா, Honda Activa',
      'enter_license_number': 'உரிம எண்ணை உள்ளிடவும்',
      'enter_aadhaar_number': 'ஆதார் எண்ணை உள்ளிடவும்',
      'enter_bank_name': 'வங்கி பெயரை உள்ளிடவும்',
      'enter_account_number': 'கணக்கு எண்ணை உள்ளிடவும்',
      'enter_ifsc_code': 'IFSC குறியீட்டை உள்ளிடவும்',
      'enter_upi_id': 'எ.கா, name@upi',
      'upload_photo_hint': 'புகைப்படத்தை பதிவேற்ற கிளிக் செய்யவும்\nJPG, PNG (அதிகபட்சம் 2MB)',
      'upload_id_hint': 'அடையாளச் சான்றை பதிவேற்ற கிளிக் செய்யவும்\nJPG, PNG, PDF (அதிகபட்சம் 2MB)',
      'upload_license_hint': 'உரிமத்தை பதிவேற்ற கிளிக் செய்யவும்\nJPG, PNG, PDF (அதிகபட்சம் 2MB)',
      'select_image_source': 'பட மூலத்தை தேர்ந்தெடுக்கவும்',
      'camera': 'கேமரா',
      'gallery': 'கேலரி',
      'motorcycle': 'மோட்டார் சைக்கிள்',
      'bicycle': 'சைக்கிள்',
      'electric_scooter': 'மின்சார ஸ்கூட்டர்',
      'no_vehicle': 'என்னிடம் வாகனம் இல்லை',
      'no_vehicle_subtitle': 'வாகனம் இல்லையா? நாங்கள் உதவுவோம்!',
    },
    'mr': {
      'registration_form': 'नोंदणी तपशील',
      'personal_information': 'वैयक्तिक माहिती',
      'login_credentials': 'लॉगिन तपशील',
      'address_information': 'पत्ता माहिती',
      'vehicle_information': 'वाहन माहिती',
      'documents': 'कागदपत्रे',
      'bank_details': 'बँक तपशील',
      'upload_documents': 'कागदपत्रे अपलोड करा',
      'next': 'पुढे',
      'full_name': 'पूर्ण नाव',
      'username': 'वापरकर्तानाव',
      'email': 'ईमेल',
      'mobile_number': 'मोबाईल नंबर',
      'alternate_number': 'पर्यायी नंबर',
      'joined_date': 'रुजू झाल्याची तारीख',
      'password': 'पासवर्ड',
      'confirm_password': 'पासवर्डची पुष्टी करा',
      'address': 'पत्ता',
      'pincode': 'पिनकोड',
      'city': 'शहर/जिल्हा',
      'state': 'राज्य',
      'vehicle_type': 'वाहनाचा प्रकार',
      'vehicle_number': 'वाहन क्रमांक',
      'vehicle_model': 'वाहन मॉडेल',
      'license_number': 'परवाना क्रमांक',
      'license_expiry': 'परवाना समाप्ती',
      'aadhaar_number': 'आधार क्रमांक',
      'bank_name': 'बँकेचे नाव',
      'account_number': 'खाते क्रमांक',
      'ifsc_code': 'IFSC कोड',
      'upi_id': 'UPI ID',
      'profile_photo': 'प्रोफाइल फोटो',
      'id_proof': 'ओळखपत्र',
      'driving_license': 'ड्रायव्हिंग लायसन्स',
      'required_field': 'आवश्यक फील्ड',
      'password_mismatch': 'पासवर्ड जुळत नाहीत',
      'upload_success': 'यशस्वीरित्या अपलोड झाले!',
      'upload_failed': 'सर्व्हरवर अपलोड अयशस्वी झाले.',
      'server_error': 'सर्व्हर त्रुटी',
      'upload_failed_process': 'इमेज प्रोसेस करण्यात अयशस्वी',
      'pincode_error': 'शहर/राज्य मिळू शकले नाही. कृपया पिनकोड तपासा.',
      'network_error_fetch': 'पिनकोड डेटा मिळवताना नेटवर्क त्रुटी.',
      'enter_full_name': 'पूर्ण नाव प्रविष्ट करा',
      'enter_username': 'वापरकर्तानाव प्रविष्ट करा',
      'enter_email': 'ईमेल पत्ता प्रविष्ट करा',
      'enter_mobile_number': 'मोबाईल नंबर प्रविष्ट करा',
      'enter_alternate_number': 'पर्यायी नंबर प्रविष्ट करा',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'पासवर्ड प्रविष्ट करा',
      'confirm_password_hint': 'पासवर्डची पुष्टी करा',
      'enter_full_address': 'पूर्ण पत्ता प्रविष्ट करा',
      'enter_pincode': '6-अंकी पिनकोड प्रविष्ट करा',
      'city_hint': 'शहर',
      'state_hint': 'राज्य',
      'vehicle_number_hint': 'उदा, MH-12-AB-1234',
      'vehicle_model_hint': 'उदा, Honda Activa',
      'enter_license_number': 'परवाना क्रमांक प्रविष्ट करा',
      'enter_aadhaar_number': 'आधार क्रमांक प्रविष्ट करा',
      'enter_bank_name': 'बँकेचे नाव प्रविष्ट करा',
      'enter_account_number': 'खाते क्रमांक प्रविष्ट करा',
      'enter_ifsc_code': 'IFSC कोड प्रविष्ट करा',
      'enter_upi_id': 'उदा, name@upi',
      'upload_photo_hint': 'फोटो अपलोड करण्यासाठी क्लिक करा\nJPG, PNG (कमाल 2MB)',
      'upload_id_hint': 'ओळखपत्र अपलोड करण्यासाठी क्लिक करा\nJPG, PNG, PDF (कमाल 2MB)',
      'upload_license_hint': 'लायसन्स अपलोड करण्यासाठी क्लिक करा\nJPG, PNG, PDF (कमाल 2MB)',
      'select_image_source': 'इमेज स्रोत निवडा',
      'camera': 'कॅमेरा',
      'gallery': 'गॅलरी',
      'motorcycle': 'मोटरसायकल',
      'bicycle': 'सायकल',
      'electric_scooter': 'इलेक्ट्रिक स्कूटर',
      'no_vehicle': 'माझ्याकडे वाहन नाही',
      'no_vehicle_subtitle': 'वाहन नाही? आम्ही मदत करू!',
    },
    'bn': {
      'registration_form': 'নিবন্ধন বিবরণ',
      'personal_information': 'ব্যক্তিগত তথ্য',
      'login_credentials': 'লগইন বিবরণ',
      'address_information': 'ঠিকানা তথ্য',
      'vehicle_information': 'যানবাহন তথ্য',
      'documents': 'নথিপত্র',
      'bank_details': 'ব্যাংক বিবরণ',
      'upload_documents': 'নথি আপলোড করুন',
      'next': 'পরবর্তী',
      'full_name': 'পূর্ণ নাম',
      'username': 'ব্যবহারকারীর নাম',
      'email': 'ইমেইল',
      'mobile_number': 'মোবাইল নম্বর',
      'alternate_number': 'বিকল্প নম্বর',
      'joined_date': 'যোগদানের তারিখ',
      'password': 'পাসওয়ার্ড',
      'confirm_password': 'পাসওয়ার্ড নিশ্চিত করুন',
      'address': 'ঠিকানা',
      'pincode': 'পিনকোড',
      'city': 'শহর/জেলা',
      'state': 'রাজ্য',
      'vehicle_type': 'যানবাহনের ধরন',
      'vehicle_number': 'গাড়ির নম্বর',
      'vehicle_model': 'গাড়ির মডেল',
      'license_number': 'লাইসেন্স নম্বর',
      'license_expiry': 'লাইসেন্সের মেয়াদ শেষ',
      'aadhaar_number': 'আধার নম্বর',
      'bank_name': 'ব্যাংকের নাম',
      'account_number': 'অ্যাকাউন্ট নম্বর',
      'ifsc_code': 'IFSC কোড',
      'upi_id': 'UPI ID',
      'profile_photo': 'প্রোফাইল ছবি',
      'id_proof': 'পরিচয়পত্র',
      'driving_license': 'ড্রাইভিং লাইসেন্স',
      'required_field': 'প্রয়োজনীয় ক্ষেত্র',
      'password_mismatch': 'পাসওয়ার্ড মিলছে না',
      'upload_success': 'সফলভাবে আপলোড হয়েছে!',
      'upload_failed': 'সার্ভারে আপলোড ব্যর্থ হয়েছে।',
      'server_error': 'সার্ভার ত্রুটি',
      'upload_failed_process': 'ইমেজ প্রসেস করতে ব্যর্থ হয়েছে',
      'pincode_error': 'শহর/রাজ্য পাওয়া যায়নি। অনুগ্রহ করে পিনকোড চেক করুন।',
      'network_error_fetch': 'পিনকোড ডেটা আনার সময় নেটওয়ার্ক ত্রুটি।',
      'enter_full_name': 'পূর্ণ নাম লিখুন',
      'enter_username': 'ব্যবহারকারীর নাম লিখুন',
      'enter_email': 'ইমেইল ঠিকানা লিখুন',
      'enter_mobile_number': 'মোবাইল নম্বর লিখুন',
      'enter_alternate_number': 'বিকল্প নম্বর লিখুন',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'পাসওয়ার্ড লিখুন',
      'confirm_password_hint': 'পাসওয়ার্ড নিশ্চিত করুন',
      'enter_full_address': 'পূর্ণ ঠিকানা লিখুন',
      'enter_pincode': '6-অঙ্কের পিনকোড লিখুন',
      'city_hint': 'শহর',
      'state_hint': 'রাজ্য',
      'vehicle_number_hint': 'যেমন, MH-12-AB-1234',
      'vehicle_model_hint': 'যেমন, Honda Activa',
      'enter_license_number': 'লাইসেন্স নম্বর লিখুন',
      'enter_aadhaar_number': 'আধার নম্বর লিখুন',
      'enter_bank_name': 'ব্যাংকের নাম লিখুন',
      'enter_account_number': 'অ্যাকাউন্ট নম্বর লিখুন',
      'enter_ifsc_code': 'IFSC কোড লিখুন',
      'enter_upi_id': 'যেমন, name@upi',
      'upload_photo_hint': 'ছবি আপলোড করতে ক্লিক করুন\nJPG, PNG (সর্বোচ্চ 2MB)',
      'upload_id_hint': 'পরিচয়পত্র আপলোড করতে ক্লিক করুন\nJPG, PNG, PDF (সর্বোচ্চ 2MB)',
      'upload_license_hint': 'লাইসেন্স আপলোড করতে ক্লিক করুন\nJPG, PNG, PDF (সর্বোচ্চ 2MB)',
      'select_image_source': 'ইমেজ উৎস নির্বাচন করুন',
      'camera': 'ক্যামেরা',
      'gallery': 'গ্যালারি',
      'motorcycle': 'মোটরসাইকেল',
      'bicycle': 'সাইকেল',
      'electric_scooter': 'ইলেকট্রিক স্কুটার',
      'no_vehicle': 'আমার কাছে গাড়ি নেই',
      'no_vehicle_subtitle': 'গাড়ি নেই? আমরা সাহায্য করব!',
    },
    'ml': {
      'registration_form': 'രജിസ്ട്രേഷൻ വിവരങ്ങൾ',
      'personal_information': 'വ്യക്തിഗത വിവരങ്ങൾ',
      'login_credentials': 'ലോഗിൻ വിവരങ്ങൾ',
      'address_information': 'വിലാസ വിവരങ്ങൾ',
      'vehicle_information': 'വാഹന വിവരങ്ങൾ',
      'documents': 'രേഖകൾ',
      'bank_details': 'ബാങ്ക് വിവരങ്ങൾ',
      'upload_documents': 'രേഖകൾ അപ്‌ലോഡ് ചെയ്യുക',
      'next': 'അടുത്തത്',
      'full_name': 'പൂർണ്ണ പേര്',
      'username': 'ഉപയോക്തൃനാമം',
      'email': 'ഇമെയിൽ',
      'mobile_number': 'മൊബൈൽ നമ്പർ',
      'alternate_number': 'ഇതര നമ്പർ',
      'joined_date': 'ചേർന്ന തീയതി',
      'password': 'പാസ്‌വേഡ്',
      'confirm_password': 'പാസ്‌വേഡ് സ്ഥിരീകരിക്കുക',
      'address': 'വിലാസം',
      'pincode': 'പിൻകോഡ്',
      'city': 'നഗരം/ജില്ല',
      'state': 'സംസ്ഥാനം',
      'vehicle_type': 'വാഹനത്തിന്റെ തരം',
      'vehicle_number': 'വാഹന നമ്പർ',
      'vehicle_model': 'വാഹന മോഡൽ',
      'license_number': 'ലൈസൻസ് നമ്പർ',
      'license_expiry': 'ലൈസൻസ് കാലാവധി',
      'aadhaar_number': 'ആധാർ നമ്പർ',
      'bank_name': 'ബാങ്കിന്റെ പേര്',
      'account_number': 'അക്കൗണ്ട് നമ്പർ',
      'ifsc_code': 'IFSC കോഡ്',
      'upi_id': 'UPI ID',
      'profile_photo': 'പ്രൊഫൈൽ ഫോട്ടോ',
      'id_proof': 'തിരിച്ചറിയൽ രേഖ',
      'driving_license': 'ഡ്രൈവിംഗ് ലൈസൻസ്',
      'required_field': 'ആവശ്യമായ ഫീൽഡ്',
      'password_mismatch': 'പാസ്‌വേഡുകൾ പൊരുത്തപ്പെടുന്നില്ല',
      'upload_success': 'വിജയകരമായി അപ്‌ലോഡ് ചെയ്തു!',
      'upload_failed': 'സെർവറിൽ അപ്‌ലോഡ് പരാജയപ്പെട്ടു.',
      'server_error': 'സെർവർ പിശക്',
      'upload_failed_process': 'ഇമേജ് പ്രോസസ് ചെയ്യുന്നതിൽ പരാജയപ്പെട്ടു',
      'pincode_error': 'നഗരം/സംസ്ഥാനം ലഭ്യമാക്കാൻ കഴിഞ്ഞില്ല. ദയവായി പിൻകോഡ് പരിശോധിക്കുക.',
      'network_error_fetch': 'പിൻകോഡ് ഡാറ്റ ലഭ്യമാക്കുമ്പോൾ നെറ്റ്‌വർക്ക് പിശക്.',
      'enter_full_name': 'പൂർണ്ണ പേര് നൽകുക',
      'enter_username': 'ഉപയോക്തൃനാമം നൽകുക',
      'enter_email': 'ഇമെയിൽ വിലാസം നൽകുക',
      'enter_mobile_number': 'മൊബൈൽ നമ്പർ നൽകുക',
      'enter_alternate_number': 'ഇതര നമ്പർ നൽകുക',
      'date_format': 'DD-MM-YYYY',
      'enter_password': 'പാസ്‌വേഡ് നൽകുക',
      'confirm_password_hint': 'പാസ്‌വേഡ് സ്ഥിരീകരിക്കുക',
      'enter_full_address': 'പൂർണ്ണ വിലാസം നൽകുക',
      'enter_pincode': '6-അക്ക പിൻകോഡ് നൽകുക',
      'city_hint': 'നഗരം',
      'state_hint': 'സംസ്ഥാനം',
      'vehicle_number_hint': 'ഉദാ, MH-12-AB-1234',
      'vehicle_model_hint': 'ഉദാ, Honda Activa',
      'enter_license_number': 'ലൈസൻസ് നമ്പർ നൽകുക',
      'enter_aadhaar_number': 'ആധാർ നമ്പർ നൽകുക',
      'enter_bank_name': 'ബാങ്കിന്റെ പേര് നൽകുക',
      'enter_account_number': 'അക്കൗണ്ട് നമ്പർ നൽകുക',
      'enter_ifsc_code': 'IFSC കോഡ് നൽകുക',
      'enter_upi_id': 'ഉദാ, name@upi',
      'upload_photo_hint': 'ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യാൻ ക്ലിക്ക് ചെയ്യുക\nJPG, PNG (പരമാവധി 2MB)',
      'upload_id_hint': 'തിരിച്ചറിയൽ രേഖ അപ്‌ലോഡ് ചെയ്യാൻ ക്ലിക്ക് ചെയ്യുക\nJPG, PNG, PDF (പരമാവധി 2MB)',
      'upload_license_hint': 'ലൈസൻസ് അപ്‌ലോഡ് ചെയ്യാൻ ക്ലിക്ക് ചെയ്യുക\nJPG, PNG, PDF (പരമാവധി 2MB)',
      'select_image_source': 'ഇമേജ് ഉറവിടം തിരഞ്ഞെടുക്കുക',
      'camera': 'ക്യാമറ',
      'gallery': 'ഗാലറി',
      'motorcycle': 'മോട്ടോർ സൈക്കിൾ',
      'bicycle': 'സൈക്കിൾ',
      'electric_scooter': 'ഇലക്ട്രിക് സ്കൂട്ടർ',
      'no_vehicle': 'എനിക്ക് വാഹനമില്ല',
      'no_vehicle_subtitle': 'വാഹനമില്ലേ? ഞങ്ങൾ സഹായിക്കാം!',
    },
  };

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _setInitialValues();
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _mobileCtrl.dispose();
    _altMobileCtrl.dispose();
    _joinedDateCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pincodeCtrl.dispose();
    _vehicleTypeCtrl.dispose();
    _vehicleNumberCtrl.dispose();
    _vehicleModelCtrl.dispose();
    _licenseNumCtrl.dispose();
    _licenseExpiryCtrl.dispose();
    _aadhaarCtrl.dispose();
    _bankNameCtrl.dispose();
    _accNumberCtrl.dispose();
    _ifscCtrl.dispose();
    _upiCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);
    String currentLanguage = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';

    Map<String, String>? loadedTranslations;

    if (savedTranslations != null) {
      try {
        loadedTranslations = Map<String, String>.from(json.decode(savedTranslations));
      } catch (_) {
        loadedTranslations = null;
      }
    }

    if (loadedTranslations != null) {
      bool hasRegistrationKeys = loadedTranslations.containsKey('registration_form') &&
          loadedTranslations.containsKey('full_name') &&
          loadedTranslations.containsKey('username');

      if (!hasRegistrationKeys && currentLanguage != 'en') {
        Map<String, String> mergedTranslations = Map.from(loadedTranslations);

        if (_fallbackTranslations.containsKey(currentLanguage)) {
          final fallback = _fallbackTranslations[currentLanguage]!;
          fallback.forEach((key, value) {
            if (!mergedTranslations.containsKey(key) || mergedTranslations[key]?.isEmpty == true) {
              mergedTranslations[key] = value;
            }
          });
        }

        setState(() {
          _translatedTexts = mergedTranslations;
          _isLanguageLoaded = true;
        });
        return;
      }
    }

    if (loadedTranslations == null && currentLanguage != 'en') {
      if (_fallbackTranslations.containsKey(currentLanguage)) {
        setState(() {
          _translatedTexts = _fallbackTranslations[currentLanguage];
          _isLanguageLoaded = true;
        });
        return;
      }
    }

    setState(() {
      _translatedTexts = loadedTranslations ?? {};
      _isLanguageLoaded = true;
    });
  }

  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      final value = _translatedTexts![key]!;
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  void _setInitialValues() {
    _mobileCtrl.text = widget.phoneNumber;
    final now = DateTime.now();
    _joinedDateCtrl.text = "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";

    switch (widget.vehicle) {
      case 'bicycle':
        _vehicleTypeCtrl.text = _getTranslatedText('bicycle', 'Bicycle');
        break;
      case 'electric_scooter':
        _vehicleTypeCtrl.text = _getTranslatedText('electric_scooter', 'Electric scooter');
        break;
      case 'none':
        _vehicleTypeCtrl.text = _getTranslatedText('no_vehicle', "I don't have a vehicle");
        break;
      case 'motorcycle':
      default:
        _vehicleTypeCtrl.text = _getTranslatedText('motorcycle', 'Motorcycle');
        break;
    }
  }

  Future<void> _handlePincodeChange(String value) async {
    if (value.length < 6 && _cityStateAutoFilled) {
      setState(() {
        _cityCtrl.clear();
        _stateCtrl.clear();
        _cityStateAutoFilled = false;
      });
      return;
    }

    if (value.length == 6) {
      try {
        final response = await http.get(Uri.parse('https://api.postalpincode.in/pincode/$value'));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data != null && data.isNotEmpty && data[0]['Status'] == 'Success') {
            final postOffices = data[0]['PostOffice'] as List;
            if (postOffices.isNotEmpty) {
              setState(() {
                _cityCtrl.text = postOffices[0]['District'] ?? '';
                _stateCtrl.text = postOffices[0]['State'] ?? '';
                _cityStateAutoFilled = true;
              });
            }
          } else {
            _showError(_getTranslatedText('pincode_error', 'Unable to fetch city/state. Please check pincode.'));
          }
        }
      } catch (_) {
        _showError(_getTranslatedText('network_error_fetch', 'Network error while fetching pincode data.'));
      }
    }
  }

  void _showError(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 2),
      ));
    }
  }

  Future<void> _selectDate(TextEditingController controller) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF00C853),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        controller.text = "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
      });
    }
  }

  Future<void> _showImagePickerBottomSheet(String docType) async {
    final isDark = ThemeHelper.isDarkMode(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                  _getTranslatedText('select_image_source', 'Select Image Source'),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black)
              ),
            ),
            ListTile(
              leading: Icon(Icons.camera_alt, color: isDark ? Colors.white70 : Colors.black87),
              title: Text(_getTranslatedText('camera', 'Camera'), style: TextStyle(color: isDark ? Colors.white : Colors.black)),
              onTap: () {
                Navigator.pop(context);
                _pickAndUploadImage(ImageSource.camera, docType);
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library, color: isDark ? Colors.white70 : Colors.black87),
              title: Text(_getTranslatedText('gallery', 'Gallery'), style: TextStyle(color: isDark ? Colors.white : Colors.black)),
              onTap: () {
                Navigator.pop(context);
                _pickAndUploadImage(ImageSource.gallery, docType);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndUploadImage(ImageSource source, String docType) async {
    try {
      final picker = ImagePicker();

      final pickedFile = await picker.pickImage(
        source: source,
        imageQuality: 30,
        maxWidth: 600,
        maxHeight: 600,
      );

      if (pickedFile != null) {
        File file = File(pickedFile.path);

        setState(() {
          if (docType == 'Profile_Photo') _profilePhotoFile = file;
          else if (docType == 'ID_Proof') _idProofFile = file;
          else if (docType == 'Driving_License') _drivingLicenseFile = file;

          _isUploading[docType] = true;
        });

        var request = http.MultipartRequest(
          'POST',
          Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
        );

        request.files.add(await http.MultipartFile.fromPath(docType, file.path));

        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success' && data['uploads'] != null) {
            String? uploadedPath = data['uploads'][docType];

            if (uploadedPath != null) {
              setState(() {
                if (docType == 'Profile_Photo') _profilePhotoPath = uploadedPath;
                else if (docType == 'ID_Proof') _idProofPath = uploadedPath;
                else if (docType == 'Driving_License') _drivingLicensePath = uploadedPath;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(_getTranslatedText('upload_success', 'Uploaded successfully!')),
                      backgroundColor: Colors.green
                  )
              );
            }
          } else {
            _showError(_getTranslatedText('upload_failed', 'Upload failed on server.'));
          }
        } else {
          _showError('${_getTranslatedText('server_error', 'Server error')}: ${response.statusCode}');
        }
      }
    } catch (e) {
      _showError('${_getTranslatedText('upload_failed_process', 'Failed to process image')}: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isUploading[docType] = false;
        });
      }
    }
  }

  void _onNextClicked() async {
    if (_formKey.currentState!.validate()) {

      // Document Check Validation
      if (_profilePhotoPath == null || _idProofPath == null || _drivingLicensePath == null) {
        _showError('Please upload all required documents (Profile Photo, ID Proof, Driving License).');
        return;
      }

      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('reg_full_name', _fullNameCtrl.text.trim());
      await prefs.setString('reg_username', _usernameCtrl.text.trim());
      await prefs.setString('reg_email', _emailCtrl.text.trim());
      await prefs.setString('reg_phone', _mobileCtrl.text.trim());
      await prefs.setString('reg_alt_mobile', _altMobileCtrl.text.trim());
      await prefs.setString('reg_address', _addressCtrl.text.trim());
      await prefs.setString('reg_city_name', _cityCtrl.text.trim());
      await prefs.setString('reg_state', _stateCtrl.text.trim());
      await prefs.setString('reg_pincode', _pincodeCtrl.text.trim());
      await prefs.setString('reg_vehicle_number', _vehicleNumberCtrl.text.trim());
      await prefs.setString('reg_vehicle_model', _vehicleModelCtrl.text.trim());
      await prefs.setString('reg_license_num', _licenseNumCtrl.text.trim());
      await prefs.setString('reg_license_expiry', _licenseExpiryCtrl.text.trim());
      await prefs.setString('reg_aadhaar', _aadhaarCtrl.text.trim());
      await prefs.setString('reg_bank_name', _bankNameCtrl.text.trim());
      await prefs.setString('reg_acc_number', _accNumberCtrl.text.trim());
      await prefs.setString('reg_ifsc', _ifscCtrl.text.trim());
      await prefs.setString('reg_upi', _upiCtrl.text.trim());
      await prefs.setString('reg_password', _passwordCtrl.text.trim());

      if (_profilePhotoPath != null) await prefs.setString('profile_photo_path', _profilePhotoPath!);
      if (_idProofPath != null) await prefs.setString('id_proof_path', _idProofPath!);
      if (_drivingLicensePath != null) await prefs.setString('driving_license_path', _drivingLicensePath!);

      await prefs.setString(PrefKeys.regScreen, 'city');
      final phone = prefs.getString(PrefKeys.regPhone) ?? widget.phoneNumber;

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => CitySelectionScreen(
              vehicle: widget.vehicle,
              phoneNumber: phone,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF00C853),
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);
    final cardColor = isDark ? const Color(0xFF2C2C2C) : Colors.white;
    final borderColor = isDark ? Colors.white12 : const Color(0xFFE5E7EB);
    final headingColor = isDark ? Colors.white : const Color(0xFF111827);
    final fieldBgColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6);

    // Get all translated texts
    final registrationForm = _getTranslatedText('registration_form', 'Registration Details');
    final personalInfo = _getTranslatedText('personal_information', 'Personal Information');
    final loginCredentials = _getTranslatedText('login_credentials', 'Login Credentials');
    final addressInfo = _getTranslatedText('address_information', 'Address Information');
    final vehicleInfo = _getTranslatedText('vehicle_information', 'Vehicle Information');
    final documents = _getTranslatedText('documents', 'Documents');
    final bankDetails = _getTranslatedText('bank_details', 'Bank Details');
    final uploadDocs = _getTranslatedText('upload_documents', 'Upload Documents');
    final next = _getTranslatedText('next', 'Next');

    // Field Labels
    final fullName = _getTranslatedText('full_name', 'Full Name');
    final username = _getTranslatedText('username', 'Username');
    final email = _getTranslatedText('email', 'Email');
    final mobileNumber = _getTranslatedText('mobile_number', 'Mobile Number');
    final alternateNumber = _getTranslatedText('alternate_number', 'Alternate Number');
    final joinedDate = _getTranslatedText('joined_date', 'Joined Date');
    final password = _getTranslatedText('password', 'Password');
    final confirmPassword = _getTranslatedText('confirm_password', 'Confirm Password');
    final address = _getTranslatedText('address', 'Address');
    final pincode = _getTranslatedText('pincode', 'Pincode');
    final city = _getTranslatedText('city', 'City/District');
    final state = _getTranslatedText('state', 'State');
    final vehicleType = _getTranslatedText('vehicle_type', 'Vehicle Type');
    final vehicleNumber = _getTranslatedText('vehicle_number', 'Vehicle Number');
    final vehicleModel = _getTranslatedText('vehicle_model', 'Vehicle Model');
    final licenseNumber = _getTranslatedText('license_number', 'License Number');
    final licenseExpiry = _getTranslatedText('license_expiry', 'License Expiry');
    final aadhaarNumber = _getTranslatedText('aadhaar_number', 'Aadhaar Number');
    final bankName = _getTranslatedText('bank_name', 'Bank Name');
    final accountNumber = _getTranslatedText('account_number', 'Account Number');
    final ifscCode = _getTranslatedText('ifsc_code', 'IFSC Code');
    final upiId = _getTranslatedText('upi_id', 'UPI ID');

    // Field Hints
    final enterFullName = _getTranslatedText('enter_full_name', 'Enter full name');
    final enterUsername = _getTranslatedText('enter_username', 'Enter username');
    final enterEmail = _getTranslatedText('enter_email', 'Enter email address');
    final enterMobileNumber = _getTranslatedText('enter_mobile_number', 'Enter mobile number');
    final enterAlternateNumber = _getTranslatedText('enter_alternate_number', 'Enter alternate number');
    final dateFormat = _getTranslatedText('date_format', 'DD-MM-YYYY');
    final enterPassword = _getTranslatedText('enter_password', 'Enter password');
    final confirmPasswordHint = _getTranslatedText('confirm_password_hint', 'Confirm password');
    final enterFullAddress = _getTranslatedText('enter_full_address', 'Enter full address');
    final enterPincode = _getTranslatedText('enter_pincode', 'Enter 6-digit pincode');
    final cityHint = _getTranslatedText('city_hint', 'City');
    final stateHint = _getTranslatedText('state_hint', 'State');
    final vehicleNumberHint = _getTranslatedText('vehicle_number_hint', 'e.g., MH-12-AB-1234');
    final vehicleModelHint = _getTranslatedText('vehicle_model_hint', 'e.g., Honda Activa');
    final enterLicenseNumber = _getTranslatedText('enter_license_number', 'Enter license number');
    final enterAadhaarNumber = _getTranslatedText('enter_aadhaar_number', 'Enter Aadhaar number');
    final enterBankName = _getTranslatedText('enter_bank_name', 'Enter bank name');
    final enterAccountNumber = _getTranslatedText('enter_account_number', 'Enter account number');
    final enterIfscCode = _getTranslatedText('enter_ifsc_code', 'Enter IFSC code');
    final enterUpiId = _getTranslatedText('enter_upi_id', 'e.g., name@upi');

    // Upload texts
    final profilePhoto = _getTranslatedText('profile_photo', 'Profile Photo');
    final idProof = _getTranslatedText('id_proof', 'ID Proof');
    final drivingLicense = _getTranslatedText('driving_license', 'Driving License');
    final uploadPhotoHint = _getTranslatedText('upload_photo_hint', 'Click to upload photo\nJPG, PNG (Max 2MB)');
    final uploadIdHint = _getTranslatedText('upload_id_hint', 'Click to upload ID proof\nJPG, PNG, PDF (Max 2MB)');
    final uploadLicenseHint = _getTranslatedText('upload_license_hint', 'Click to upload license\nJPG, PNG, PDF (Max 2MB)');

    // Messages
    final requiredField = _getTranslatedText('required_field', 'Required field');
    final passwordMismatch = _getTranslatedText('password_mismatch', 'Passwords do not match');

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(registrationForm, style: const TextStyle(color: Colors.white, fontSize: 18)),
        backgroundColor: isDark ? const Color(0xFF121212) : Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSection(
              title: personalInfo,
              icon: Icons.person_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _ResponsiveRow(
                  children: [
                    _buildField('$fullName *', enterFullName, _fullNameCtrl, fieldBgColor, required: true, requiredField: requiredField),
                    _buildField('$username *', enterUsername, _usernameCtrl, fieldBgColor, required: true, requiredField: requiredField),
                  ],
                ),
                _ResponsiveRow(
                  children: [
                    _buildField('$email *', enterEmail, _emailCtrl, fieldBgColor, required: true, requiredField: requiredField),
                    _buildField('$mobileNumber *', enterMobileNumber, _mobileCtrl, fieldBgColor, isNumber: true, required: true, maxLength: 10, requiredField: requiredField),
                  ],
                ),
                _ResponsiveRow(
                  children: [
                    _buildField('$alternateNumber *', enterAlternateNumber, _altMobileCtrl, fieldBgColor, isNumber: true, maxLength: 10, required: true, requiredField: requiredField),
                    _buildField('$joinedDate *', dateFormat, _joinedDateCtrl, fieldBgColor, readOnly: true, onTap: () => _selectDate(_joinedDateCtrl), required: true, requiredField: requiredField),
                  ],
                ),
              ],
            ),

            _buildSection(
              title: loginCredentials,
              icon: Icons.lock_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _ResponsiveRow(
                  children: [
                    _buildPasswordField('$password *', enterPassword, _passwordCtrl, _obscurePassword, () => setState(() => _obscurePassword = !_obscurePassword), fieldBgColor, requiredField: requiredField),
                    _buildPasswordField('$confirmPassword *', confirmPasswordHint, _confirmPasswordCtrl, _obscureConfirm, () => setState(() => _obscureConfirm = !_obscureConfirm), fieldBgColor, isConfirm: true, requiredField: requiredField, passwordMismatch: passwordMismatch),
                  ],
                ),
              ],
            ),

            _buildSection(
              title: addressInfo,
              icon: Icons.location_on_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _buildField('$address *', enterFullAddress, _addressCtrl, fieldBgColor, maxLines: 3, required: true, requiredField: requiredField),
                const SizedBox(height: 12),
                _ResponsiveRow(
                  children: [
                    _buildField('$pincode *', enterPincode, _pincodeCtrl, fieldBgColor, isNumber: true, onChange: _handlePincodeChange, maxLength: 6, required: true, requiredField: requiredField),
                    _buildField('$city *', cityHint, _cityCtrl, fieldBgColor, required: true, requiredField: requiredField),
                    _buildField('$state *', stateHint, _stateCtrl, fieldBgColor, required: true, requiredField: requiredField),
                  ],
                ),
              ],
            ),

            _buildSection(
              title: vehicleInfo,
              icon: Icons.motorcycle_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _ResponsiveRow(
                  children: [
                    _buildField('$vehicleType *', '', _vehicleTypeCtrl, fieldBgColor, readOnly: true, required: true, requiredField: requiredField),
                    _buildField(vehicleNumber, vehicleNumberHint, _vehicleNumberCtrl, fieldBgColor, required: widget.vehicle != 'none', requiredField: requiredField),
                    _buildField(vehicleModel, vehicleModelHint, _vehicleModelCtrl, fieldBgColor, required: widget.vehicle != 'none', requiredField: requiredField),
                  ],
                ),
              ],
            ),

            _buildSection(
              title: documents,
              icon: Icons.badge_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _ResponsiveRow(
                  children: [
                    _buildField('$licenseNumber *', enterLicenseNumber, _licenseNumCtrl, fieldBgColor, required: true, requiredField: requiredField),
                    _buildField('$licenseExpiry *', dateFormat, _licenseExpiryCtrl, fieldBgColor, readOnly: true, onTap: () => _selectDate(_licenseExpiryCtrl), required: true, requiredField: requiredField),
                  ],
                ),
                _ResponsiveRow(
                  children: [
                    _buildField('$aadhaarNumber *', enterAadhaarNumber, _aadhaarCtrl, fieldBgColor, isNumber: true, maxLength: 12, required: true, requiredField: requiredField),
                  ],
                ),
              ],
            ),

            _buildSection(
              title: bankDetails,
              icon: Icons.account_balance_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _ResponsiveRow(
                  children: [
                    _buildField('$bankName *', enterBankName, _bankNameCtrl, fieldBgColor, required: true, requiredField: requiredField),
                    _buildField('$accountNumber *', enterAccountNumber, _accNumberCtrl, fieldBgColor, isNumber: true, required: true, requiredField: requiredField),
                  ],
                ),
                _ResponsiveRow(
                  children: [
                    _buildField('$ifscCode *', enterIfscCode, _ifscCtrl, fieldBgColor, textCapitalization: TextCapitalization.characters, required: true, requiredField: requiredField),
                    _buildField('$upiId *', enterUpiId, _upiCtrl, fieldBgColor, required: true, requiredField: requiredField),
                  ],
                ),
              ],
            ),

            _buildSection(
              title: uploadDocs,
              icon: Icons.upload_file_rounded,
              cardColor: cardColor,
              headingColor: headingColor,
              borderColor: borderColor,
              fieldBgColor: fieldBgColor,
              children: [
                _ResponsiveRow(
                  children: [
                    // ✅ Added '*' to the titles so the user knows they are mandatory
                    _buildUploadBox('$profilePhoto *', uploadPhotoHint, Icons.person_outline_rounded, isDark, 'Profile_Photo'),
                    _buildUploadBox('$idProof *', uploadIdHint, Icons.badge_outlined, isDark, 'ID_Proof'),
                    _buildUploadBox('$drivingLicense *', uploadLicenseHint, Icons.drive_eta_outlined, isDark, 'Driving_License'),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _onNextClicked,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00C853),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(next, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required Color cardColor,
    required Color headingColor,
    required Color borderColor,
    required Color fieldBgColor,
    required List<Widget> children
  }) {
    final isDark = ThemeHelper.isDarkMode(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 1.0),
          boxShadow: isDark ? [] : [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ]
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: const Color(0xFF00C853).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)
                ),
                child: Icon(icon, color: const Color(0xFF00C853), size: 20),
              ),
              const SizedBox(width: 12),
              Text(title, style: TextStyle(color: headingColor, fontSize: 17, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }

  Widget _buildField(
      String label,
      String hint,
      TextEditingController controller,
      Color fieldBgColor, {
        bool isNumber = false,
        bool required = false,
        bool readOnly = false,
        VoidCallback? onTap,
        int? maxLength,
        void Function(String)? onChange,
        int maxLines = 1,
        TextCapitalization textCapitalization = TextCapitalization.none,
        String requiredField = 'Required field',
      }) {
    final isDark = ThemeHelper.isDarkMode(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: isDark ? Colors.grey.shade400 : const Color(0xFF4B5563), fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            keyboardType: isNumber ? TextInputType.number : TextInputType.text,
            readOnly: readOnly,
            onTap: onTap,
            maxLength: maxLength,
            maxLines: maxLines,
            onChanged: onChange,
            textCapitalization: textCapitalization,
            style: TextStyle(color: ThemeHelper.getTextColor(context), fontSize: 15),
            inputFormatters: isNumber ? [FilteringTextInputFormatter.digitsOnly] : [],
            validator: (value) {
              if (required && (value == null || value.trim().isEmpty)) {
                return requiredField;
              }
              if (isNumber && maxLength == 10 && value != null && value.trim().isNotEmpty && value.trim().length < 10) {
                return 'Enter a valid 10-digit number';
              }
              return null;
            },
            decoration: InputDecoration(
              counterText: "",
              hintText: hint,
              hintStyle: TextStyle(color: ThemeHelper.getHintTextColor(context), fontSize: 14),
              filled: true,
              fillColor: fieldBgColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF00C853), width: 1.5)),
              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.0)),
              focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.5)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField(
      String label,
      String hint,
      TextEditingController controller,
      bool obscureText,
      VoidCallback onToggle,
      Color fieldBgColor, {
        bool isConfirm = false,
        String requiredField = 'Required field',
        String passwordMismatch = 'Passwords do not match',
      }) {
    final isDark = ThemeHelper.isDarkMode(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: isDark ? Colors.grey.shade400 : const Color(0xFF4B5563), fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            obscureText: obscureText,
            style: TextStyle(color: ThemeHelper.getTextColor(context), fontSize: 15),
            validator: (value) {
              if (value == null || value.isEmpty) return requiredField;
              if (isConfirm && value != _passwordCtrl.text) return passwordMismatch;
              return null;
            },
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: ThemeHelper.getHintTextColor(context), fontSize: 14),
              filled: true,
              fillColor: fieldBgColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF00C853), width: 1.5)),
              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.0)),
              focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.5)),
              suffixIcon: IconButton(
                icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.grey),
                onPressed: onToggle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadBox(String title, String subtitle, IconData icon, bool isDark, String docType) {
    File? currentFile;
    if (docType == 'Profile_Photo') currentFile = _profilePhotoFile;
    else if (docType == 'ID_Proof') currentFile = _idProofFile;
    else if (docType == 'Driving_License') currentFile = _drivingLicenseFile;

    bool isUploading = _isUploading[docType] ?? false;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: isDark ? Colors.grey.shade300 : const Color(0xFF4B5563), fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          InkWell(
            onTap: isUploading ? null : () => _showImagePickerBottomSheet(docType),
            child: Container(
              width: double.infinity,
              height: 140,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: isDark ? Colors.white24 : const Color(0xFFD1D5DB), style: BorderStyle.solid, width: 1.0),
              ),
              child: isUploading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C853)))
                  : currentFile != null
                  ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(currentFile, width: double.infinity, height: 140, fit: BoxFit.cover),
              )
                  : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.grey.shade500, size: 32),
                  const SizedBox(height: 12),
                  Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.4)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
class _ResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  const _ResponsiveRow({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children.map((e) => Expanded(child: Padding(padding: const EdgeInsets.only(right: 16), child: e))).toList(),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
      },
    );
  }
}


// class DeliveryBoyRegistrationFormScreen extends StatefulWidget {
//   final String vehicle;
//   final String phoneNumber;
//
//   const DeliveryBoyRegistrationFormScreen({
//     super.key,
//     required this.vehicle,
//     required this.phoneNumber
//   });
//
//   @override
//   State<DeliveryBoyRegistrationFormScreen> createState() => _DeliveryBoyRegistrationFormScreenState();
// }
//
// class _DeliveryBoyRegistrationFormScreenState extends State<DeliveryBoyRegistrationFormScreen> {
//   final _formKey = GlobalKey<FormState>();
//
//   // Controllers - Personal
//   final _fullNameCtrl = TextEditingController();
//   final _usernameCtrl = TextEditingController();
//   final _emailCtrl = TextEditingController();
//   final _mobileCtrl = TextEditingController();
//   final _altMobileCtrl = TextEditingController();
//   final _joinedDateCtrl = TextEditingController();
//
//   // Controllers - Login
//   final _passwordCtrl = TextEditingController();
//   final _confirmPasswordCtrl = TextEditingController();
//   bool _obscurePassword = true;
//   bool _obscureConfirm = true;
//
//   // Controllers - Address
//   final _addressCtrl = TextEditingController();
//   final _cityCtrl = TextEditingController();
//   final _stateCtrl = TextEditingController();
//   final _pincodeCtrl = TextEditingController();
//
//   // Controllers - Vehicle
//   final _vehicleTypeCtrl = TextEditingController();
//   final _vehicleNumberCtrl = TextEditingController();
//   final _vehicleModelCtrl = TextEditingController();
//
//   // Controllers - Documents
//   final _licenseNumCtrl = TextEditingController();
//   final _licenseExpiryCtrl = TextEditingController();
//   final _aadhaarCtrl = TextEditingController();
//
//   // Controllers - Bank
//   final _bankNameCtrl = TextEditingController();
//   final _accNumberCtrl = TextEditingController();
//   final _ifscCtrl = TextEditingController();
//   final _upiCtrl = TextEditingController();
//
//   bool _cityStateAutoFilled = false;
//   Map<String, String>? _translatedTexts;
//
//   // ==========================================
//   // ADDED: File & Upload State Variables
//   // ==========================================
//   File? _profilePhotoFile;
//   File? _idProofFile;
//   File? _drivingLicenseFile;
//
//   String? _profilePhotoPath;
//   String? _idProofPath;
//   String? _drivingLicensePath;
//
//   final Map<String, bool> _isUploading = {
//     'Profile_Photo': false,
//     'ID_Proof': false,
//     'Driving_License': false,
//   };
//
//   @override
//   void initState() {
//     super.initState();
//     _loadLanguage();
//     _setInitialValues();
//   }
//
//   @override
//   void dispose() {
//     _fullNameCtrl.dispose();
//     _usernameCtrl.dispose();
//     _emailCtrl.dispose();
//     _mobileCtrl.dispose();
//     _altMobileCtrl.dispose();
//     _joinedDateCtrl.dispose();
//     _passwordCtrl.dispose();
//     _confirmPasswordCtrl.dispose();
//     _addressCtrl.dispose();
//     _cityCtrl.dispose();
//     _stateCtrl.dispose();
//     _pincodeCtrl.dispose();
//     _vehicleTypeCtrl.dispose();
//     _vehicleNumberCtrl.dispose();
//     _vehicleModelCtrl.dispose();
//     _licenseNumCtrl.dispose();
//     _licenseExpiryCtrl.dispose();
//     _aadhaarCtrl.dispose();
//     _bankNameCtrl.dispose();
//     _accNumberCtrl.dispose();
//     _ifscCtrl.dispose();
//     _upiCtrl.dispose();
//     super.dispose();
//   }
//
//   Future<void> _loadLanguage() async {
//     final prefs = await SharedPreferences.getInstance();
//     final savedTranslations = prefs.getString(PrefKeys.translations);
//     if (savedTranslations != null) {
//       try {
//         setState(() {
//           _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
//         });
//       } catch (_) {}
//     }
//   }
//
//   String _getTranslatedText(String key, String fallback) {
//     return _translatedTexts?[key] ?? fallback;
//   }
//
//   void _setInitialValues() {
//     _mobileCtrl.text = widget.phoneNumber;
//     final now = DateTime.now();
//     _joinedDateCtrl.text = "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";
//
//     switch (widget.vehicle) {
//       case 'bicycle':
//         _vehicleTypeCtrl.text = 'Bicycle';
//         break;
//       case 'electric_scooter':
//         _vehicleTypeCtrl.text = 'Electric scooter';
//         break;
//       case 'none':
//         _vehicleTypeCtrl.text = "I don't have a vehicle";
//         break;
//       case 'motorcycle':
//       default:
//         _vehicleTypeCtrl.text = 'Motorcycle';
//         break;
//     }
//   }
//
//   Future<void> _handlePincodeChange(String value) async {
//     if (value.length < 6 && _cityStateAutoFilled) {
//       setState(() {
//         _cityCtrl.clear();
//         _stateCtrl.clear();
//         _cityStateAutoFilled = false;
//       });
//       return;
//     }
//
//     if (value.length == 6) {
//       try {
//         final response = await http.get(Uri.parse('https://api.postalpincode.in/pincode/$value'));
//         if (response.statusCode == 200) {
//           final data = json.decode(response.body);
//           if (data != null && data.isNotEmpty && data[0]['Status'] == 'Success') {
//             final postOffices = data[0]['PostOffice'] as List;
//             if (postOffices.isNotEmpty) {
//               setState(() {
//                 _cityCtrl.text = postOffices[0]['District'] ?? '';
//                 _stateCtrl.text = postOffices[0]['State'] ?? '';
//                 _cityStateAutoFilled = true;
//               });
//             }
//           } else {
//             _showError('Unable to fetch city/state. Please check pincode.');
//           }
//         }
//       } catch (_) {
//         _showError('Network error while fetching pincode data.');
//       }
//     }
//   }
//
//   void _showError(String msg) {
//     if (mounted) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(
//         content: Text(msg),
//         backgroundColor: Colors.red,
//         duration: const Duration(seconds: 2),
//       ));
//     }
//   }
//
//   Future<void> _selectDate(TextEditingController controller) async {
//     final DateTime? picked = await showDatePicker(
//       context: context,
//       initialDate: DateTime.now(),
//       firstDate: DateTime(1900),
//       lastDate: DateTime(2101),
//       builder: (context, child) {
//         return Theme(
//           data: Theme.of(context).copyWith(
//             colorScheme: const ColorScheme.light(
//               primary: Color(0xFF00C853),
//             ),
//           ),
//           child: child!,
//         );
//       },
//     );
//     if (picked != null) {
//       setState(() {
//         controller.text = "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
//       });
//     }
//   }
//
//   // ==========================================
//   // ADDED: IMAGE PICKER & UPLOAD LOGIC
//   // ==========================================
//   Future<void> _showImagePickerBottomSheet(String docType) async {
//     final isDark = ThemeHelper.isDarkMode(context);
//     showModalBottomSheet(
//       context: context,
//       backgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.white,
//       shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
//       builder: (context) => SafeArea(
//         child: Wrap(
//           children: [
//             Padding(
//               padding: const EdgeInsets.all(16.0),
//               child: Text('Select Image Source', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black)),
//             ),
//             ListTile(
//               leading: Icon(Icons.camera_alt, color: isDark ? Colors.white70 : Colors.black87),
//               title: Text('Camera', style: TextStyle(color: isDark ? Colors.white : Colors.black)),
//               onTap: () {
//                 Navigator.pop(context);
//                 _pickAndUploadImage(ImageSource.camera, docType);
//               },
//             ),
//             ListTile(
//               leading: Icon(Icons.photo_library, color: isDark ? Colors.white70 : Colors.black87),
//               title: Text('Gallery', style: TextStyle(color: isDark ? Colors.white : Colors.black)),
//               onTap: () {
//                 Navigator.pop(context);
//                 _pickAndUploadImage(ImageSource.gallery, docType);
//               },
//             ),
//             const SizedBox(height: 10),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Future<void> _pickAndUploadImage(ImageSource source, String docType) async {
//     try {
//       final picker = ImagePicker();
//
//       // Shrink large camera photos so they upload much faster
//       final pickedFile = await picker.pickImage(
//         source: source,
//         imageQuality: 30,
//         maxWidth: 600,
//         maxHeight: 600,
//       );
//
//       if (pickedFile != null) {
//         File file = File(pickedFile.path);
//
//         setState(() {
//           if (docType == 'Profile_Photo') _profilePhotoFile = file;
//           else if (docType == 'ID_Proof') _idProofFile = file;
//           else if (docType == 'Driving_License') _drivingLicenseFile = file;
//
//           _isUploading[docType] = true;
//         });
//
//         // Calling PHP API
//         var request = http.MultipartRequest(
//           'POST',
//           Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
//         );
//
//         request.files.add(await http.MultipartFile.fromPath(docType, file.path));
//
//         // ✅ Removed the .timeout() constraint so it won't throw a TimeoutException
//         var streamedResponse = await request.send();
//         var response = await http.Response.fromStream(streamedResponse);
//
//         if (response.statusCode == 200) {
//           final data = json.decode(response.body);
//           if (data['status'] == 'success' && data['uploads'] != null) {
//             String? uploadedPath = data['uploads'][docType];
//
//             if (uploadedPath != null) {
//               setState(() {
//                 if (docType == 'Profile_Photo') _profilePhotoPath = uploadedPath;
//                 else if (docType == 'ID_Proof') _idProofPath = uploadedPath;
//                 else if (docType == 'Driving_License') _drivingLicensePath = uploadedPath;
//               });
//               ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uploaded successfully!'), backgroundColor: Colors.green));
//             }
//           } else {
//             _showError('Upload failed on server.');
//           }
//         } else {
//           _showError('Server error: ${response.statusCode}');
//         }
//       }
//     } catch (e) {
//       // ✅ Only catches standard network or processing errors now
//       _showError('Failed to process image: $e');
//     } finally {
//       if (mounted) {
//         setState(() {
//           _isUploading[docType] = false;
//         });
//       }
//     }
//   }
//   void _onNextClicked() async {
//     if (_formKey.currentState!.validate()) {
//       final prefs = await SharedPreferences.getInstance();
//
//       // ✅ FIX 3: Save ALL form data so the payment screen can insert it into the DB
//       await prefs.setString('reg_full_name', _fullNameCtrl.text.trim());
//       await prefs.setString('reg_username', _usernameCtrl.text.trim());
//       await prefs.setString('reg_email', _emailCtrl.text.trim());
//       await prefs.setString('reg_phone', _mobileCtrl.text.trim());
//       await prefs.setString('reg_alt_mobile', _altMobileCtrl.text.trim());
//       await prefs.setString('reg_address', _addressCtrl.text.trim());
//       await prefs.setString('reg_city_name', _cityCtrl.text.trim());
//       await prefs.setString('reg_state', _stateCtrl.text.trim());
//       await prefs.setString('reg_pincode', _pincodeCtrl.text.trim());
//       await prefs.setString('reg_vehicle_number', _vehicleNumberCtrl.text.trim());
//       await prefs.setString('reg_vehicle_model', _vehicleModelCtrl.text.trim());
//       await prefs.setString('reg_license_num', _licenseNumCtrl.text.trim());
//       await prefs.setString('reg_license_expiry', _licenseExpiryCtrl.text.trim());
//       await prefs.setString('reg_aadhaar', _aadhaarCtrl.text.trim());
//       await prefs.setString('reg_bank_name', _bankNameCtrl.text.trim());
//       await prefs.setString('reg_acc_number', _accNumberCtrl.text.trim());
//       await prefs.setString('reg_ifsc', _ifscCtrl.text.trim());
//       await prefs.setString('reg_upi', _upiCtrl.text.trim());
//       await prefs.setString('reg_password', _passwordCtrl.text.trim());
//
//       // Save the paths of the uploaded images
//       if (_profilePhotoPath != null) await prefs.setString('profile_photo_path', _profilePhotoPath!);
//       if (_idProofPath != null) await prefs.setString('id_proof_path', _idProofPath!);
//       if (_drivingLicensePath != null) await prefs.setString('driving_license_path', _drivingLicensePath!);
//
//       // Save state to resume correctly
//       await prefs.setString(PrefKeys.regScreen, 'city');
//       final phone = prefs.getString(PrefKeys.regPhone) ?? widget.phoneNumber;
//
//       if (mounted) {
//         Navigator.pushReplacement(
//           context,
//           MaterialPageRoute(
//             builder: (context) => CitySelectionScreen(
//               vehicle: widget.vehicle,
//               phoneNumber: phone,
//             ),
//           ),
//         );
//       }
//     }
//   }
//   @override
//   Widget build(BuildContext context) {
//     final isDark = ThemeHelper.isDarkMode(context);
//     final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);
//     final cardColor = isDark ? const Color(0xFF2C2C2C) : Colors.white;
//     final borderColor = isDark ? Colors.white12 : const Color(0xFFE5E7EB);
//     final headingColor = isDark ? Colors.white : const Color(0xFF111827);
//     final fieldBgColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6);
//
//     return Scaffold(
//       backgroundColor: bgColor,
//       appBar: AppBar(
//         title: Text(
//             _getTranslatedText('registration_form', 'Registration Details'),
//             style: const TextStyle(color: Colors.white, fontSize: 18)
//         ),
//         backgroundColor: isDark ? const Color(0xFF121212) : Colors.black,
//         iconTheme: const IconThemeData(color: Colors.white),
//         elevation: 0,
//         actions: [
//           Container(
//             margin: const EdgeInsets.symmetric(horizontal: 8),
//             width: 28,
//             height: 28,
//             decoration: const BoxDecoration(
//               color: Color(0xFF7B51D3),
//               shape: BoxShape.circle,
//             ),
//           ),
//           IconButton(
//             icon: const Icon(Icons.more_vert, color: Colors.white),
//             onPressed: () {
//               MoreOptionsSheet.show(context);
//             },
//           ),
//           const SizedBox(width: 8),
//         ],
//       ),
//       body: Form(
//         key: _formKey,
//         child: ListView(
//           padding: const EdgeInsets.all(16),
//           children: [
//             _buildSection(
//               title: 'Personal Information',
//               icon: Icons.person_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Full Name *', 'Enter full name', _fullNameCtrl, fieldBgColor, required: true),
//                     _buildField('Username *', 'Enter username', _usernameCtrl, fieldBgColor, required: true),
//                   ],
//                 ),
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Email', 'Enter email address', _emailCtrl, fieldBgColor),
//                     _buildField('Mobile Number *', 'Enter mobile number', _mobileCtrl, fieldBgColor, isNumber: true, required: true, maxLength: 10),                  ],
//                 ),
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Alternate Number', 'Enter alternate number', _altMobileCtrl, fieldBgColor, isNumber: true, maxLength: 10),                    _buildField('Joined Date', 'DD-MM-YYYY', _joinedDateCtrl, fieldBgColor, readOnly: true, onTap: () => _selectDate(_joinedDateCtrl)),
//                   ],
//                 ),
//               ],
//             ),
//
//             _buildSection(
//               title: 'Login Credentials',
//               icon: Icons.lock_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _ResponsiveRow(
//                   children: [
//                     _buildPasswordField('Password *', 'Enter password', _passwordCtrl, _obscurePassword, () => setState(() => _obscurePassword = !_obscurePassword), fieldBgColor),
//                     _buildPasswordField('Confirm Password *', 'Confirm password', _confirmPasswordCtrl, _obscureConfirm, () => setState(() => _obscureConfirm = !_obscureConfirm), fieldBgColor, isConfirm: true),
//                   ],
//                 ),
//               ],
//             ),
//
//             _buildSection(
//               title: 'Address Information',
//               icon: Icons.location_on_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _buildField('Address', 'Enter full address', _addressCtrl, fieldBgColor, maxLines: 3),
//                 const SizedBox(height: 12),
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Pincode', 'Enter 6-digit pincode', _pincodeCtrl, fieldBgColor, isNumber: true, onChange: _handlePincodeChange, maxLength: 6),
//                     _buildField('City/District', 'City', _cityCtrl, fieldBgColor),
//                     _buildField('State', 'State', _stateCtrl, fieldBgColor),
//                   ],
//                 ),
//               ],
//             ),
//
//             _buildSection(
//               title: 'Vehicle Information',
//               icon: Icons.motorcycle_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Vehicle Type', '', _vehicleTypeCtrl, fieldBgColor, readOnly: true),
//                     _buildField('Vehicle Number', 'e.g., MH-12-AB-1234', _vehicleNumberCtrl, fieldBgColor, required: widget.vehicle != 'none'),
//                     _buildField('Vehicle Model', 'e.g., Honda Activa', _vehicleModelCtrl, fieldBgColor, required: widget.vehicle != 'none'),
//                   ],
//                 ),
//               ],
//             ),
//
//             _buildSection(
//               title: 'Documents',
//               icon: Icons.badge_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('License Number', 'Enter license number', _licenseNumCtrl, fieldBgColor),
//                     _buildField('License Expiry', 'DD-MM-YYYY', _licenseExpiryCtrl, fieldBgColor, readOnly: true, onTap: () => _selectDate(_licenseExpiryCtrl)),
//                   ],
//                 ),
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Aadhar Number', 'Enter Aadhar number', _aadhaarCtrl, fieldBgColor, isNumber: true, maxLength: 12),
//                   ],
//                 ),
//               ],
//             ),
//
//             _buildSection(
//               title: 'Bank Details',
//               icon: Icons.account_balance_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('Bank Name', 'Enter bank name', _bankNameCtrl, fieldBgColor),
//                     _buildField('Account Number', 'Enter account number', _accNumberCtrl, fieldBgColor, isNumber: true),
//                   ],
//                 ),
//                 _ResponsiveRow(
//                   children: [
//                     _buildField('IFSC Code', 'Enter IFSC code', _ifscCtrl, fieldBgColor, textCapitalization: TextCapitalization.characters),
//                     _buildField('UPI ID', 'e.g., name@upi', _upiCtrl, fieldBgColor),
//                   ],
//                 ),
//               ],
//             ),
//
//             _buildSection(
//               title: 'Upload Documents',
//               icon: Icons.upload_file_rounded,
//               cardColor: cardColor,
//               headingColor: headingColor,
//               borderColor: borderColor,
//               fieldBgColor: fieldBgColor,
//               children: [
//                 _ResponsiveRow(
//                   children: [
//                     _buildUploadBox('Profile Photo', 'Click to upload photo\nJPG, PNG (Max 2MB)', Icons.person_outline_rounded, isDark, 'Profile_Photo'),
//                     _buildUploadBox('ID Proof', 'Click to upload ID proof\nJPG, PNG, PDF (Max 2MB)', Icons.badge_outlined, isDark, 'ID_Proof'),
//                     _buildUploadBox('Driving License', 'Click to upload license\nJPG, PNG, PDF (Max 2MB)', Icons.drive_eta_outlined, isDark, 'Driving_License'),
//                   ],
//                 ),
//               ],
//             ),
//
//             const SizedBox(height: 16),
//             SizedBox(
//               width: double.infinity,
//               height: 54,
//               child: ElevatedButton(
//                 onPressed: _onNextClicked,
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: const Color(0xFF00C853),
//                   elevation: 0,
//                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
//                 ),
//                 child: const Text('Next', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
//               ),
//             ),
//             const SizedBox(height: 40),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Widget _buildSection({
//     required String title,
//     required IconData icon,
//     required Color cardColor,
//     required Color headingColor,
//     required Color borderColor,
//     required Color fieldBgColor,
//     required List<Widget> children
//   }) {
//     final isDark = ThemeHelper.isDarkMode(context);
//     return Container(
//       margin: const EdgeInsets.only(bottom: 16),
//       decoration: BoxDecoration(
//           color: cardColor,
//           borderRadius: BorderRadius.circular(12),
//           border: Border.all(color: borderColor, width: 1.0),
//           boxShadow: isDark ? [] : [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.02),
//               blurRadius: 10,
//               offset: const Offset(0, 4),
//             )
//           ]
//       ),
//       padding: const EdgeInsets.all(20),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Container(
//                 padding: const EdgeInsets.all(8),
//                 decoration: BoxDecoration(
//                     color: const Color(0xFF00C853).withOpacity(0.1),
//                     borderRadius: BorderRadius.circular(8)
//                 ),
//                 child: Icon(icon, color: const Color(0xFF00C853), size: 20),
//               ),
//               const SizedBox(width: 12),
//               Text(title, style: TextStyle(color: headingColor, fontSize: 17, fontWeight: FontWeight.w700)),
//             ],
//           ),
//           const SizedBox(height: 24),
//           ...children,
//         ],
//       ),
//     );
//   }
//
//   Widget _buildField(String label, String hint, TextEditingController controller, Color fieldBgColor, {bool isNumber = false, bool required = false, bool readOnly = false, VoidCallback? onTap, int? maxLength, void Function(String)? onChange, int maxLines = 1, TextCapitalization textCapitalization = TextCapitalization.none}) {
//     final isDark = ThemeHelper.isDarkMode(context);
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 20),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(label, style: TextStyle(color: isDark ? Colors.grey.shade400 : const Color(0xFF4B5563), fontSize: 13, fontWeight: FontWeight.w600)),
//           const SizedBox(height: 8),
//           TextFormField(
//             controller: controller,
//             keyboardType: isNumber ? TextInputType.number : TextInputType.text,
//             readOnly: readOnly,
//             onTap: onTap,
//             maxLength: maxLength,
//             maxLines: maxLines,
//             onChanged: onChange,
//             textCapitalization: textCapitalization,
//             style: TextStyle(color: ThemeHelper.getTextColor(context), fontSize: 15),
//             inputFormatters: isNumber ? [FilteringTextInputFormatter.digitsOnly] : [],
//             validator: required ? (value) => value == null || value.isEmpty ? 'Required field' : null : null,
//             decoration: InputDecoration(
//               counterText: "",
//               hintText: hint,
//               hintStyle: TextStyle(color: ThemeHelper.getHintTextColor(context), fontSize: 14),
//               filled: true,
//               fillColor: fieldBgColor,
//               contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
//               border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
//               enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
//               focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF00C853), width: 1.5)),
//               errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.0)),
//               focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.5)),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildPasswordField(String label, String hint, TextEditingController controller, bool obscureText, VoidCallback onToggle, Color fieldBgColor, {bool isConfirm = false}) {
//     final isDark = ThemeHelper.isDarkMode(context);
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 20),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(label, style: TextStyle(color: isDark ? Colors.grey.shade400 : const Color(0xFF4B5563), fontSize: 13, fontWeight: FontWeight.w600)),
//           const SizedBox(height: 8),
//           TextFormField(
//             controller: controller,
//             obscureText: obscureText,
//             style: TextStyle(color: ThemeHelper.getTextColor(context), fontSize: 15),
//             validator: (value) {
//               if (value == null || value.isEmpty) return 'Required field';
//
//               if (isConfirm && value != _passwordCtrl.text) return 'Passwords do not match';
//               return null;
//             },
//             decoration: InputDecoration(
//               hintText: hint,
//               hintStyle: TextStyle(color: ThemeHelper.getHintTextColor(context), fontSize: 14),
//               filled: true,
//               fillColor: fieldBgColor,
//               contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
//               border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
//               enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
//               focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF00C853), width: 1.5)),
//               errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.0)),
//               focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.red, width: 1.5)),
//               suffixIcon: IconButton(
//                 icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.grey),
//                 onPressed: onToggle,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   // ==========================================
//   // UPDATED: Upload Box handles State & Image Display
//   // ==========================================
//   Widget _buildUploadBox(String title, String subtitle, IconData icon, bool isDark, String docType) {
//     File? currentFile;
//     if (docType == 'Profile_Photo') currentFile = _profilePhotoFile;
//     else if (docType == 'ID_Proof') currentFile = _idProofFile;
//     else if (docType == 'Driving_License') currentFile = _drivingLicenseFile;
//
//     bool isUploading = _isUploading[docType] ?? false;
//
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 20),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(title, style: TextStyle(color: isDark ? Colors.grey.shade300 : const Color(0xFF4B5563), fontSize: 13, fontWeight: FontWeight.w600)),
//           const SizedBox(height: 8),
//           InkWell(
//             onTap: isUploading ? null : () => _showImagePickerBottomSheet(docType),
//             child: Container(
//               width: double.infinity,
//               height: 140, // Fixed height for consistent look
//               decoration: BoxDecoration(
//                 color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
//                 borderRadius: BorderRadius.circular(8),
//                 border: Border.all(color: isDark ? Colors.white24 : const Color(0xFFD1D5DB), style: BorderStyle.solid, width: 1.0),
//               ),
//               child: isUploading
//                   ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C853)))
//                   : currentFile != null
//                   ? ClipRRect(
//                 borderRadius: BorderRadius.circular(8),
//                 child: Image.file(currentFile, width: double.infinity, height: 140, fit: BoxFit.cover),
//               )
//                   : Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Icon(icon, color: Colors.grey.shade500, size: 32),
//                   const SizedBox(height: 12),
//                   Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.4)),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _ResponsiveRow extends StatelessWidget {
//   final List<Widget> children;
//   const _ResponsiveRow({required this.children});
//
//   @override
//   Widget build(BuildContext context) {
//     return LayoutBuilder(
//       builder: (context, constraints) {
//         if (constraints.maxWidth > 600) {
//           return Row(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: children.map((e) => Expanded(child: Padding(padding: const EdgeInsets.only(right: 16), child: e))).toList(),
//           );
//         }
//         return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
//       },
//     );
//   }
// }



class CitySelectionScreen extends StatefulWidget {
  final String phoneNumber;
  final String vehicle;

  const CitySelectionScreen({
    super.key,
    required this.phoneNumber,
    required this.vehicle,
  });

  @override
  State<CitySelectionScreen> createState() => _CitySelectionScreenState();
}

class _CitySelectionScreenState extends State<CitySelectionScreen> {
  List<City> allCities = [];
  List<City> filteredCities = [];
  City? detectedCurrentCity;
  bool isLoading = true;
  bool isDetectingLocation = true;
  City? selectedCity;
  String? errorMessage;
  TextEditingController searchController = TextEditingController();

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _initLocationAndCities();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  Future<void> _initLocationAndCities() async {
    await fetchCities();
    await _detectCurrentLocationCity();
  }

  Future<void> _detectCurrentLocationCity() async {
    try {
      if (mounted) {
        setState(() => isDetectingLocation = true);
      }

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("Location services are disabled.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print("Location permissions are denied.");
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        print("Location permissions are permanently denied.");
        return;
      }

      Position? position;
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {}

      position ??= await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final response = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}',
        ),
        headers: {
          'User-Agent': 'TryEatDeliveryApp/1.0',
          'Accept-Language': 'en',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data["address"] as Map<String, dynamic>?;

        if (address != null) {
          print("Full Detected Address: $address");
          bool matchFound = false;

          for (final city in allCities) {
            String apiCityName = city.cityName.toLowerCase().trim();

            for (final geoValueRaw in address.values) {
              String geoValue = geoValueRaw.toString().toLowerCase().trim();

              if (geoValue == apiCityName ||
                  geoValue.contains(apiCityName) ||
                  apiCityName.contains(geoValue)) {

                if (mounted) {
                  setState(() {
                    detectedCurrentCity = city;
                    selectedCity = city;
                    searchController.text = city.cityName;
                  });
                }

                matchFound = true;
                print("✅ Successfully matched API City: ${city.cityName} with Geo Value: $geoValue");
                break;
              }
            }
            if (matchFound) break;
          }

          if (!matchFound) {
            print("❌ Location found, but no matching city in API database.");
          }
        }
      } else {
        print("Nominatim API failed with status: ${response.statusCode}");
      }
    } catch (e) {
      print("Error detecting location: $e");
    } finally {
      if (mounted) {
        setState(() => isDetectingLocation = false);
      }
    }
  }

  Future<void> fetchCities() async {
    try {
      final response = await http.get(
        Uri.parse('https://tryeat-localadmin.skyeat.in/city_api.php'),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        if (data['success'] == true) {
          List<City> cities = (data['data'] as List)
              .map((item) => City.fromJson(item))
              .where((city) => city.status == 1)
              .toList();

          setState(() {
            allCities = cities;
            filteredCities = cities;
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = 'Failed to load cities';
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Failed to connect to server';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  void filterCities(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredCities = allCities;
      } else {
        filteredCities = allCities
            .where((city) => city.cityName
            .toLowerCase()
            .contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = ThemeHelper.getBackgroundColor(context);
    final cardBg = ThemeHelper.getCardColor(context);
    final textColor = ThemeHelper.getTextColor(context);
    final secondaryTextColor = ThemeHelper.getSecondaryTextColor(context);
    final hintColor = ThemeHelper.getHintTextColor(context);
    final borderColor = ThemeHelper.getBorderColor(context);

    // Get translated texts
    final selectCity = _getTranslatedText('select_city', 'Select city');
    final searchCity = _getTranslatedText('search_city', 'Search your work city');
    final currentLocation = _getTranslatedText('current_location', 'CURRENT LOCATION');
    final detectingLocation = _getTranslatedText('detecting_location', 'Detecting your location...');
    final locationOutside = _getTranslatedText('location_outside', 'Location detected outside service areas');
    final pleaseSelectCity = _getTranslatedText('please_select_city', 'Please select a city manually from the list below');
    final allCities = _getTranslatedText('all_cities', 'ALL CITIES');
    final noCitiesFound = _getTranslatedText('no_cities_found', 'No cities found');
    final next = _getTranslatedText('next', 'Next');
    final retry = _getTranslatedText('retry', 'Retry');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: ThemeHelper.getAppBarColor(context),
        title: Text(selectCity, style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(PrefKeys.regScreen, 'vehicle');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final phone = prefs.getString(PrefKeys.regPhone) ?? '';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => VehicleSelectionScreen(phoneNumber: phone)),
              );
            }
          },
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: searchController,
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                hintText: searchCity,
                hintStyle: TextStyle(color: hintColor),
                prefixIcon: const Icon(Icons.search, color: brandGreen),
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: filterCities,
            ),
          ),

          if (isLoading)
            Expanded(
              child: Center(
                child: CircularProgressIndicator(
                  color: brandGreen,
                ),
              ),
            ),

          if (errorMessage != null && !isLoading)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red[400], size: 48),
                    const SizedBox(height: 16),
                    Text(
                      errorMessage!,
                      style: TextStyle(color: textColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          isLoading = true;
                          errorMessage = null;
                        });
                        _initLocationAndCities();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandGreen,
                      ),
                      child: Text(retry),
                    ),
                  ],
                ),
              ),
            ),

          if (!isLoading && errorMessage == null)
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      currentLocation,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),

                  if (detectedCurrentCity != null)
                    ListTile(
                      leading: const Icon(Icons.my_location, color: brandGreen),
                      title: Text(
                        detectedCurrentCity!.cityName,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      trailing: const Icon(Icons.check, color: brandGreen),
                      tileColor: brandGreen.withOpacity(0.1),
                      onTap: () {
                        setState(() {
                          selectedCity = detectedCurrentCity;
                        });
                      },
                    )
                  else if (isDetectingLocation)
                    ListTile(
                      leading: const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: brandGreen),
                      ),
                      title: Text(
                        detectingLocation,
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    )
                  else
                    ListTile(
                      leading: Icon(Icons.location_off, color: isDark ? Colors.white54 : Colors.grey),
                      title: Text(
                        locationOutside,
                        style: TextStyle(color: isDark ? Colors.white54 : Colors.grey, fontSize: 14),
                      ),
                      subtitle: Text(
                        pleaseSelectCity,
                        style: TextStyle(color: isDark ? Colors.white24 : Colors.grey[400], fontSize: 11),
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Text(
                      allCities,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),

                  if (filteredCities.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          noCitiesFound,
                          style: TextStyle(color: secondaryTextColor),
                        ),
                      ),
                    ),

                  if (filteredCities.isNotEmpty)
                    Expanded(
                      child: ListView.separated(
                        itemCount: filteredCities.length,
                        separatorBuilder: (context, index) =>
                            Divider(color: borderColor, height: 1),
                        itemBuilder: (context, index) {
                          final city = filteredCities[index];

                          if (detectedCurrentCity != null && city.id == detectedCurrentCity!.id) {
                            return const SizedBox.shrink();
                          }

                          return ListTile(
                            title: Text(
                              city.cityName,
                              style: TextStyle(color: textColor),
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => StoreSelectionScreen(
                                    city: city.cityName,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: brandGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: selectedCity == null
                            ? null
                            : () {
                          final prefs = SharedPreferences.getInstance();
                          prefs.then((value) {
                            value.setString(PrefKeys.regCity, selectedCity!.cityName);
                          });

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StoreSelectionScreen(
                                city: selectedCity!.cityName,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          next,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ==========================================
// 3. STORE SELECTION SCREEN
// ==========================================



const Color badgeTeal = Color(0xFF14857E);

class StoreSelectionScreen extends StatefulWidget {
  final String city;
  const StoreSelectionScreen({super.key, required this.city});

  @override
  State<StoreSelectionScreen> createState() => _StoreSelectionScreenState();
}

class _StoreSelectionScreenState extends State<StoreSelectionScreen> {
  List<dynamic> stores = [];
  bool isLoading = true;
  int? selectedStoreId;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _fetchStores();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  Future<void> _fetchStores() async {
    try {
      final response = await http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            stores = (data['data'] as List).where((store) {
              final storeCity = (store['city'] ?? '').toString().toLowerCase();
              return storeCity.contains(widget.city.toLowerCase());
            }).toList();
            isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  void _showHelpBottomSheet(BuildContext context) {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final outlinedButtonBorderColor = isDark ? Colors.white54 : Colors.black54;
    final outlinedButtonTextColor = isDark ? Colors.white : Colors.black87;
    final yesButtonBgColor = isDark ? Colors.white : const Color(0xFF00C853);
    final yesButtonTextColor = isDark ? Colors.black : Colors.white;

    final needHelp = _getTranslatedText('need_help', 'Need help?');
    final noDontCall = _getTranslatedText('no_dont_call', "No, don't call");
    final yesCallSupport = _getTranslatedText('yes_call_support', 'Yes, call support');
    final wantToCallSupport = _getTranslatedText('want_to_call_support', 'Want to call Tryeat support?');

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
                  color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE0E0E0),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.phone_in_talk_outlined,
                  color: textColor,
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                wantToCallSupport,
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
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = ThemeHelper.getBackgroundColor(context);
    final cardBg = ThemeHelper.getCardColor(context);
    final textColor = ThemeHelper.getTextColor(context);
    final secondaryTextColor = ThemeHelper.getSecondaryTextColor(context);
    final hintColor = ThemeHelper.getHintTextColor(context);

    // Get translated texts
    final selectStore = _getTranslatedText('select_store', 'Select store');
    final searchStore = _getTranslatedText('search_store', 'Search stores in your city');
    final howToSelectStore = _getTranslatedText('how_to_select_store', 'How to Select\nStore?');
    final nearbyStores = _getTranslatedText('nearby_stores', 'NEARBY STORES IN');
    final recommended = _getTranslatedText('recommended', 'Recommended');
    final next = _getTranslatedText('next', 'Next');
    final help = _getTranslatedText('help', 'Help');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: ThemeHelper.getAppBarColor(context),
        title: Text(selectStore, style: const TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(PrefKeys.regScreen, 'city');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final phone = prefs.getString(PrefKeys.regPhone) ?? '';
              final vehicle = prefs.getString(PrefKeys.regVehicle) ?? 'motorcycle';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => CitySelectionScreen(phoneNumber: phone, vehicle: vehicle)),
              );
            }
          },
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: Color(0xFF5E4B8A),
              shape: BoxShape.circle,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              MoreOptionsSheet.show(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showHelpBottomSheet(context),
        backgroundColor: brandGreen,
        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
        label: Text(help, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: isLoading
          ? Center(child: CircularProgressIndicator(color: brandGreen))
          : Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        hintText: searchStore,
                        hintStyle: TextStyle(color: hintColor),
                        prefixIcon: const Icon(Icons.search, color: brandGreen),
                        filled: true,
                        fillColor: cardBg,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDE59),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  howToSelectStore,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2C3240),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    "1m 5s",
                                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.play_circle_fill, size: 50, color: Colors.black38),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 1,
                            child: Container(
                              height: 80,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Center(
                                child: Text(
                                  "Tryeat",
                                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0),
                          child: Text(
                            '$nearbyStores ${widget.city.toUpperCase()}',
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      itemCount: stores.length,
                      itemBuilder: (context, index) {
                        final store = stores[index];
                        final isSelected = selectedStoreId == store['id'];

                        return GestureDetector(
                          onTap: () => setState(() => selectedStoreId = store['id']),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? brandGreen : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: badgeTeal,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.stars, color: Colors.white, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        recommended,
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),

                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        store['store_name'] ?? 'Unknown Store',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Icon(
                                      isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                      color: isSelected ? brandGreen : (isDark ? Colors.grey[600] : Colors.grey),
                                    )
                                  ],
                                ),
                                const SizedBox(height: 8),

                                Text(
                                  store['full_address'] ?? 'Address not available',
                                  style: TextStyle(
                                    color: secondaryTextColor,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
          ),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16.0),
            color: backgroundColor,
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: selectedStoreId == null
                    ? null
                    : () async {
                  final selectedStore = stores.firstWhere((s) => s['id'] == selectedStoreId);

                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString(PrefKeys.regScreen, 'aadhaar');
                  await prefs.setString(PrefKeys.regStoreData, json.encode(selectedStore));

                  if (!mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SubmitAadhaarScreen(storeData: selectedStore),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandGreen,
                  disabledBackgroundColor: isDark ? Colors.grey[700] : Colors.grey[400],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  next,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// ==========================================
// 4. SUBMIT AADHAAR SCREEN
// ==========================================



// lib/submit_aadhaar_screen.dart

class SubmitAadhaarScreen extends StatefulWidget {
  final Map<String, dynamic> storeData;

  const SubmitAadhaarScreen({super.key, required this.storeData});

  @override
  State<SubmitAadhaarScreen> createState() => _SubmitAadhaarScreenState();
}

class _SubmitAadhaarScreenState extends State<SubmitAadhaarScreen> {
  bool showFailureBanner = true;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  void _showFailureDialog() {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final buttonTextColor = isDark ? Colors.white : Colors.white;

    final aadhaarNotVerified = _getTranslatedText('aadhaar_not_verified', 'Aadhaar not verified, please\ntry again');
    final okay = _getTranslatedText('okay', 'Okay');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 65,
                  height: 65,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF4B4B),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      "!",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  aadhaarNotVerified,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      okay,
                      style: TextStyle(
                        color: buttonTextColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showStoreHelpBottomSheet(BuildContext context) {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final secondaryTextColor = isDark ? Colors.white70 : Colors.black54;
    final dividerColor = isDark ? Colors.white24 : Colors.grey[300]!;
    final cardBgColor = isDark ? const Color(0xFF454545) : const Color(0xFFE0E0E0);
    final buttonTextColor = isDark ? Colors.white : Colors.black;

    final needHelp = _getTranslatedText('need_help', 'Need help?');
    final storeContactInfo = _getTranslatedText('store_contact_info', 'STORE CONTACT INFORMATION');
    final storeManager = _getTranslatedText('store_manager', 'Store Manager:');
    final storeSupportDesk = _getTranslatedText('store_support_desk', 'Store Support Desk');
    final goToStore = _getTranslatedText('go_to_store', 'Go to Store');

    String storeName = widget.storeData['store_name'] ?? 'Tryeat Store';
    String fullAddress = widget.storeData['full_address'] ?? 'Address not available';
    String managerName = widget.storeData['store_manager_name'] ?? 'Store Manager';
    String managerPhone = widget.storeData['store_manager_phone'] ?? '';
    String alternatePhone = widget.storeData['store_phone'] ?? '';

    double storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? '0') ?? 18.59648303;
    double storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? '0') ?? 73.71798623;

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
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
                              icon: const Icon(Icons.phone_in_talk, color: brandGreen),
                              onPressed: () => _openDialer(bottomSheetContext, managerPhone),
                            ),
                          ],
                        ),
                      ),
                    if (alternatePhone.isNotEmpty)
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
                              icon: const Icon(Icons.phone_in_talk, color: brandGreen),
                              onPressed: () => _openDialer(bottomSheetContext, alternatePhone),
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
                      _openStoreMap(storeLat, storeLng, storeName);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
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
  }

  void _openStoreMap(double lat, double lng, String storeName) async {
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

  void _showSkipWarningBottomSheet() {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final subtextColor = isDark ? Colors.white70 : Colors.black54;
    final iconColor = isDark ? const Color(0xFFF48FB1) : const Color(0xFFE91E63);
    final outlineButtonTextColor = isDark ? brandGreen : brandGreen;
    final skipButtonTextColor = isDark ? Colors.black : Colors.white;

    final skipAadhaar = _getTranslatedText('skip_aadhaar', 'Skip Aadhaar verification');
    final noExtraBenefits = _getTranslatedText('no_extra_benefits', 'You will no longer get extra benefits');
    final areYouSure = _getTranslatedText('are_you_sure', 'Are you sure you want to skip?');
    final verifyAadhaar = _getTranslatedText('verify_aadhaar', 'Verify Aadhaar');
    final skip = _getTranslatedText('skip', 'Skip');

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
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
                    skipAadhaar,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 18,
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
              const SizedBox(height: 16),
              Icon(
                Icons.warning_amber_rounded,
                color: iconColor,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                noExtraBenefits,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                areYouSure,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: subtextColor,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isDark ? brandGreen : brandGreen,
                          width: 1.5,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        verifyAadhaar,
                        style: TextStyle(
                          color: outlineButtonTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(bottomSheetContext);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString(PrefKeys.regScreen, 'pan');
                        if (!context.mounted) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PanScannerScreen(
                              onSuccess: (panData) { print('PAN Data: ${panData.toString()}'); },
                              onCancel: () { Navigator.pop(context); },
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandGreen,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        skip,
                        style: TextStyle(
                          color: skipButtonTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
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
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = ThemeHelper.getBackgroundColor(context);
    final cardBg = ThemeHelper.getCardColor(context);
    final textColor = ThemeHelper.getTextColor(context);
    final secondaryTextColor = ThemeHelper.getSecondaryTextColor(context);

    // Get translated texts
    final submitAadhaar = _getTranslatedText('submit_aadhaar', 'Submit Aadhaar');
    final howToVerifyAadhaar = _getTranslatedText('how_to_verify_aadhaar', 'How to Verify\nAadhaar Card?');
    final benefitsOfAadhaar = _getTranslatedText('benefits_of_aadhaar', 'BENEFITS OF AADHAAR');
    final idVerificationTime = _getTranslatedText('id_verification_time', 'ID verification time');
    final withoutAadhaar = _getTranslatedText('without_aadhaar', 'Without Aadhaar');
    final minutes = _getTranslatedText('minutes', 'Minutes');
    final days = _getTranslatedText('days', 'days');
    final verifyYourAadhaar = _getTranslatedText('verify_your_aadhaar', 'Verify your Aadhaar');
    final skipAadhaarVerification = _getTranslatedText('skip_aadhaar_verification', 'Skip Aadhaar verification');
    final help = _getTranslatedText('help', 'Help');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: ThemeHelper.getAppBarColor(context),
        title: Text(
          submitAadhaar,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(PrefKeys.regScreen, 'store');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final city = prefs.getString(PrefKeys.regCity) ?? '';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => StoreSelectionScreen(city: city)),
              );
            }
          },
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: Color(0xFF5E4B8A), shape: BoxShape.circle),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              MoreOptionsSheet.show(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStoreHelpBottomSheet(context),
        backgroundColor: brandGreen,
        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
        label: Text(help, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDE59),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  howToVerifyAadhaar,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2C3240),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    "1m 5s",
                                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.play_circle_fill, size: 50, color: Colors.black38),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: Container(
                              height: 80,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.grey[800] : const Color(0xFFE3F2FD),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Center(
                                child: Icon(Icons.account_box, size: 45, color: Colors.blueGrey),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0),
                          child: Text(
                            benefitsOfAadhaar,
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? Colors.white12 : Colors.grey[300]!,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outlined, color: brandGreen, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  idVerificationTime,
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  withoutAadhaar,
                                  style: TextStyle(
                                    color: secondaryTextColor,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "5 $minutes",
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "2-3 $days",
                                style: TextStyle(
                                  color: secondaryTextColor,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            color: backgroundColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AadhaarVerificationScreen(),
                        ),
                      );
                      if (mounted) {
                        _showFailureDialog();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      verifyYourAadhaar,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () {
                    _showSkipWarningBottomSheet();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      skipAadhaarVerification,
                      style: const TextStyle(
                          color: brandGreen,
                          fontSize: 15,
                          fontWeight: FontWeight.bold
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}



// Update the AadhaarVerificationScreen with language support

class AadhaarVerificationScreen extends StatefulWidget {
  const AadhaarVerificationScreen({super.key});

  @override
  State<AadhaarVerificationScreen> createState() => _AadhaarVerificationScreenState();
}

class _AadhaarVerificationScreenState extends State<AadhaarVerificationScreen> {
  final TextEditingController _aadhaarController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  bool _isAadhaarValid = false;
  bool _isOtpSent = false;
  bool _isOtpValid = false;

  int _timerSeconds = 299;
  Timer? _timer;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  @override
  void dispose() {
    _aadhaarController.dispose();
    _otpController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  void _startTimer() {
    _timerSeconds = 299;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timerSeconds > 0) {
        setState(() {
          _timerSeconds--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _handleSendOtp() {
    FocusScope.of(context).unfocus();
    setState(() {
      _isOtpSent = true;
    });
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF00C853),
          ),
        ),
      );
    }

    const Color activeBlue = Color(0xFF3354F4);
    const Color disabledGrey = Color(0xFFBDBDBD);
    const Color textGrey = Color(0xFF757575);

    // Get translated texts
    final aadhaarVerification = _getTranslatedText('aadhaar_verification', 'Aadhaar verification');
    final enterAadhaarDetails = _getTranslatedText('enter_aadhaar_details', 'Enter Aadhaar details for verification');
    final aadhaarNumber = _getTranslatedText('aadhaar_number', 'Aadhaar number');
    final enterAadhaarHint = _getTranslatedText('enter_aadhaar_hint', 'Enter your 12-digit Aadhaar number');
    final aadhaarLinkedMobile = _getTranslatedText('aadhaar_linked_mobile', 'Aadhaar ID should be linked to your mobile number.');
    final sendOtp = _getTranslatedText('send_otp', 'Send OTP');
    final otp = _getTranslatedText('otp', 'OTP');
    final enterOtp = _getTranslatedText('enter_otp_hint', 'Enter OTP');
    final otpSentToAadhaar = _getTranslatedText('otp_sent_to_aadhaar', 'OTP sent to Aadhaar-linked mobile number.\n3 attempts left.');
    final completeVerification = _getTranslatedText('complete_verification', 'Complete Aadhaar OTP Verification');
    final seconds = _getTranslatedText('seconds', 's');

    // Bottom disclaimer
    final disclaimer1 = _getTranslatedText('disclaimer1', 'Tryeat does not collect or store any Aadhaar information. We assure Real-time ID verification & 100% security with 256 bit encryption. By clicking on Send OTP, you consent to sharing your Aadhaar details with ');
    final surepass = _getTranslatedText('surepass', 'Surepass');
    final disclaimer2 = _getTranslatedText('disclaimer2', ' for offline verification purposes and agree to the\n\n');
    final termsConditions = _getTranslatedText('terms_conditions_link', '"terms and conditions"');

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          aadhaarVerification,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final prefs = await SharedPreferences.getInstance();
              Map<String, dynamic> storeData = {};
              try { storeData = json.decode(prefs.getString(PrefKeys.regStoreData) ?? '{}'); } catch (_) {}

              if (!context.mounted) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => SubmitAadhaarScreen(storeData: storeData)),
              );
            }
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),

                  Center(
                    child: SizedBox(
                      height: 140,
                      child: Image.asset(
                        'assets/images/aadhaar.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => const Center(
                          child: Text(
                            'Image Missing: Check pubspec.yaml',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  Center(
                    child: Text(
                      enterAadhaarDetails,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(height: 30),

                  Text(aadhaarNumber, style: const TextStyle(fontSize: 14, color: textGrey)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _aadhaarController,
                    keyboardType: TextInputType.number,
                    enabled: !_isOtpSent,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                      _AadhaarNumberFormatter(),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _isAadhaarValid = value.length == 14;
                      });
                    },
                    style: const TextStyle(fontSize: 16, letterSpacing: 1.5),
                    decoration: InputDecoration(
                      hintText: enterAadhaarHint,
                      hintStyle: const TextStyle(letterSpacing: 0, color: Colors.grey),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.black12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.black26),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    aadhaarLinkedMobile,
                    style: const TextStyle(fontSize: 12, color: textGrey),
                  ),
                  const SizedBox(height: 24),

                  if (!_isOtpSent)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isAadhaarValid ? _handleSendOtp : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: activeBlue,
                          disabledBackgroundColor: disabledGrey,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: Text(
                          sendOtp,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),

                  if (_isOtpSent) ...[
                    Text(otp, style: const TextStyle(fontSize: 14, color: textGrey)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _isOtpValid = value.length == 6;
                        });
                      },
                      style: const TextStyle(fontSize: 16, letterSpacing: 2.0),
                      decoration: InputDecoration(
                        hintText: enterOtp,
                        hintStyle: const TextStyle(letterSpacing: 0, color: Colors.grey),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black26),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            otpSentToAadhaar,
                            style: const TextStyle(fontSize: 12, color: textGrey, height: 1.4),
                          ),
                        ),
                        Text(
                          "$_timerSeconds$seconds",
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isOtpValid ? () async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString(PrefKeys.regScreen, 'pan');
                        } : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: activeBlue,
                          disabledBackgroundColor: disabledGrey,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: Text(
                          completeVerification,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20.0),
            child: RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: const TextStyle(color: Colors.black54, fontSize: 11, height: 1.5),
                children: [
                  TextSpan(text: disclaimer1),
                  TextSpan(text: surepass, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
                  TextSpan(text: disclaimer2),
                  TextSpan(text: termsConditions, style: TextStyle(color: activeBlue, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}

// Custom Formatter to add a space after every 4 digits automatically
class _AadhaarNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    String text = newValue.text.replaceAll(' ', '');
    if (text.isEmpty) return newValue;

    StringBuffer buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      buffer.write(text[i]);
      int nonZeroIndex = i + 1;
      if (nonZeroIndex % 4 == 0 && nonZeroIndex != text.length) {
        buffer.write(' ');
      }
    }

    String formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}








