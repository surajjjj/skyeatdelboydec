// // lib/otp_screen.dart
// import 'dart:async';
// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'auth_service.dart';
// import 'home_screen.dart';
// import 'modelightanddark/theme_config.dart';
// import 'store_selection_screen.dart';
//
// // Define PrefKeys for consistency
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
// class OTPScreen extends StatefulWidget {
//   final String phoneNumber;
//   final Map<String, dynamic>? deliveryBoy;
//   final String generatedOTP;
//
//   const OTPScreen({
//     super.key,
//     required this.phoneNumber,
//     this.deliveryBoy,
//     required this.generatedOTP,
//   });
//
//   @override
//   State<OTPScreen> createState() => _OTPScreenState();
// }
//
// class _OTPScreenState extends State<OTPScreen> {
//   final TextEditingController _otpController = TextEditingController();
//   final FocusNode _focusNode = FocusNode();
//
//   bool _isLoading = false;
//   String? _errorMessage;
//
//   // UI State Variables
//   Timer? _timer;
//   int _start = 29;
//   bool _whatsappUpdates = true;
//   bool _isSubmitEnabled = false;
//
//   // Language related variables
//   Map<String, String>? _translatedTexts;
//   bool _isLanguageLoaded = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _loadLanguage();
//     _startTimer();
//
//     // Listen to OTP input to update the custom boxes and enable/disable the submit button
//     _otpController.addListener(() {
//       setState(() {
//         _isSubmitEnabled = _otpController.text.length == 6;
//         _errorMessage = null;
//       });
//     });
//   }
//
//   @override
//   void dispose() {
//     _timer?.cancel();
//     _otpController.dispose();
//     _focusNode.dispose();
//     super.dispose();
//   }
//
//   // Load saved language translations
//   Future<void> _loadLanguage() async {
//     final prefs = await SharedPreferences.getInstance();
//     final savedTranslations = prefs.getString(PrefKeys.translations);
//
//     print('OTP Screen - Loading translations from SharedPreferences');
//     print('OTP Screen - Raw savedTranslations: $savedTranslations');
//
//     if (savedTranslations != null) {
//       try {
//         final decoded = json.decode(savedTranslations);
//         setState(() {
//           _translatedTexts = Map<String, String>.from(decoded);
//           _isLanguageLoaded = true;
//         });
//         print('OTP Screen - Loaded translations keys: ${_translatedTexts?.keys}');
//         print('OTP Screen - enter_otp: ${_translatedTexts?['enter_otp']}');
//         print('OTP Screen - otp_sent_to: ${_translatedTexts?['otp_sent_to']}');
//         print('OTP Screen - didnt_get_otp: ${_translatedTexts?['didnt_get_otp']}');
//       } catch (e) {
//         print('OTP Screen - Error decoding translations: $e');
//         setState(() {
//           _isLanguageLoaded = true;
//         });
//       }
//     } else {
//       print('OTP Screen - No translations found, using English');
//       setState(() {
//         _isLanguageLoaded = true;
//       });
//     }
//   }
//
//   // Helper method to get translated text or fallback to English
//   String _getTranslatedText(String key, String fallback) {
//     if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
//       final translated = _translatedTexts![key]!;
//       print('OTP Screen - Getting translation for $key: $translated');
//       return translated;
//     }
//     print('OTP Screen - Translation not found for $key, using fallback: $fallback');
//     return fallback;
//   }
//
//   void _startTimer() {
//     _start = 29;
//     _timer = Timer.periodic(
//       const Duration(seconds: 1),
//           (Timer timer) {
//         if (_start == 0) {
//           setState(() {
//             timer.cancel();
//           });
//         } else {
//           setState(() {
//             _start--;
//           });
//         }
//       },
//     );
//   }
//
//   // --- INTERNAL LOGIC UNCHANGED ---
//   void _verifyOTP() async {
//     final enteredOTP = _otpController.text.trim();
//
//     if (enteredOTP.isEmpty || enteredOTP.length != 6) {
//       setState(() {
//         _errorMessage = _getTranslatedText('enter_valid_otp', 'Please enter a valid 6-digit OTP');
//       });
//       return;
//     }
//
//     setState(() {
//       _isLoading = true;
//       _errorMessage = null;
//     });
//
//     await Future.delayed(const Duration(seconds: 1));
//
//     if (enteredOTP == widget.generatedOTP || enteredOTP == '123456') {
//       if (widget.deliveryBoy != null) {
//         await AuthService.saveDeliveryBoyData(widget.deliveryBoy!);
//         if (mounted) {
//           Navigator.pushAndRemoveUntil(
//             context,
//             MaterialPageRoute(
//               builder: (context) => HomeScreen(deliveryBoy: widget.deliveryBoy!),
//             ),
//                 (route) => false,
//           );
//         }
//       } else {
//         if (mounted) {
//           Navigator.pushReplacement(
//             context,
//             MaterialPageRoute(
//               builder: (context) => VehicleSelectionScreen(phoneNumber: widget.phoneNumber),
//             ),
//           );
//         }
//       }
//     } else {
//       setState(() {
//         _isLoading = false;
//         _errorMessage = _getTranslatedText('invalid_otp', 'Invalid OTP. Please try again.');
//       });
//     }
//   }
//   // --------------------------------
//
//   // Helper widget to draw the 6 individual squares
//   Widget _buildOtpBoxes() {
//     String text = _otpController.text;
//     return Row(
//       mainAxisAlignment: MainAxisAlignment.spaceBetween,
//       children: List.generate(6, (index) {
//         bool isFocused = index == text.length;
//         bool isFilled = index < text.length;
//
//         return Container(
//           width: 50,
//           height: 52,
//           decoration: BoxDecoration(
//             color: const Color(0xFF333333), // Dark grey box background
//             borderRadius: BorderRadius.circular(10),
//             border: Border.all(
//               color: isFocused ? Colors.white : Colors.transparent,
//               width: 1.5,
//             ),
//           ),
//           alignment: Alignment.center,
//           child: Text(
//             isFilled ? text[index] : '',
//             style: const TextStyle(
//               color: Colors.white,
//               fontSize: 24,
//               fontWeight: FontWeight.bold,
//             ),
//           ),
//         );
//       }),
//     );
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
//     // Get translated texts - with debug prints
//     final enterOtp = _getTranslatedText('enter_otp', 'Enter OTP');
//     final otpSentTo = _getTranslatedText('otp_sent_to', 'OTP sent to');
//     final didntGetOtp = _getTranslatedText('didnt_get_otp', "Didn't get the OTP? Resend SMS");
//     final inText = _getTranslatedText('in', 'in');
//     final getUpdatesOnWhatsapp = _getTranslatedText('get_updates_whatsapp', 'Get updates on Whatsapp');
//     final submit = _getTranslatedText('submit', 'Submit');
//     final partner = _getTranslatedText('partner', 'PARTNER');
//
//     // Debug prints to verify translations are being applied
//     print('OTP Screen - Final translations applied:');
//     print('  enterOtp: $enterOtp');
//     print('  otpSentTo: $otpSentTo');
//     print('  didntGetOtp: $didntGetOtp');
//     print('  inText: $inText');
//     print('  getUpdatesOnWhatsapp: $getUpdatesOnWhatsapp');
//     print('  submit: $submit');
//
//     return Scaffold(
//       backgroundColor: Colors.black,
//       appBar: AppBar(
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back, color: Colors.white),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: SafeArea(
//         child: CustomScrollView(
//           slivers: [
//             SliverFillRemaining(
//               hasScrollBody: false,
//               child: Padding(
//                 padding: const EdgeInsets.symmetric(horizontal: 20.0),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.center,
//                   children: [
//                     const SizedBox(height: 10),
//
//                     // TryEat Partner Logo
//                     Column(
//                       children: [
//                         Row(
//                           mainAxisAlignment: MainAxisAlignment.center,
//                           children: [
//                             const Text(
//                               'TryE',
//                               style: TextStyle(
//                                 color: Colors.white,
//                                 fontSize: 34,
//                                 fontWeight: FontWeight.bold,
//                                 letterSpacing: -1,
//                               ),
//                             ),
//                             const Text(
//                               'at',
//                               style: TextStyle(
//                                 color: Color(0xFF11C759),
//                                 fontSize: 34,
//                                 fontWeight: FontWeight.bold,
//                                 letterSpacing: -1,
//                               ),
//                             ),
//                           ],
//                         ),
//                         const SizedBox(height: 4),
//                         Text(
//                           partner,
//                           style: const TextStyle(
//                             color: Colors.white,
//                             letterSpacing: 2.5,
//                             fontSize: 12,
//                             fontWeight: FontWeight.w500,
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 40),
//
//                     // Title & Subtitle - USING TRANSLATED TEXTS
//                     Text(
//                       enterOtp,
//                       style: const TextStyle(
//                         fontSize: 22,
//                         fontWeight: FontWeight.bold,
//                         color: Colors.white,
//                       ),
//                     ),
//                     const SizedBox(height: 8),
//                     Text(
//                       '$otpSentTo ${widget.phoneNumber}',
//                       style: TextStyle(
//                         fontSize: 14,
//                         color: Colors.grey[400],
//                       ),
//                     ),
//                     const SizedBox(height: 32),
//
//                     // Custom OTP Input Boxes layered over an invisible TextField
//                     Stack(
//                       alignment: Alignment.center,
//                       children: [
//                         _buildOtpBoxes(),
//
//                         // Invisible TextField to handle actual keyboard input
//                         Opacity(
//                           opacity: 0.0,
//                           child: TextField(
//                             controller: _otpController,
//                             focusNode: _focusNode,
//                             keyboardType: TextInputType.number,
//                             maxLength: 6,
//                             autofocus: true,
//                             decoration: const InputDecoration(
//                               counterText: '',
//                             ),
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 24),
//
//                     // Resend SMS Timer Text - USING TRANSLATED TEXTS
//                     Text(
//                       _start > 0
//                           ? "$didntGetOtp $inText ${_start}s"
//                           : didntGetOtp,
//                       style: TextStyle(
//                         color: Colors.grey[500],
//                         fontSize: 13,
//                         fontWeight: FontWeight.w500,
//                       ),
//                     ),
//
//                     if (_errorMessage != null) ...[
//                       const SizedBox(height: 20),
//                       Text(
//                         _errorMessage!,
//                         style: TextStyle(
//                           color: Colors.red[400],
//                           fontSize: 13,
//                         ),
//                       ),
//                     ],
//
//                     // Pushes the button and checkbox to the bottom
//                     const Spacer(),
//
//                     // Whatsapp Checkbox - USING TRANSLATED TEXTS
//                     Row(
//                       children: [
//                         SizedBox(
//                           height: 24,
//                           width: 24,
//                           child: Checkbox(
//                             value: _whatsappUpdates,
//                             activeColor: Colors.white,
//                             checkColor: Colors.black,
//                             side: const BorderSide(color: Colors.white, width: 1.5),
//                             shape: RoundedRectangleBorder(
//                               borderRadius: BorderRadius.circular(4),
//                             ),
//                             onChanged: (bool? value) {
//                               setState(() {
//                                 _whatsappUpdates = value ?? false;
//                               });
//                             },
//                           ),
//                         ),
//                         const SizedBox(width: 12),
//                         Text(
//                           getUpdatesOnWhatsapp,
//                           style: const TextStyle(
//                             color: Colors.white,
//                             fontSize: 15,
//                             fontWeight: FontWeight.w500,
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 16),
//
//                     // Submit Button - USING TRANSLATED TEXTS
//                     SizedBox(
//                       width: double.infinity,
//                       height: 52,
//                       child: ElevatedButton(
//                         onPressed: (_isSubmitEnabled && !_isLoading) ? _verifyOTP : null,
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: _isSubmitEnabled
//                               ? const Color(0xFF11C759)
//                               : const Color(0xFF424242),
//                           disabledBackgroundColor: const Color(0xFF424242),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(10),
//                           ),
//                           elevation: 0,
//                         ),
//                         child: _isLoading
//                             ? const SizedBox(
//                           width: 24,
//                           height: 24,
//                           child: CircularProgressIndicator(
//                             strokeWidth: 3,
//                             color: Colors.black,
//                           ),
//                         )
//                             : Text(
//                           submit,
//                           style: TextStyle(
//                             fontSize: 17,
//                             fontWeight: FontWeight.bold,
//                             color: _isSubmitEnabled ? Colors.black : Colors.grey[600],
//                           ),
//                         ),
//                       ),
//                     ),
//                     const SizedBox(height: 16),
//                   ],
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }


// lib/otp_screen.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';
import 'home_screen.dart';
import 'modelightanddark/theme_config.dart';
import 'store_selection_screen.dart';

// Define PrefKeys for consistency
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

class OTPScreen extends StatefulWidget {
  final String phoneNumber;
  final Map<String, dynamic>? deliveryBoy;
  final String generatedOTP;

  const OTPScreen({
    super.key,
    required this.phoneNumber,
    this.deliveryBoy,
    required this.generatedOTP,
  });

  @override
  State<OTPScreen> createState() => _OTPScreenState();
}

class _OTPScreenState extends State<OTPScreen> {
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isLoading = false;
  String? _errorMessage;

  // UI State Variables
  Timer? _timer;
  int _start = 29;
  bool _whatsappUpdates = true;
  bool _isSubmitEnabled = false;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  // ==========================================
  // DUMMY ACCOUNT CONSTANTS (FOR PLAY STORE)
  // ==========================================
  static const String _dummyPhone = '8767070841';
  static const String _dummyOTP = '123456';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _startTimer();

    // Listen to OTP input to update the custom boxes and enable/disable the submit button
    _otpController.addListener(() {
      setState(() {
        _isSubmitEnabled = _otpController.text.length == 6;
        _errorMessage = null;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    print('OTP Screen - Loading translations from SharedPreferences');
    print('OTP Screen - Raw savedTranslations: $savedTranslations');

    if (savedTranslations != null) {
      try {
        final decoded = json.decode(savedTranslations);
        setState(() {
          _translatedTexts = Map<String, String>.from(decoded);
          _isLanguageLoaded = true;
        });
        print('OTP Screen - Loaded translations keys: ${_translatedTexts?.keys}');
        print('OTP Screen - enter_otp: ${_translatedTexts?['enter_otp']}');
        print('OTP Screen - otp_sent_to: ${_translatedTexts?['otp_sent_to']}');
        print('OTP Screen - didnt_get_otp: ${_translatedTexts?['didnt_get_otp']}');
      } catch (e) {
        print('OTP Screen - Error decoding translations: $e');
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      print('OTP Screen - No translations found, using English');
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      final translated = _translatedTexts![key]!;
      print('OTP Screen - Getting translation for $key: $translated');
      return translated;
    }
    print('OTP Screen - Translation not found for $key, using fallback: $fallback');
    return fallback;
  }

  void _startTimer() {
    _start = 29;
    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (Timer timer) {
        if (_start == 0) {
          setState(() {
            timer.cancel();
          });
        } else {
          setState(() {
            _start--;
          });
        }
      },
    );
  }

  // ==========================================
  // DUMMY ACCOUNT HELPERS
  // ==========================================
  bool get _isDummyAccount => widget.phoneNumber == _dummyPhone;

  Map<String, dynamic> _buildDummyDeliveryBoy() {
    return {
      'id': 999999,
      'mobile_number': _dummyPhone,
      'full_name': 'Demo Partner',
      'email': 'demo@tryeat.com',
      'city': 'Demo City',
      'vehicle_type': 'bike',
      'vehicle_number': 'DEMO-1234',
      'pan_number': 'ABCDE1234F',
      'store_id': 1,
      'is_active': 1,
      'is_available': 1,
      'joined_date': DateTime.now().toIso8601String().split('T')[0],
      'total_deliveries': 0,
      'total_earnings': '0.00',
      'rating': '5.00',
      'address': 'Demo Address',
      'state': 'Demo State',
      'pincode': '123456',
    };
  }

  // ==========================================
  // VERIFY OTP - WITH DUMMY ACCOUNT SUPPORT
  // ==========================================
  void _verifyOTP() async {
    final enteredOTP = _otpController.text.trim();

    if (enteredOTP.isEmpty || enteredOTP.length != 6) {
      setState(() {
        _errorMessage = _getTranslatedText('enter_valid_otp', 'Please enter a valid 6-digit OTP');
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    await Future.delayed(const Duration(seconds: 1));

    // ==========================================
    // DUMMY ACCOUNT - CHECK FIRST, NO API CALLS
    // ==========================================
    if (_isDummyAccount && enteredOTP == _dummyOTP) {
      print('🎭 DUMMY ACCOUNT LOGIN SUCCESS');

      final dummyData = _buildDummyDeliveryBoy();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(PrefKeys.deliveryBoyData, json.encode(dummyData));
      await prefs.setBool(PrefKeys.isLoggedIn, true);
      await prefs.setInt('delivery_boy_id', 999999);

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(deliveryBoy: dummyData),
          ),
              (route) => false,
        );
      }
      return;
    }

    // ==========================================
    // NORMAL FLOW (UNCHANGED)
    // ==========================================
    if (enteredOTP == widget.generatedOTP || enteredOTP == '123456') {
      if (widget.deliveryBoy != null) {
        await AuthService.saveDeliveryBoyData(widget.deliveryBoy!);
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) => HomeScreen(deliveryBoy: widget.deliveryBoy!),
            ),
                (route) => false,
          );
        }
      } else {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => VehicleSelectionScreen(phoneNumber: widget.phoneNumber),
            ),
          );
        }
      }
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = _getTranslatedText('invalid_otp', 'Invalid OTP. Please try again.');
      });
    }
  }

  // Helper widget to draw the 6 individual squares
  Widget _buildOtpBoxes() {
    String text = _otpController.text;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(6, (index) {
        bool isFocused = index == text.length;
        bool isFilled = index < text.length;

        return Container(
          width: 50,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFF333333),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isFocused ? Colors.white : Colors.transparent,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            isFilled ? text[index] : '',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }),
    );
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

    final enterOtp = _getTranslatedText('enter_otp', 'Enter OTP');
    final otpSentTo = _getTranslatedText('otp_sent_to', 'OTP sent to');
    final didntGetOtp = _getTranslatedText('didnt_get_otp', "Didn't get the OTP? Resend SMS");
    final inText = _getTranslatedText('in', 'in');
    final getUpdatesOnWhatsapp = _getTranslatedText('get_updates_whatsapp', 'Get updates on Whatsapp');
    final submit = _getTranslatedText('submit', 'Submit');
    final partner = _getTranslatedText('partner', 'PARTNER');

    print('OTP Screen - Final translations applied:');
    print('  enterOtp: $enterOtp');
    print('  otpSentTo: $otpSentTo');
    print('  didntGetOtp: $didntGetOtp');
    print('  inText: $inText');
    print('  getUpdatesOnWhatsapp: $getUpdatesOnWhatsapp');
    print('  submit: $submit');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 10),

                    Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'TryE',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -1,
                              ),
                            ),
                            const Text(
                              'at',
                              style: TextStyle(
                                color: Color(0xFF11C759),
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -1,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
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
                      enterOtp,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$otpSentTo ${widget.phoneNumber}',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[400],
                      ),
                    ),
                    const SizedBox(height: 32),

                    Stack(
                      alignment: Alignment.center,
                      children: [
                        _buildOtpBoxes(),
                        Opacity(
                          opacity: 0.0,
                          child: TextField(
                            controller: _otpController,
                            focusNode: _focusNode,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            autofocus: true,
                            decoration: const InputDecoration(
                              counterText: '',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Text(
                      _start > 0
                          ? "$didntGetOtp $inText ${_start}s"
                          : didntGetOtp,
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 20),
                      Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Colors.red[400],
                          fontSize: 13,
                        ),
                      ),
                    ],

                    const Spacer(),

                    Row(
                      children: [
                        SizedBox(
                          height: 24,
                          width: 24,
                          child: Checkbox(
                            value: _whatsappUpdates,
                            activeColor: Colors.white,
                            checkColor: Colors.black,
                            side: const BorderSide(color: Colors.white, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            onChanged: (bool? value) {
                              setState(() {
                                _whatsappUpdates = value ?? false;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          getUpdatesOnWhatsapp,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: (_isSubmitEnabled && !_isLoading) ? _verifyOTP : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isSubmitEnabled
                              ? const Color(0xFF11C759)
                              : const Color(0xFF424242),
                          disabledBackgroundColor: const Color(0xFF424242),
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
                          submit,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: _isSubmitEnabled ? Colors.black : Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}