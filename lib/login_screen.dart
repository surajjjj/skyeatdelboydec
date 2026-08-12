// // lib/login_screen.dart
// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'auth_service.dart';
// import 'language_selection_screen.dart';
// import 'otp_screen.dart';
//
// // Import or define PrefKeys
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
//
// class LoginScreen extends StatefulWidget {
//   const LoginScreen({super.key});
//
//   @override
//   State<LoginScreen> createState() => _LoginScreenState();
// }
//
// class _LoginScreenState extends State<LoginScreen> {
//   final TextEditingController _phoneController = TextEditingController();
//   bool _isLoading = false;
//   String? _errorMessage;
//
//   // Language related variables
//   Map<String, String>? _translatedTexts;
//   bool _isLanguageLoaded = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _loadLanguage();
//   }
//
//   @override
//   void dispose() {
//     _phoneController.dispose();
//     super.dispose();
//   }
//
//   // Load saved language translations
//   Future<void> _loadLanguage() async {
//     final prefs = await SharedPreferences.getInstance();
//     final savedTranslations = prefs.getString(PrefKeys.translations);
//
//     if (savedTranslations != null) {
//       try {
//         setState(() {
//           _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
//           _isLanguageLoaded = true;
//         });
//       } catch (_) {
//         setState(() {
//           _isLanguageLoaded = true;
//         });
//       }
//     } else {
//       setState(() {
//         _isLanguageLoaded = true;
//       });
//     }
//   }
//
//   // Helper method to get translated text or fallback to English
//   String _getTranslatedText(String key, String fallback) {
//     if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
//       return _translatedTexts![key]!;
//     }
//     return fallback;
//   }
//
//   // INTERNAL LOGIC UNCHANGED
//   Future<void> _sendOtp() async {
//     final phoneNumber = _phoneController.text.trim();
//
//     if (phoneNumber.isEmpty || phoneNumber.length != 10) {
//       setState(() {
//         _errorMessage = _getTranslatedText('enter_valid_phone', 'Please enter a valid 10-digit phone number');
//       });
//       return;
//     }
//
//     setState(() {
//       _isLoading = true;
//       _errorMessage = null;
//     });
//
//     try {
//       final deliveryBoy = await AuthService.getDeliveryBoyByPhone(phoneNumber);
//       final otpResult = await AuthService.sendOTP(phoneNumber);
//
//       if (otpResult['success'] == true) {
//         if (mounted) {
//           Navigator.push(
//             context,
//             MaterialPageRoute(
//               builder: (context) => OTPScreen(
//                 phoneNumber: phoneNumber,
//                 deliveryBoy: deliveryBoy,
//                 generatedOTP: otpResult['otp'],
//               ),
//             ),
//           );
//         }
//       } else {
//         setState(() {
//           _errorMessage = otpResult['error'] ?? _getTranslatedText('failed_send_otp', 'Failed to send OTP');
//         });
//       }
//     } catch (e) {
//       setState(() {
//         _errorMessage = _getTranslatedText('network_error', 'Network error: ${e.toString()}');
//       });
//     } finally {
//       setState(() {
//         _isLoading = false;
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     // Check if language is loaded, show loading indicator if not
//     if (!_isLanguageLoaded) {
//       return const Scaffold(
//         backgroundColor: Colors.black,
//         body: Center(
//           child: CircularProgressIndicator(
//             color: Color(0xFF11C759),
//           ),
//         ),
//       );
//     }
//
//     // Get translated texts
//     final startDelivering = _getTranslatedText('start_delivering', 'Start delivering orders\nwith TryEat');
//     final enterMobile = _getTranslatedText('enter_mobile', 'Enter mobile number');
//     final continueText = _getTranslatedText('continue', 'Continue');
//     final signIn = _getTranslatedText('sign_in', 'Sign in to your account');
//     final loginOrCreate = _getTranslatedText('login_or_create', 'Login or create an account');
//     final enterValidPhone = _getTranslatedText('enter_valid_phone_hint', 'Enter a valid 10 digit mobile number');
//     final termsText = _getTranslatedText('terms_conditions', 'By continuing, you agree to our ');
//     final termsLink = _getTranslatedText('terms_link', 'Terms and Conditions');
//
//     // Get current language code for display
//     String currentLangCode = 'अA'; // Default Hindi/English indicator
//     final selectedLang = _getTranslatedText('selected_lang_code', 'en');
//     if (selectedLang == 'hi') {
//       currentLangCode = 'अA';
//     } else if (selectedLang == 'te') {
//       currentLangCode = 'తెA';
//     } else if (selectedLang == 'kn') {
//       currentLangCode = 'ಕA';
//     } else if (selectedLang == 'ta') {
//       currentLangCode = 'தA';
//     } else if (selectedLang == 'mr') {
//       currentLangCode = 'मA';
//     } else if (selectedLang == 'bn') {
//       currentLangCode = 'বA';
//     } else if (selectedLang == 'ml') {
//       currentLangCode = 'മA';
//     } else {
//       currentLangCode = 'अA'; // Default
//     }
//
//     return Scaffold(
//       backgroundColor: Colors.black,
//       body: SingleChildScrollView(
//         child: Column(
//           children: [
//             // Top Half - Illustration Area
//             Container(
//               height: MediaQuery.of(context).size.height * 0.68,
//               width: double.infinity,
//               color: const Color(0xFFFCF7E5),
//               child: Stack(
//                 children: [
//                   Positioned(
//                     bottom: 0,
//                     left: 0,
//                     right: 0,
//                     child: Image.asset(
//                       'assets/images/splash2.png',
//                       fit: BoxFit.contain,
//                     ),
//                   ),
//
//                   // Top Right Language Translation Icon - NOW CLICKABLE
//                   Positioned(
//                     top: 180,
//                     right: 70,
//                     child: GestureDetector(
//                       onTap: () async {
//                         // Navigate to LanguageSelectionScreen
//                         final result = await Navigator.push(
//                           context,
//                           MaterialPageRoute(
//                             builder: (context) => const LanguageSelectionScreen(),
//                           ),
//                         );
//
//                         // Reload language when returning from selection
//                         if (result == true) {
//                           await _loadLanguage();
//                           setState(() {});
//                         }
//                       },
//                       child: Container(
//                         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
//                         decoration: BoxDecoration(
//                           color: const Color(0xFF38B259),
//                           borderRadius: BorderRadius.circular(6),
//                         ),
//                         child: Text(
//                           currentLangCode,
//                           style: const TextStyle(
//                             color: Colors.white,
//                             fontWeight: FontWeight.bold,
//                             fontSize: 14,
//                           ),
//                         ),
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//
//             // Bottom Half - Login Controls
//             Container(
//               padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
//               child: Column(
//                 children: [
//                   Text(
//                     startDelivering,
//                     textAlign: TextAlign.center,
//                     style: const TextStyle(
//                       fontSize: 24,
//                       fontWeight: FontWeight.bold,
//                       color: Colors.white,
//                       height: 1.3,
//                     ),
//                   ),
//                   const SizedBox(height: 32),
//
//                   if (_errorMessage != null) ...[
//                     Container(
//                       padding: const EdgeInsets.all(12),
//                       decoration: BoxDecoration(
//                         color: Colors.red[900]?.withOpacity(0.4),
//                         borderRadius: BorderRadius.circular(8),
//                         border: Border.all(color: Colors.red[700]!),
//                       ),
//                       child: Row(
//                         children: [
//                           Icon(Icons.error_outline, color: Colors.red[300], size: 20),
//                           const SizedBox(width: 10),
//                           Expanded(
//                             child: Text(
//                               _errorMessage!,
//                               style: TextStyle(color: Colors.red[200], fontSize: 13),
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                     const SizedBox(height: 20),
//                   ],
//
//                   GestureDetector(
//                     onTap: () async {
//                       final result = await Navigator.push(
//                         context,
//                         MaterialPageRoute(
//                           builder: (context) => const PhoneInputScreen(),
//                         ),
//                       );
//                       // Reload language when returning
//                       if (result == true) {
//                         await _loadLanguage();
//                         setState(() {});
//                       }
//                     },
//                     child: Container(
//                       height: 56,
//                       decoration: BoxDecoration(
//                         color: Colors.black,
//                         borderRadius: BorderRadius.circular(10),
//                         border: Border.all(color: Colors.grey[800]!),
//                       ),
//                       child: Row(
//                         children: [
//                           const SizedBox(width: 16),
//                           const Text(
//                             '🇮🇳  +91',
//                             style: TextStyle(
//                               fontSize: 16,
//                               fontWeight: FontWeight.bold,
//                               color: Colors.white,
//                             ),
//                           ),
//                           const SizedBox(width: 12),
//                           Container(
//                             height: 20,
//                             width: 1,
//                             color: Colors.grey[800],
//                           ),
//                           const SizedBox(width: 12),
//                           Text(
//                             enterMobile,
//                             style: TextStyle(
//                               color: Colors.grey[500],
//                               fontSize: 16,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),
//
//                   const SizedBox(height: 20),
//
//                   SizedBox(
//                     width: double.infinity,
//                     height: 56,
//                     child: ElevatedButton(
//                       onPressed: _isLoading ? null : _sendOtp,
//                       style: ElevatedButton.styleFrom(
//                         backgroundColor: const Color(0xFF11C759),
//                         disabledBackgroundColor: const Color(0xFF11C759).withOpacity(0.5),
//                         shape: RoundedRectangleBorder(
//                           borderRadius: BorderRadius.circular(8),
//                         ),
//                         elevation: 0,
//                       ),
//                       child: _isLoading
//                           ? const SizedBox(
//                         width: 24,
//                         height: 24,
//                         child: CircularProgressIndicator(
//                           strokeWidth: 3,
//                           color: Colors.black,
//                         ),
//                       )
//                           : Text(
//                         continueText,
//                         style: const TextStyle(
//                           fontSize: 18,
//                           fontWeight: FontWeight.bold,
//                           color: Colors.black,
//                         ),
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// class PhoneInputScreen extends StatefulWidget {
//   const PhoneInputScreen({super.key});
//
//   @override
//   State<PhoneInputScreen> createState() => _PhoneInputScreenState();
// }
//
// class _PhoneInputScreenState extends State<PhoneInputScreen> {
//   final TextEditingController _phoneController = TextEditingController();
//   bool _isLoading = false;
//   bool _isValid = false;
//   String? _errorMessage;
//
//   Map<String, String>? _translatedTexts;
//   bool _isLanguageLoaded = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _loadLanguage();
//
//     _phoneController.addListener(() {
//       setState(() {
//         _isValid = _phoneController.text.length == 10;
//         _errorMessage = null;
//       });
//     });
//   }
//
//   @override
//   void dispose() {
//     _phoneController.dispose();
//     super.dispose();
//   }
//
//   Future<void> _loadLanguage() async {
//     final prefs = await SharedPreferences.getInstance();
//     final savedTranslations = prefs.getString(PrefKeys.translations);
//
//     if (savedTranslations != null) {
//       try {
//         setState(() {
//           _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
//           _isLanguageLoaded = true;
//         });
//       } catch (_) {
//         setState(() {
//           _isLanguageLoaded = true;
//         });
//       }
//     } else {
//       setState(() {
//         _isLanguageLoaded = true;
//       });
//     }
//   }
//
//   String _getTranslatedText(String key, String fallback) {
//     if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
//       return _translatedTexts![key]!;
//     }
//     return fallback;
//   }
//
//   Future<void> _sendOtp() async {
//     if (!_isValid) return;
//
//     final phoneNumber = _phoneController.text.trim();
//
//     setState(() {
//       _isLoading = true;
//       _errorMessage = null;
//     });
//
//     try {
//       final deliveryBoy = await AuthService.getDeliveryBoyByPhone(phoneNumber);
//       final otpResult = await AuthService.sendOTP(phoneNumber);
//
//       if (otpResult['success'] == true) {
//         if (mounted) {
//           Navigator.push(
//             context,
//             MaterialPageRoute(
//               builder: (context) => OTPScreen(
//                 phoneNumber: phoneNumber,
//                 deliveryBoy: deliveryBoy,
//                 generatedOTP: otpResult['otp'],
//               ),
//             ),
//           );
//         }
//       } else {
//         setState(() {
//           _errorMessage = otpResult['error'] ?? _getTranslatedText('failed_send_otp', 'Failed to send OTP');
//         });
//       }
//     } catch (e) {
//       setState(() {
//         _errorMessage = _getTranslatedText('network_error', 'Network error: ${e.toString()}');
//       });
//     } finally {
//       setState(() {
//         _isLoading = false;
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     if (!_isLanguageLoaded) {
//       return const Scaffold(
//         backgroundColor: Colors.black,
//         body: Center(
//           child: CircularProgressIndicator(
//             color: Color(0xFF11C759),
//           ),
//         ),
//       );
//     }
//
//     final signIn = _getTranslatedText('sign_in', 'Sign in to your account');
//     final loginOrCreate = _getTranslatedText('login_or_create', 'Login or create an account');
//     final enterMobile = _getTranslatedText('enter_mobile', 'Enter mobile number');
//     final enterValidPhone = _getTranslatedText('enter_valid_phone_hint', 'Enter a valid 10 digit mobile number');
//     final continueText = _getTranslatedText('continue', 'Continue');
//     final termsText = _getTranslatedText('terms_conditions', 'By continuing, you agree to our ');
//     final termsLink = _getTranslatedText('terms_link', 'Terms and Conditions');
//     final partner = _getTranslatedText('partner', 'PARTNER');
//
//     return Scaffold(
//       backgroundColor: Colors.black,
//       appBar: AppBar(
//         backgroundColor: Colors.black,
//         elevation: 0,
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back, color: Colors.white),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: SafeArea(
//         child: Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 20.0),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.center,
//             children: [
//               const SizedBox(height: 10),
//               Column(
//                 children: [
//                   RichText(
//                     text: TextSpan(
//                       children: [
//                         const TextSpan(
//                           text: 'TryE',
//                           style: TextStyle(
//                             color: Colors.white,
//                             fontSize: 34,
//                             fontWeight: FontWeight.bold,
//                             letterSpacing: -1,
//                           ),
//                         ),
//                         TextSpan(
//                           text: 'at',
//                           style: const TextStyle(
//                             color: Color(0xFF11C759),
//                             fontSize: 34,
//                             fontWeight: FontWeight.bold,
//                             letterSpacing: -1,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                   Text(
//                     partner,
//                     style: const TextStyle(
//                       color: Colors.white,
//                       letterSpacing: 2.5,
//                       fontSize: 12,
//                       fontWeight: FontWeight.w500,
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 40),
//               Text(
//                 signIn,
//                 style: const TextStyle(
//                   color: Colors.white,
//                   fontSize: 22,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//               const SizedBox(height: 8),
//               Text(
//                 loginOrCreate,
//                 style: TextStyle(
//                   color: Colors.grey[400],
//                   fontSize: 14,
//                 ),
//               ),
//               const SizedBox(height: 32),
//               if (_errorMessage != null) ...[
//                 Text(
//                   _errorMessage!,
//                   style: TextStyle(color: Colors.red[400], fontSize: 13),
//                   textAlign: TextAlign.center,
//                 ),
//                 const SizedBox(height: 12),
//               ],
//               Container(
//                 height: 56,
//                 decoration: BoxDecoration(
//                   color: Colors.black,
//                   borderRadius: BorderRadius.circular(10),
//                   border: Border.all(color: Colors.grey[800]!),
//                 ),
//                 child: Row(
//                   children: [
//                     const SizedBox(width: 16),
//                     const Text(
//                       '🇮🇳  +91',
//                       style: TextStyle(
//                         fontSize: 16,
//                         fontWeight: FontWeight.bold,
//                         color: Colors.white,
//                       ),
//                     ),
//                     const SizedBox(width: 12),
//                     Container(
//                       height: 20,
//                       width: 1,
//                       color: Colors.grey[800],
//                     ),
//                     const SizedBox(width: 12),
//                     Expanded(
//                       child: TextField(
//                         controller: _phoneController,
//                         autofocus: true,
//                         keyboardType: TextInputType.phone,
//                         maxLength: 10,
//                         style: const TextStyle(
//                           fontSize: 16,
//                           color: Colors.white,
//                           fontWeight: FontWeight.w600,
//                         ),
//                         cursorColor: const Color(0xFF11C759),
//                         decoration: InputDecoration(
//                           hintText: enterMobile,
//                           hintStyle: TextStyle(
//                             color: Colors.grey[500],
//                             fontSize: 16,
//                             fontWeight: FontWeight.normal,
//                           ),
//                           border: InputBorder.none,
//                           counterText: '',
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               const SizedBox(height: 12),
//               Align(
//                 alignment: Alignment.centerLeft,
//                 child: Text(
//                   enterValidPhone,
//                   style: TextStyle(
//                     color: Colors.grey[500],
//                     fontSize: 12,
//                   ),
//                 ),
//               ),
//               const Spacer(),
//               SizedBox(
//                 width: double.infinity,
//                 height: 52,
//                 child: ElevatedButton(
//                   onPressed: (_isValid && !_isLoading) ? _sendOtp : null,
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: _isValid ? const Color(0xFF11C759) : Colors.grey[800],
//                     disabledBackgroundColor: Colors.grey[800],
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(10),
//                     ),
//                     elevation: 0,
//                   ),
//                   child: _isLoading
//                       ? const SizedBox(
//                     width: 24,
//                     height: 24,
//                     child: CircularProgressIndicator(
//                       strokeWidth: 3,
//                       color: Colors.black,
//                     ),
//                   )
//                       : Text(
//                     continueText,
//                     style: TextStyle(
//                       fontSize: 17,
//                       fontWeight: FontWeight.bold,
//                       color: _isValid ? Colors.black : Colors.grey[500],
//                     ),
//                   ),
//                 ),
//               ),
//               const SizedBox(height: 16),
//               RichText(
//                 text: TextSpan(
//                   style: TextStyle(
//                     color: Colors.grey[300],
//                     fontSize: 12,
//                   ),
//                   children: [
//                     TextSpan(text: termsText),
//                     TextSpan(
//                       text: termsLink,
//                       style: TextStyle(
//                         color: Colors.blue[400],
//                         fontWeight: FontWeight.w500,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               const SizedBox(height: 16),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }




