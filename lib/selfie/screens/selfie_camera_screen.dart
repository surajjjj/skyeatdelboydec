import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:local_auth/local_auth.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/pref_keys.dart';
import '../../delivery_boy_registration_service.dart';
import '../../home_screen.dart';
import '../../modelightanddark/theme_helper.dart';
import '../../more_options_sheet.dar.dart';
import '../services/selfie_provider.dart';
import '../widgets/face_overlay.dart';

class SelfieCameraScreen extends StatelessWidget {
  const SelfieCameraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SelfieProvider()..initCamera(),
      child: const _SelfieCameraBody(),
    );
  }
}

class _SelfieCameraBody extends StatefulWidget {
  const _SelfieCameraBody();

  @override
  State<_SelfieCameraBody> createState() => _SelfieCameraBodyState();
}

class _SelfieCameraBodyState extends State<_SelfieCameraBody> {
  bool _isLoading = false;
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _translationsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadTranslations();
  }

  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentLanguage = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';

      final savedTranslations = prefs.getString(PrefKeys.translations);
      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            setState(() {
              _translations = Map<String, String>.from(decoded);
              _translationsLoaded = true;
            });
          }
        } catch (e) {
          setState(() {
            _translationsLoaded = true;
          });
        }
      } else {
        setState(() {
          _translationsLoaded = true;
        });
      }
    } catch (e) {
      setState(() {
        _translationsLoaded = true;
      });
    }
  }

  String _translate(String key, String fallback) {
    if (_currentLanguage == 'en') return fallback;
    if (_translations != null && _translations!.containsKey(key)) {
      final value = _translations![key]!;
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  Future<void> _handleNext(SelfieProvider provider) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      if (provider.capturedImagePath != null) {
        await prefs.setString('face_image_path', provider.capturedImagePath!);
      }

      // SHOW SUCCESS DIALOG
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black87,
        builder: (context) => Dialog(
          backgroundColor: const Color(0xFF333333),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40.0, horizontal: 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: const [
                    Icon(Icons.brightness_5, color: Color(0xFF00C853), size: 80),
                    Icon(Icons.check, color: Colors.black, size: 40, weight: 800),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  _translate('selfie_submitted_successfully', 'Selfie submitted successfully'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await prefs.setString('reg_screen', 'payment');

      await Future.delayed(const Duration(milliseconds: 1500));

      if (!mounted) return;

      Navigator.pop(context);

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const PaymentScreen(),
        ),
      );
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_translate('error', 'Error')}: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SelfieProvider>();

    if (!_translationsLoaded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00C853)),
        ),
      );
    }

    if (!provider.isInitialized || provider.cameraController == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00C853)),
        ),
      );
    }

    // ========================================================
    // PREVIEW AFTER CAPTURE
    // ========================================================
    if (provider.capturedImagePath != null) {
      final isDark = ThemeHelper.isDarkMode(context);
      final textColor = isDark ? Colors.white : Colors.black87;
      final iconBgColor = isDark ? const Color(0xff1A1A1A) : const Color(0xFFE0E0E0);
      final iconColor = isDark ? Colors.white : Colors.black87;
      final outlinedButtonBorderColor = isDark ? Colors.white54 : Colors.black54;
      final outlinedButtonTextColor = isDark ? Colors.white : Colors.black87;
      final yesButtonBgColor = isDark ? Colors.white : const Color(0xFF00C853);
      final yesButtonTextColor = isDark ? Colors.black : Colors.white;

      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: _isLoading ? null : () => provider.retakeSelfie(),
          ),
          title: Text(
              _translate('take_selfie', 'Take selfie'),
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)
          ),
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
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Image.file(
                File(provider.capturedImagePath!),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF333333).withOpacity(0.9),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _translate('photo_submitted', 'Photo submitted'),
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00C853).withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_circle, color: Color(0xFF00C853), size: 24),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 24,
              left: 16,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : provider.retakeSelfie,
                icon: const Icon(Icons.cameraswitch, color: Colors.white, size: 18),
                label: Text(
                    _translate('retake', 'Retake'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5A94FF),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
            if (_isLoading)
              Container(
                color: Colors.black45,
                child: const Center(
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
                ),
              ),
          ],
        ),
        floatingActionButton: _isLoading ? null : FloatingActionButton.extended(
          onPressed: () {
            _showHelpBottomSheet(context);
          },
          backgroundColor: const Color(0xFF00C853),
          icon: const Icon(Icons.phone_in_talk, color: Colors.white, size: 20),
          label: Text(
              _translate('help', 'Help'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)
          ),
        ),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.all(16),
          color: Colors.black,
          child: SafeArea(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : () => _handleNext(provider),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00C853),
                  disabledBackgroundColor: const Color(0xFF00C853).withOpacity(0.5),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  _translate('next', 'Next'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // ========================================================
    // LIVE CAMERA SCREEN
    // ========================================================
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(provider.cameraController!),

          CustomPaint(
            painter: FaceOverlayPainter(isPerfectMatch: provider.isPerfectMatch),
            child: Container(),
          ),

          Positioned(
            top: 70,
            left: 0,
            right: 0,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Row(
                  key: ValueKey(provider.currentInstruction),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (provider.isPerfectMatch)
                      const Padding(
                        padding: EdgeInsets.only(right: 8.0),
                        child: Icon(
                          Icons.check_circle,
                          color: Color(0xFF00C853),
                          size: 20,
                        ),
                      ),
                    Text(
                      _translate(
                          provider.getInstructionMessage(provider.currentInstruction),
                        provider.getInstructionMessage(provider.currentInstruction),
                      ),
                      style: TextStyle(
                        color: provider.isPerfectMatch
                            ? const Color(0xFF00C853)
                            : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            top: 55,
            left: 16,
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 28),
                  onPressed: provider.switchCamera,
                ),
                AnimatedOpacity(
                  opacity: provider.showCaptureButton ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 300),
                  child: GestureDetector(
                    onTap: provider.showCaptureButton ? provider.captureSelfie : null,
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showHelpBottomSheet(BuildContext context) {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final iconBgColor = isDark ? const Color(0xff1A1A1A) : const Color(0xFFE0E0E0);
    final iconColor = isDark ? Colors.white : Colors.black87;
    final outlinedButtonBorderColor = isDark ? Colors.white54 : Colors.black54;
    final outlinedButtonTextColor = isDark ? Colors.white : Colors.black87;
    final yesButtonBgColor = isDark ? Colors.white : const Color(0xFF00C853);
    final yesButtonTextColor = isDark ? Colors.black : Colors.white;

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
                    _translate('need_help', 'Need help?'),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: textColor),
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
                _translate('want_to_call_support', 'Want to call Tryeat support?'),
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
                        side: BorderSide(color: outlinedButtonBorderColor),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: Text(
                        _translate('no_dont_call', "No, don't call"),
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
                        padding: const EdgeInsets.symmetric(vertical: 15),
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
                        _translate('yes_call_support', "Yes, call support"),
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
}

// ========================================================
// PLACEHOLDER PAYMENT SCREEN (Ensures code compiles)
// ========================================================



// lib/payment_screen.dart (Updated)



class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  Razorpay? _razorpay;
  bool _isLoading = true;
  bool _isProcessing = false;
  Map<String, dynamic>? _planData;
  int _selectedPlan = 0;
  String? _error;

  final String _razorpayKeyId = 'rzp_live_HUNOMjFHSvTPg9';

  // Translation support
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _translationsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadTranslations();
    _initRazorpay();
    _fetchPlan();
    _startBannerAutoScroll();
  }

  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentLanguage = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';

      final savedTranslations = prefs.getString(PrefKeys.translations);
      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            setState(() {
              _translations = Map<String, String>.from(decoded);
              _translationsLoaded = true;
            });
            return;
          }
        } catch (e) {
          print('Error parsing translations: $e');
        }
      }

      setState(() {
        _translationsLoaded = true;
      });
    } catch (e) {
      print('Error loading translations: $e');
      setState(() {
        _translationsLoaded = true;
      });
    }
  }

  String _translate(String key, String fallback) {
    if (_translations != null && _translations!.containsKey(key)) {
      final value = _translations![key]!;
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  void _initRazorpay() {
    try {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    } catch (e) {
      _showError(_translate('payment_init_failed', 'Payment init failed'));
    }
  }

  @override
  void dispose() {
    _razorpay?.clear();
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _fetchPlan() async {
    try {
      final res = await http.get(Uri.parse(
          'https://tryeat-localadmin.skyeat.in/delivery_boy_registration_plan_api.php?table=delivery_boy_registration_plan'
      ));
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data['success'] == true && data['data'] != null && data['data'].isNotEmpty) {
          setState(() {
            _planData = data['data'][0];
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // PAYMENT SUCCESS
  // ==========================================


  // ==========================================
  // PAYMENT SUCCESS
  // ==========================================
  void _onPaymentSuccess(PaymentSuccessResponse response) async {
    setState(() {
      _isLoading = true;
    });

    print('PAYMENT SUCCESS: ${response.paymentId}');
    // DO NOT set _isProcessing = false here. Keep the loading screen active.

    try {
      final prefs = await SharedPreferences.getInstance();
      final deliveryBoyId = prefs.getInt('delivery_boy_id') ?? 0;

      if (deliveryBoyId == 0) {
        if (mounted) setState(() => _isProcessing = false);
        _showError(_translate('delivery_boy_id_not_found', 'Delivery Boy ID not found'));
        return;
      }

      // 1. Save Payment Transaction
      await DeliveryBoyService.savePaymentTransaction(
        deliveryBoyId: deliveryBoyId,
        razorpayPaymentId: response.paymentId ?? "",
        transactionId: response.orderId ?? "",
        amount: _getAmount(),
        method: "razorpay",
        status: "success",
      );

      // 2. Fetch and Update Location (NON-FATAL)
      try {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (serviceEnabled) {
          LocationPermission permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) {
            permission = await Geolocator.requestPermission();
          }

          if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
            // Get current location
            Position position = await Geolocator.getCurrentPosition(
                desiredAccuracy: LocationAccuracy.high
            );

            // Update database silently
            await DeliveryBoyService.updateLocation(
              deliveryBoyId,
              position.latitude,
              position.longitude,
            );
          } else {
            print('⚠️ Location permission denied. Proceeding without location update.');
          }
        }
      } catch (locError) {
        // Log error but DO NOT interrupt the payment success flow
        print('⚠️ Non-fatal location error during payment success: $locError');
      }

      // 3. Fetch Latest Delivery Boy Data
      final deliveryBoy = await DeliveryBoyService.getDeliveryBoyById(deliveryBoyId);

      // 4. Clear Registration Data so they can't resume registration
      await _clearRegistrationData();

      // 5. ALL operations completed. Stop loading and navigate.
      if (mounted) {
        setState(() => _isProcessing = false);

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => HomeScreen(
              deliveryBoy: deliveryBoy ?? {},
            ),
          ),
              (route) => false,
        );
      }
    } catch (e) {
      if (mounted) setState(() => _isProcessing = false);
      _showError(e.toString());
    }
  }




  // void _onPaymentSuccess(PaymentSuccessResponse response) async {
  //   setState(() => _isProcessing = false);
  //
  //   try {
  //     final prefs = await SharedPreferences.getInstance();
  //     final deliveryBoyId = prefs.getInt('delivery_boy_id') ?? 0;
  //
  //     if (deliveryBoyId == 0) {
  //       _showError(_translate('delivery_boy_id_not_found', 'Delivery Boy ID not found'));
  //       return;
  //     }
  //
  //     await DeliveryBoyService.savePaymentTransaction(
  //       deliveryBoyId: deliveryBoyId,
  //       razorpayPaymentId: response.paymentId ?? "",
  //       transactionId: response.orderId ?? "",
  //       amount: _getAmount(),
  //       method: "razorpay",
  //       status: "success",
  //     );
  //     // 2. Fetch and Update Location (New Code)
  //     try {
  //       bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  //       if (serviceEnabled) {
  //         LocationPermission permission = await Geolocator.checkPermission();
  //         if (permission == LocationPermission.denied) {
  //           permission = await Geolocator.requestPermission();
  //         }
  //
  //         if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
  //           // Get current location
  //           Position position = await Geolocator.getCurrentPosition(
  //               desiredAccuracy: LocationAccuracy.high
  //           );
  //
  //           // Update database silently
  //           await DeliveryBoyService.updateLocation(
  //             deliveryBoyId,
  //             position.latitude,
  //             position.longitude,
  //           );
  //         } else {
  //           print('⚠️ Location permission denied. Proceeding without location update.');
  //         }
  //       }
  //     } catch (locError) {
  //       // Log error but DO NOT interrupt the payment success flow
  //       print('⚠️ Non-fatal location error during payment success: $locError');
  //     }
  //
  //     final deliveryBoy = await DeliveryBoyService.getDeliveryBoyById(deliveryBoyId);
  //
  //     await _clearRegistrationData();
  //
  //     if (mounted) {
  //       Navigator.pushAndRemoveUntil(
  //         context,
  //         MaterialPageRoute(
  //           builder: (_) => HomeScreen(
  //             deliveryBoy: deliveryBoy ?? {},
  //           ),
  //         ),
  //             (route) => false,
  //       );
  //     }
  //   } catch (e) {
  //     _showError(e.toString());
  //   }
  // }

  // ==========================================
  // PAYMENT ERROR
  // ==========================================
  void _onPaymentError(PaymentFailureResponse response) async {
    setState(() => _isProcessing = false);

    try {
      final prefs = await SharedPreferences.getInstance();
      final deliveryBoyId = prefs.getInt('delivery_boy_id') ?? 0;

      if (deliveryBoyId != 0) {
        await DeliveryBoyService.savePaymentTransaction(
          deliveryBoyId: deliveryBoyId,
          razorpayPaymentId: response.error?["metadata"]?["payment_id"] ?? "",
          transactionId: response.error?["metadata"]?["order_id"] ?? "",
          amount: _getAmount(),
          method: "razorpay",
          status: "cancel",
        );
      }
    } catch (e) {
      print(e);
    }

    if (response.code == Razorpay.PAYMENT_CANCELLED) {
      _showError(_translate('payment_cancelled', 'Payment cancelled by user.'));
    } else {
      _showError(response.message ?? _translate('payment_failed', 'Payment failed'));
    }
  }

  // ==========================================
  // EXTERNAL WALLET
  // ==========================================
  void _onExternalWallet(ExternalWalletResponse response) async {
    setState(() => _isProcessing = false);
    print('💳 External Wallet: ${response.walletName}');

    try {
      final prefs = await SharedPreferences.getInstance();
      final deliveryBoyId = prefs.getInt('delivery_boy_id') ?? 0;

      if (deliveryBoyId != 0) {
        await DeliveryBoyService.savePaymentTransaction(
          deliveryBoyId: deliveryBoyId,
          razorpayPaymentId: 'wallet_${DateTime.now().millisecondsSinceEpoch}',
          transactionId: 'wallet_${DateTime.now().millisecondsSinceEpoch}',
          amount: _getAmount(),
          method: response.walletName ?? 'wallet',
          status: 'pending',
        );
      }
    } catch (e) {
      print('Error saving wallet transaction: $e');
    }

    _showError('${_translate('external_wallet_selected', 'External wallet selected')}: ${response.walletName}');
  }


// ==========================================
  // OPEN PAYMENT - UPDATED TO READ ALL SHaredPreferences
  // ==========================================
// ==========================================
  // OPEN PAYMENT
  // ==========================================
  void _openPayment() async {
    // if (_isProcessing) return;
    // if (_planData == null) {
    //   _showError(_translate('plan_not_loaded', 'Plan not loaded'));
    //   return;
    // }

    setState(() {
      _isLoading = true; // Start loading UI
    });

    // setState(() => _isProcessing = true);

    try {
      final prefs = await SharedPreferences.getInstance();

      final phone = prefs.getString('reg_phone') ?? '';
      if (phone.isEmpty) {
        _showError(_translate('phone_required', 'Phone number is required. Please login again.'));
        setState(() => _isProcessing = false);
        return;
      }

      // ✅ FETCH ALL THE DATA SAVED FROM REGISTRATION FORM
      final fullName = prefs.getString('reg_full_name') ?? '';
      final username = prefs.getString('reg_username');
      final email = prefs.getString('reg_email');
      final address = prefs.getString('reg_address');
      final state = prefs.getString('reg_state');
      final pincode = prefs.getString('reg_pincode');
      final vehicleNumber = prefs.getString('reg_vehicle_number');
      final vehicleModel = prefs.getString('reg_vehicle_model');
      final licenseNum = prefs.getString('reg_license_num');
      final licenseExpiry = prefs.getString('reg_license_expiry');
      final aadharNum = prefs.getString('reg_aadhaar');
      final bankName = prefs.getString('reg_bank_name');
      final accNumber = prefs.getString('reg_acc_number');
      final ifsc = prefs.getString('reg_ifsc');
      final upi = prefs.getString('reg_upi');
      final altMobile = prefs.getString('reg_alt_mobile');
      final password = prefs.getString('reg_password');

      // Fetch the uploaded photo paths
      final profilePhoto = prefs.getString('profile_photo_path');
      final idProof = prefs.getString('id_proof_path');
      final drivingLicense = prefs.getString('driving_license_path');

      final vehicle = prefs.getString('reg_vehicle') ?? 'motorcycle';
      final city = prefs.getString('reg_city_name') ?? prefs.getString('reg_city') ?? '';

      final storeDataStr = prefs.getString('reg_storeData') ?? '{}';
      final storeData = json.decode(storeDataStr);

      final panDataStr = prefs.getString('pan_data') ?? '{}';
      final panData = json.decode(panDataStr);
      final panImage = prefs.getString('pan_image_path');

      final docFront = prefs.getString('document_front_path');
      final docBack = prefs.getString('document_back_path');
      final faceImage = prefs.getString('face_image_path');

      if (storeData.isEmpty || storeData['id'] == null) {
        _showError(_translate('store_selection_required', 'Store selection is required.'));
        setState(() => _isProcessing = false);
        return;
      }

      // ✅ STRICT RULE: Use Registration Form Name, fallback to PAN only if totally empty
      final finalNameToPass = fullName.isNotEmpty ? fullName : (panData['fullName'] ?? '');

      // ✅ FINAL DEBUG LOGS (Printed BEFORE saveDeliveryBoy)
      print('====================================');
      print('FULL NAME FROM REGISTRATION FORM: $fullName');
      print('USERNAME: $username');
      print('EMAIL: $email');
      print('PHONE: $phone');
      print('ADDRESS: $address');
      print('CITY: $city');
      print('STATE: $state');
      print('PINCODE: $pincode');
      print('VEHICLE: $vehicle');
      print('VEHICLE NUMBER: $vehicleNumber');
      print('VEHICLE MODEL: $vehicleModel');
      print('LICENSE: $licenseNum');
      print('AADHAAR: [Aadhaar Redacted]'); // Variable holds actual data; logging redacted for privacy compliance.
      print('BANK: $bankName');
      print('ACCOUNT: $accNumber');
      print('IFSC: $ifsc');
      print('UPI: $upi');
      print('====================================');

      // ✅ PASS EVERYTHING TO THE SERVICE
      final result = await DeliveryBoyService.saveDeliveryBoy(
        phoneNumber: phone,
        fullName: finalNameToPass,
        vehicleType: vehicle,
        city: city,
        storeId: storeData['id'] ?? 1,
        panNumber: panData['panNumber'] ?? '',
        panImagePath: panImage,
        documentFrontPath: docFront,
        documentBackPath: docBack,
        faceImagePath: faceImage,
        username: username,
        email: email,
        address: address,
        state: state,
        pincode: pincode,
        vehicleNumber: vehicleNumber,
        vehicleModel: vehicleModel,
        licenseNumber: licenseNum,
        licenseExpiry: licenseExpiry,
        aadharNumber: aadharNum,
        bankName: bankName,
        accountNumber: accNumber,
        ifscCode: ifsc,
        upiId: upi,
        altMobile: altMobile,
        password: password,
        profilePhotoPath: profilePhoto,
        idProofPath: idProof,
        drivingLicensePath: drivingLicense,
      );

      print('DELIVERY BOY API RESPONSE: $result');

      if (!result['success']) {
        _showError(result['error'] ?? _translate('registration_failed', 'Registration failed'));
        setState(() => _isProcessing = false);
        return;
      }

      final deliveryBoyId = result['id'] ?? 0;
      print('CREATED DELIVERY BOY ID: $deliveryBoyId');

      if (deliveryBoyId == 0) {
        _showError(_translate('failed_to_get_id', 'Failed to get delivery boy ID'));
        setState(() => _isProcessing = false);
        return;
      }

      final paymentTxResponse = await DeliveryBoyService.savePaymentTransaction(
        deliveryBoyId: deliveryBoyId,
        razorpayPaymentId: 'pending_${DateTime.now().millisecondsSinceEpoch}',
        transactionId: 'pending_${DateTime.now().millisecondsSinceEpoch}',
        amount: _getAmount(),
        method: 'razorpay',
        status: 'pending',
      );

      print('PAYMENT TRANSACTION RESPONSE: $paymentTxResponse');

      final amount = _getAmount();
      if (amount <= 0) {
        _showError(_translate('invalid_amount', 'Invalid amount'));
        setState(() => _isProcessing = false);
        return;
      }

      final options = {
        'key': _razorpayKeyId,
        'amount': (amount * 100).toInt(),
        'name': 'TryEat Delivery',
        'description': _selectedPlan == 0 ? _translate('full_payment', 'Full Payment') : _translate('installment', 'Installment'),
        'prefill': {
          'contact': phone,
          'email': email != null && email.isNotEmpty ? email : 'delivery@tryeat.com',
        },
        'theme': {'color': '#118C4F'},
      };

      _razorpay!.open(options);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showError('${_translate('error', 'Error')}: ${e.toString()}');
    }
  }
  double _getAmount() {
    if (_planData == null) return 0;
    return _selectedPlan == 0
        ? double.tryParse(_planData!['one_time_full_amount'].toString()) ?? 0
        : 1.0;
  }

  Future<void> _clearRegistrationData() async {
    final prefs = await SharedPreferences.getInstance();

    // We put all keys in a list so it's clean and easy to read
    final keysToRemove = [
      // State & Flow
      'reg_screen', 'reg_phone', 'reg_vehicle', 'reg_city', 'reg_storeData',

      // Personal & Login Data
      'reg_full_name', 'reg_username', 'reg_email', 'reg_alt_mobile',
      'reg_joined_date', 'reg_password',

      // Address Data
      'reg_address', 'reg_pincode', 'reg_city_name', 'reg_state',

      // Vehicle Data
      'reg_vehicle_number', 'reg_vehicle_model',

      // Document & Bank Data
      'reg_license_num', 'reg_license_expiry', 'reg_aadhaar',
      'reg_bank_name', 'reg_acc_number', 'reg_ifsc', 'reg_upi',

      // All Image Paths
      'profile_photo_path', 'id_proof_path', 'driving_license_path',
      'document_front_path', 'document_back_path', 'face_image_path',

      // Ensure any old PAN defaults are purged if they existed before
      'pan_data', 'pan_image_path'
    ];

    // Loop through and safely remove every key
    for (String key in keysToRemove) {
      await prefs.remove(key);
    }
  }

  void _showError(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }
  // ==========================================
  // UPDATED UI METHODS
  // ==========================================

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

    final makePayment = _translate('make_payment', 'Make payment');
    final failedToLoadPlans = _translate('failed_to_load_plans', 'Failed to load plans');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Text(
          makePayment,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => const SelfieCameraScreen(),
              ),
            );
          },
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0xFF7B88FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pie_chart, color: Colors.black, size: 20),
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.green))
          : _planData == null
          ? Center(
        child: Text(
          failedToLoadPlans,
          style: const TextStyle(color: Colors.white),
        ),
      )
          : Column(
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildPlans(),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          _buildBottomButton(),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 70),
        child: FloatingActionButton.extended(
          backgroundColor: const Color(0xFF0F8F46),
          icon: const Icon(Icons.call, color: Colors.white),
          label: Text(
            _translate('help', 'Help'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          onPressed: () {
            _showHelpBottomSheet(context);
          },
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  void _showHelpBottomSheet(BuildContext context) {
    final needHelp = _translate('need_help', 'Need help?');
    final wantToCall = _translate('want_to_call_support', 'Want to call Tryeat support?');
    final noDontCall = _translate('no_dont_call', "No, don't call");
    final yesCallSupport = _translate('yes_call_support', 'Yes, call support');

    const backgroundColor = Color(0xFF1E1E1E);
    const textColor = Colors.white;
    const iconBgColor = Color(0xFF2C2C2E);
    const iconColor = Colors.white;
    const outlinedButtonBorderColor = Colors.white54;
    const outlinedButtonTextColor = Colors.white;
    const yesButtonBgColor = Colors.white;
    const yesButtonTextColor = Colors.black;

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
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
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
                child: const Icon(
                  Icons.phone_in_talk_outlined,
                  color: iconColor,
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                wantToCall,
                style: const TextStyle(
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
                        side: const BorderSide(
                          color: outlinedButtonBorderColor,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      child: Text(
                        noDontCall,
                        style: const TextStyle(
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
                        style: const TextStyle(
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

  final PageController _bannerController = PageController();
  int _currentBanner = 0;
  late Timer _bannerTimer;

  final List<String> _banners = [
    'assets/images/Firstimage1.png',
    'assets/images/secondtryeat2.png',
    'assets/images/thirdtyreat3.png',
  ];

  void _startBannerAutoScroll() {
    _bannerTimer = Timer.periodic(
      const Duration(seconds: 3),
          (timer) {
        if (!_bannerController.hasClients) return;

        int next = _currentBanner + 1;

        if (next >= _banners.length) {
          next = 0;
        }

        _bannerController.animateToPage(
          next,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      },
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(
            height: 220, // Adjust between 200-240 if needed
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PageView.builder(
                controller: _bannerController,
                itemCount: _banners.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentBanner = index;
                  });
                },
                itemBuilder: (context, index) {
                  return Container(
                    color: Colors.black,
                    child: Image.asset(
                      _banners[index],
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.topCenter,
                    ),
                  );
                },
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _banners.length,
                (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: _currentBanner == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _currentBanner == index
                    ? const Color(0xFF0F8F46)
                    : Colors.white30,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildPlans() {
    final fullAmount = double.tryParse(_planData!['one_time_full_amount'].toString()) ?? 0;
    final originalPrice = double.tryParse(_planData!['original_price'].toString()) ?? 0;
    final discount = originalPrice > fullAmount ? originalPrice - fullAmount : 0;

    final selectYourPlan = _translate('select_your_plan', 'SELECT YOUR PLAN');
    final payFullAmount = _translate('pay_full_amount', 'Pay full amount');
    final payNow = _translate('pay_now', 'Pay now');
    final popular = _translate('popular', 'POPULAR');
    final off = _translate('off', 'off');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title Divider
        Row(
          children: [
            const Expanded(child: Divider(color: Colors.white24, thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                selectYourPlan,
                style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
              ),
            ),
            const Expanded(child: Divider(color: Colors.white24, thickness: 1)),
          ],
        ),
        const SizedBox(height: 20),

        // Plan 1: Full Payment
        _planCard(
          title: payFullAmount,
          subtitle: Text(
            '₹${discount > 0 ? discount.toInt() : 420} $off',
            style: const TextStyle(color: Color(0xFF6BB5FF), fontSize: 14, fontWeight: FontWeight.w500),
          ),
          trailing: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('₹${fullAmount.toInt()}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              if (originalPrice > fullAmount)
                Text(
                  '₹${originalPrice.toInt()}',
                  style: TextStyle(color: Colors.grey[500], fontSize: 13, decoration: TextDecoration.lineThrough),
                ),
            ],
          ),
          selected: _selectedPlan == 0,
          isPopular: true,
          popularText: popular,
          onTap: () => setState(() => _selectedPlan = 0),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _planCard({
    required String title,
    required Widget subtitle,
    required Widget trailing,
    required bool selected,
    required bool isPopular,
    required String popularText,
    required VoidCallback onTap,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF1A3826) : const Color(0xFF1E1E1E),
              border: Border.all(
                color: selected ? const Color(0xFF2E8A54) : const Color(0xFF333333),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? Colors.greenAccent : Colors.grey,
                  size: 24,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      subtitle,
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ),
        if (isPopular)
          Positioned(
            top: -10,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: const BoxDecoration(
                color: Color(0xFF7B88FF),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(4),
                  bottomRight: Radius.circular(8),
                ),
              ),
              child: Text(
                popularText,
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomButton() {
    final payNow = _translate('pay_now', 'Pay now');

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      color: Colors.black,
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _isProcessing ? Colors.grey : const Color(0xFF0F8F46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: _isProcessing ? null : _openPayment,
            child: _isProcessing
                ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text(
              payNow,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}