// lib/login_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';
import 'language_selection_screen.dart';
import 'otp_screen.dart';

// Import or define PrefKeys
class PrefKeys {
  static const String selectedLanguage = 'selected_language';
  static const String translations = 'translations';
  static const String regScreen = 'reg_screen';
  static const String regPhone = 'reg_phone';
  static const String regVehicle = 'reg_vehicle';
  static const String regCity = 'reg_city';
  static const String regStoreData = 'reg_storeData';
  static const String isLoggedIn = 'is_logged_in';
  static const String deliveryBoyData = 'delivery_boy_data';
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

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
    _phoneController.dispose();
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

  // 🔥 MODIFIED: Bypass network calls for testing
  Future<void> _sendOtp() async {
    final phoneNumber = _phoneController.text.trim();

    if (phoneNumber.isEmpty || phoneNumber.length != 10) {
      setState(() {
        _errorMessage = _getTranslatedText('enter_valid_phone', 'Please enter a valid 10-digit phone number');
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 🔥 BYPASS NETWORK - Use dummy data for testing
      // Simulate network delay
      await Future.delayed(const Duration(seconds: 1));

      // For testing: treat all numbers as NEW users (deliveryBoy = null)
      // Change this to test existing user flow
      Map<String, dynamic>? deliveryBoy = null;

      // 💡 To test EXISTING USER flow, uncomment this block:
      /*
      deliveryBoy = {
        'id': 1,
        'name': 'Test Delivery Boy',
        'mobile_number': phoneNumber,
        'vehicle_type': 'bike',
        'store_id': 1,
        'is_available': 1,
        'is_active': 1,
        'city': 'Test City',
      };
      */

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OTPScreen(
              phoneNumber: phoneNumber,
              deliveryBoy: deliveryBoy,
              generatedOTP: '123456', // 🔥 Match the dummy OTP
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = _getTranslatedText('network_error', 'Network error: ${e.toString()}');
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded, show loading indicator if not
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF11C759),
          ),
        ),
      );
    }

    // Get translated texts
    final startDelivering = _getTranslatedText('start_delivering', 'Start delivering orders\nwith TryEat');
    final enterMobile = _getTranslatedText('enter_mobile', 'Enter mobile number');
    final continueText = _getTranslatedText('continue', 'Continue');
    final signIn = _getTranslatedText('sign_in', 'Sign in to your account');
    final loginOrCreate = _getTranslatedText('login_or_create', 'Login or create an account');
    final enterValidPhone = _getTranslatedText('enter_valid_phone_hint', 'Enter a valid 10 digit mobile number');
    final termsText = _getTranslatedText('terms_conditions', 'By continuing, you agree to our ');
    final termsLink = _getTranslatedText('terms_link', 'Terms and Conditions');

    // Get current language code for display
    String currentLangCode = 'अA'; // Default Hindi/English indicator
    final selectedLang = _getTranslatedText('selected_lang_code', 'en');
    if (selectedLang == 'hi') {
      currentLangCode = 'अA';
    } else if (selectedLang == 'te') {
      currentLangCode = 'తెA';
    } else if (selectedLang == 'kn') {
      currentLangCode = 'ಕA';
    } else if (selectedLang == 'ta') {
      currentLangCode = 'தA';
    } else if (selectedLang == 'mr') {
      currentLangCode = 'मA';
    } else if (selectedLang == 'bn') {
      currentLangCode = 'বA';
    } else if (selectedLang == 'ml') {
      currentLangCode = 'മA';
    } else {
      currentLangCode = 'अA'; // Default
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Top Half - Illustration Area
            Container(
              height: MediaQuery.of(context).size.height * 0.68,
              width: double.infinity,
              color: const Color(0xFFFCF7E5),
              child: Stack(
                children: [
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Image.asset(
                      'assets/images/splash2.png',
                      fit: BoxFit.contain,
                    ),
                  ),

                  // Top Right Language Translation Icon - NOW CLICKABLE
                  Positioned(
                    top: 180,
                    right: 70,
                    child: GestureDetector(
                      onTap: () async {
                        // Navigate to LanguageSelectionScreen
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LanguageSelectionScreen(),
                          ),
                        );

                        // Reload language when returning from selection
                        if (result == true) {
                          await _loadLanguage();
                          setState(() {});
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38B259),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          currentLangCode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Half - Login Controls
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                children: [
                  Text(
                    startDelivering,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 32),

                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red[900]?.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red[700]!),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red[300], size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(color: Colors.red[200], fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  GestureDetector(
                    onTap: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PhoneInputScreen(),
                        ),
                      );
                      // Reload language when returning
                      if (result == true) {
                        await _loadLanguage();
                        setState(() {});
                      }
                    },
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey[800]!),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 16),
                          const Text(
                            '🇮🇳  +91',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            height: 20,
                            width: 1,
                            color: Colors.grey[800],
                          ),
                          const SizedBox(width: 12),
                          Text(
                            enterMobile,
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _sendOtp,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF11C759),
                        disabledBackgroundColor: const Color(0xFF11C759).withOpacity(0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: 0,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.black,
                        ),
                      )
                          : Text(
                        continueText,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),

                  // 🔥 DEBUG BUTTON - Only visible in debug mode
                  if (kDebugMode)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => OTPScreen(
                                phoneNumber: '9999999999',
                                deliveryBoy: null,
                                generatedOTP: '123456',
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          '🔧 DEBUG: Test OTP',
                          style: TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PhoneInputScreen extends StatefulWidget {
  const PhoneInputScreen({super.key});

  @override
  State<PhoneInputScreen> createState() => _PhoneInputScreenState();
}

class _PhoneInputScreenState extends State<PhoneInputScreen> {
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;
  bool _isValid = false;
  String? _errorMessage;

  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();

    _phoneController.addListener(() {
      setState(() {
        _isValid = _phoneController.text.length == 10;
        _errorMessage = null;
      });
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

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

  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  // 🔥 MODIFIED: Bypass network calls for testing
  Future<void> _sendOtp() async {
    if (!_isValid) return;

    final phoneNumber = _phoneController.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 🔥 BYPASS NETWORK - Use dummy data for testing
      // Simulate network delay
      await Future.delayed(const Duration(seconds: 1));

      // For testing: treat all numbers as NEW users (deliveryBoy = null)
      // Change this to test existing user flow
      Map<String, dynamic>? deliveryBoy = null;

      // 💡 To test EXISTING USER flow, uncomment this block:
      /*
      deliveryBoy = {
        'id': 1,
        'name': 'Test Delivery Boy',
        'mobile_number': phoneNumber,
        'vehicle_type': 'bike',
        'store_id': 1,
        'is_available': 1,
        'is_active': 1,
        'city': 'Test City',
      };
      */

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OTPScreen(
              phoneNumber: phoneNumber,
              deliveryBoy: deliveryBoy,
              generatedOTP: '123456', // 🔥 Match the dummy OTP
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = _getTranslatedText('network_error', 'Network error: ${e.toString()}');
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF11C759),
          ),
        ),
      );
    }

    final signIn = _getTranslatedText('sign_in', 'Sign in to your account');
    final loginOrCreate = _getTranslatedText('login_or_create', 'Login or create an account');
    final enterMobile = _getTranslatedText('enter_mobile', 'Enter mobile number');
    final enterValidPhone = _getTranslatedText('enter_valid_phone_hint', 'Enter a valid 10 digit mobile number');
    final continueText = _getTranslatedText('continue', 'Continue');
    final termsText = _getTranslatedText('terms_conditions', 'By continuing, you agree to our ');
    final termsLink = _getTranslatedText('terms_link', 'Terms and Conditions');
    final partner = _getTranslatedText('partner', 'PARTNER');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 10),
              Column(
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        const TextSpan(
                          text: 'TryE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -1,
                          ),
                        ),
                        TextSpan(
                          text: 'at',
                          style: const TextStyle(
                            color: Color(0xFF11C759),
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    partner,
                    style: const TextStyle(
                      color: Colors.white,
                      letterSpacing: 2.5,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Text(
                signIn,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                loginOrCreate,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              if (_errorMessage != null) ...[
                Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.red[400], fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ],
              Container(
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    const Text(
                      '🇮🇳  +91',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      height: 20,
                      width: 1,
                      color: Colors.grey[800],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _phoneController,
                        autofocus: true,
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        cursorColor: const Color(0xFF11C759),
                        decoration: InputDecoration(
                          hintText: enterMobile,
                          hintStyle: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 16,
                            fontWeight: FontWeight.normal,
                          ),
                          border: InputBorder.none,
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  enterValidPhone,
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 12,
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: (_isValid && !_isLoading) ? _sendOtp : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isValid ? const Color(0xFF11C759) : Colors.grey[800],
                    disabledBackgroundColor: Colors.grey[800],
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.black,
                    ),
                  )
                      : Text(
                    continueText,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: _isValid ? Colors.black : Colors.grey[500],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                    color: Colors.grey[300],
                    fontSize: 12,
                  ),
                  children: [
                    TextSpan(text: termsText),
                    TextSpan(
                      text: termsLink,
                      style: TextStyle(
                        color: Colors.blue[400],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}