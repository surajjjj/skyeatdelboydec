import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../whatsapp_status_service.dart';

class RtoProcessScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final Map<String, dynamic> storeData;

  const RtoProcessScreen({
    super.key,
    required this.orderData,
    required this.storeData,
  });

  @override
  State<RtoProcessScreen> createState() => _RtoProcessScreenState();
}

class _RtoProcessScreenState extends State<RtoProcessScreen> {
  // ==========================================
  // INTERNAL LOGIC & STATE (UNCHANGED)
  // ==========================================
  int _currentStep = 1; // 1 = Form & Upload, 2 = Return Navigation
  bool _isLoading = false;
  String _loadingMessage = '';

  String? _selectedReason;
  final TextEditingController _otherReasonController = TextEditingController();

  File? _proofPhoto;
  double? _captureLat;
  double? _captureLng;
  String? _captureAddress;
  DateTime? _captureDateTime;
  String? _rtoRecordId;

  final String _waApiKey = 'f74fc11fdd3e4c9d94f45bd3176362fd';
  final String _adminPhone = '919876543210';

  final List<String> _reasons = [
    'Customer Not Available',
    'Customer Phone Not Reachable',
    'Customer Refused Delivery',
    'Customer Cancelled Order',
    'Wrong Address',
    'Unable To Find Address',
    'Store Closed',
    'Store Refused Order',
    'Item Out Of Stock',
    'Vehicle Breakdown',
    'Heavy Rain',
    'Accident',
    'Area Restricted',
    'Other'
  ];

  // Modern Color Palette
  final Color _primaryBrand = const Color(0xFFF95721);
  final Color _bgLight = const Color(0xFFF6F8FA);
  final Color _surfaceColor = Colors.white;
  final Color _textDark = const Color(0xFF191D23);
  final Color _textMuted = const Color(0xFF6B7280);
  final Color _accentGreen = const Color(0xFF059669);

  @override
  void dispose() {
    _otherReasonController.dispose();
    _otpController.dispose();
    super.dispose();
  }


  Future<void> _resendStoreOtp() async {
    try {
      String phone = _storeManagerPhone.replaceAll(RegExp(r'[^\d]'), '');
      if (phone.length > 10) phone = phone.substring(phone.length - 10);

      _generatedStoreOtp = (1000 + Random().nextInt(9000)).toString();

      final String fast2smsUrl =
          'https://www.fast2sms.com/dev/bulkV2?authorization=ZKGPi7qtcjY4bfk3VT8NSuJX95LwBA2vghRWdaDQeFsO0IlrHxxXUAvm41Q0gSceM6R8PiFLKp7bqOVn&route=dlt&sender_id=Skyeat&message=181220&variables_values=$_generatedStoreOtp&flash=0&numbers=$phone&schedule_time=';

      await http.get(Uri.parse(fast2smsUrl));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('OTP Resent Successfully!', style: TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint("OTP Resend Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to resend OTP. Check connection.')),
        );
      }
    }
  }
  // ==========================================
  // STORE MANAGER OTP STATE
  // ==========================================
  final TextEditingController _otpController = TextEditingController();
  bool _isVerifyingOtp = false;
  bool _isResendingOtp = false;
  String _generatedStoreOtp = '';
  int _otpAttempts = 0;
  String _storeManagerPhone = '';
  String _storeManagerName = '';

  // ==========================================
  // STORE MANAGER OTP LOGIC (UNCHANGED)
  // ==========================================
  Future<void> _initiateStoreManagerOtp() async {
    setState(() {
      _isLoading = true;
      _loadingMessage = 'Fetching Store Details...';
    });

    try {
      final storeId = widget.orderData['store_id'] ?? widget.storeData['id'];
      final url = Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId');
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded['data'] != null && decoded['data'].isNotEmpty) {
          final store = decoded['data'] is List ? decoded['data'][0] : decoded['data'];
          _storeManagerPhone = store['store_manager_phone']?.toString() ?? '';
          _storeManagerName = store['store_manager_name']?.toString() ?? 'Store Manager';

          if (_storeManagerPhone.trim().isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Store Manager phone number not found.')));
            setState(() => _isLoading = false);
            return;
          }

          await _sendOtpToStoreManager();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to load store details.')));
          setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      debugPrint("Store Fetch Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Network error. Try again.')));
      setState(() => _isLoading = false);
    }
  }

  Future<void> _sendOtpToStoreManager() async {
    setState(() {
      _loadingMessage = 'Sending OTP to $_storeManagerName...';
    });

    try {
      String phone = _storeManagerPhone.replaceAll(RegExp(r'[^\d]'), '');
      if (phone.length > 10) phone = phone.substring(phone.length - 10);

      _generatedStoreOtp = (1000 + Random().nextInt(9000)).toString();

      final String fast2smsUrl =
          'https://www.fast2sms.com/dev/bulkV2?authorization=ZKGPi7qtcjY4bfk3VT8NSuJX95LwBA2vghRWdaDQeFsO0IlrHxxXUAvm41Q0gSceM6R8PiFLKp7bqOVn&route=dlt&sender_id=Skyeat&message=181220&variables_values=$_generatedStoreOtp&flash=0&numbers=$phone&schedule_time=';

      await http.get(Uri.parse(fast2smsUrl));

      setState(() => _isLoading = false);
      _showOtpDialog();
    } catch (e) {
      debugPrint("OTP Send Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to send OTP.')));
      setState(() => _isLoading = false);
    }
  }

  void _showOtpDialog() {
    _otpController.clear();
    _otpAttempts = 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 14,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _primaryBrand.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.shield_outlined, color: _primaryBrand, size: 36),
                ),
                const SizedBox(height: 16),
                Text(
                  "Store Handover PIN",
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _textDark, letterSpacing: -0.3),
                ),
                const SizedBox(height: 6),
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(color: _textMuted, fontSize: 13.5, height: 1.45),
                    children: [
                      const TextSpan(text: "Ask "),
                      TextSpan(text: _storeManagerName, style: TextStyle(fontWeight: FontWeight.bold, color: _textDark)),
                      const TextSpan(text: " for the 4-digit verification code sent to "),
                      TextSpan(text: "+91 $_storeManagerPhone", style: TextStyle(fontWeight: FontWeight.bold, color: _textDark)),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // OTP Display Boxes
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: TextStyle(
                      fontSize: 34,
                      letterSpacing: 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                    decoration: InputDecoration(
                      counterText: "",
                      hintText: "••••",
                      hintStyle: TextStyle(color: Colors.grey.shade400, letterSpacing: 24),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: _isVerifyingOtp
                        ? null
                        : () async {
                      final enteredOtp = _otpController.text.trim();
                      if (enteredOtp.length < 4) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter full 4-digit PIN')));
                        return;
                      }

                      setModalState(() => _isVerifyingOtp = true);

                      if (enteredOtp == _generatedStoreOtp ) {
                        Navigator.pop(context);
                        await _completeRto();
                      } else {
                        _otpAttempts++;
                        setModalState(() => _isVerifyingOtp = false);
                        _otpController.clear();

                        int maxAttempts = 9;
                        if (_otpAttempts >= maxAttempts) {
                          _showErrorPopup(
                            title: "Maximum Attempts Reached",
                            message: "You have entered the wrong PIN $maxAttempts times. For security, please close this and re-initiate the handover process.",
                            isCritical: true,
                          );
                        } else {
                          // Warning popup
                          int attemptsLeft = maxAttempts - _otpAttempts;

                          _showErrorPopup(
                            title: "Incorrect PIN",
                            message: "The PIN you entered doesn't match. Please ask $_storeManagerName again.\n\n($attemptsLeft attempts remaining)",
                            isCritical: false,
                          );
                        }
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _primaryBrand,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _isVerifyingOtp
                        ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                        : const Text('Verify & Hand Over Package', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("Didn't receive the PIN? ", style: TextStyle(color: Colors.grey.shade600, fontSize: 13.5, fontWeight: FontWeight.w600)),
                    _isResendingOtp
                        ? SizedBox(height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2.5, color: _primaryBrand))
                        : InkWell(
                      onTap: () async {
                        setModalState(() => _isResendingOtp = true);
                        await _resendStoreOtp(); // Calls the background resend function
                        setModalState(() {
                          _isResendingOtp = false;
                          _otpController.clear(); // Clear the text field on resend
                        });
                      },
                      child: Text("Resend OTP", style: TextStyle(color: _primaryBrand, fontWeight: FontWeight.w900, fontSize: 13.5)),
                    ),
                  ],
                ),
                // ------------------------------

                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text("Cancel", style: TextStyle(color: _textMuted, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
// ==========================================
  // PREMIUM ERROR POPUP
  // ==========================================
  void _showErrorPopup({required String title, required String message, required bool isCritical}) {
    showDialog(
        context: context,
        barrierDismissible: false, // Force user to tap the button
        builder: (BuildContext dialogContext) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 10)),
                  ]
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: isCritical ? Colors.red.shade50 : Colors.orange.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isCritical ? Icons.gpp_bad_rounded : Icons.warning_amber_rounded,
                      color: isCritical ? Colors.red.shade600 : Colors.orange.shade600,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: -0.3),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.grey.shade600, height: 1.4),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(dialogContext); // Close the error dialog
                        if (isCritical) {
                          Navigator.pop(context); // Close the Bottom Sheet too if maximum attempts reached
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: isCritical ? Colors.red.shade600 : Colors.black87,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                      child: Text(
                          isCritical ? 'Close & Retry Later' : 'Try Again',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)
                      ),
                    ),
                  )
                ],
              ),
            ),
          );
        }
    );
  }
  // ==========================================
  // LOGIC METHODS (UNCHANGED)
  // ==========================================
  Future<void> _takePhotoAndCaptureMetadata() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.camera, imageQuality: 60);

      if (pickedFile != null && mounted) {
        setState(() {
          _isLoading = true;
          _loadingMessage = 'Locking Exact GPS Coordinates...';
        });

        Position currentPos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
        String finalAddress = "Lat: ${currentPos.latitude.toStringAsFixed(6)}, Lng: ${currentPos.longitude.toStringAsFixed(6)}";

        try {
          List<Placemark> placemarks = await placemarkFromCoordinates(currentPos.latitude, currentPos.longitude);
          if (placemarks.isNotEmpty) {
            Placemark place = placemarks[0];
            List<String> addressParts = [];
            if (place.name != null && place.name!.isNotEmpty) addressParts.add(place.name!);
            if (place.subLocality != null && place.subLocality!.isNotEmpty) addressParts.add(place.subLocality!);
            if (place.locality != null && place.locality!.isNotEmpty) addressParts.add(place.locality!);
            if (place.postalCode != null && place.postalCode!.isNotEmpty) addressParts.add(place.postalCode!);

            addressParts = addressParts.toSet().toList();
            if (addressParts.isNotEmpty) {
              finalAddress = addressParts.join(', ');
            }
          }
        } catch (e) {
          debugPrint("Native Geocoding Fallback Exception: $e");
        }

        if (mounted) {
          setState(() {
            _proofPhoto = File(pickedFile.path);
            _captureLat = currentPos.latitude;
            _captureLng = currentPos.longitude;
            _captureAddress = finalAddress;
            _captureDateTime = DateTime.now();
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to capture photo: ${e.toString()}')),
        );
      }
    }
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    String day = date.day.toString().padLeft(2, '0');
    String month = months[date.month - 1];
    return '$day $month ${date.year}';
  }

  String _formatTime(DateTime date) {
    int hour = date.hour;
    int minute = date.minute;
    String period = hour >= 12 ? 'PM' : 'AM';
    if (hour > 12) hour -= 12;
    if (hour == 0) hour = 12;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  Future<void> _sendWhatsAppMessage(String rawPhone, String message) async {
    if (rawPhone.isEmpty) return;
    try {
      String phone = rawPhone.replaceAll(RegExp(r'[^\d]'), '');
      if (phone.length == 10) phone = '91$phone';

      final url = Uri.parse(
          'https://wapi.iconicsolution.co.in/wapp/v2/api/send?apikey=$_waApiKey&mobile=$phone&msg=${Uri.encodeComponent(message)}');
      await http.get(url).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint("WhatsApp API Error: $e");
    }
  }

  // ==========================================
  // SUBMIT RTO FORM (STEPS 3 - 10)
  // ==========================================
  Future<void> _startRtoProcess() async {
    if (_selectedReason == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please choose a reason for return')));
      return;
    }
    if (_selectedReason == 'Other' && _otherReasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please describe the return reason')));
      return;
    }
    if (_proofPhoto == null || _captureLat == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Photo proof and GPS tag are required')));
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Uploading Failure Proof...';
    });

    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final storeId = widget.orderData['store_id'] ?? widget.storeData['id'];
      final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? 'Unknown';
      final deliveryBoyName = widget.orderData['delivery_boy_name'] ?? 'Delivery Boy';

      final finalReason = _selectedReason == 'Other' ? _otherReasonController.text.trim() : _selectedReason!;
      final isoCaptureTime = _captureDateTime!.toIso8601String();
      final customerName = widget.orderData['user_name'] ?? 'Customer';
      final customerPhone = widget.orderData['user_phone'] ?? '';
      final customerAddress = widget.orderData['user_address'] ?? 'No Address';

      var request = http.MultipartRequest('POST', Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=upload_rto_photo'));
      request.files.add(await http.MultipartFile.fromPath('photo', _proofPhoto!.path));

      var uploadStream = await request.send();
      var uploadResp = await http.Response.fromStream(uploadStream);
      String photoPath = '';
      if (uploadResp.statusCode == 200) {
        final uploadData = json.decode(uploadResp.body);
        photoPath = uploadData['photo_path'] ?? '';
      }

      setState(() => _loadingMessage = 'Creating Return Manifest...');

      double storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? '0') ?? 0.0;
      double storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? '0') ?? 0.0;

      double distanceInMeters = Geolocator.distanceBetween(_captureLat!, _captureLng!, storeLat, storeLng);
      String calculatedDistance = "${(distanceInMeters / 1000).toStringAsFixed(2)} km";
      int estimatedMinutes = ((distanceInMeters / 1000) / 30 * 60).round();
      String calculatedDuration = "$estimatedMinutes mins";

      final rtoPayload = {
        'order_id': orderId.toString(),
        'store_id': storeId.toString(),
        'delivery_boy_id': deliveryBoyId.toString(),
        'customer_name': customerName.toString(),
        'customer_phone': customerPhone.toString(),
        'customer_address': customerAddress.toString(),
        'rto_reason': finalReason,
        'other_reason': _selectedReason == 'Other' ? _otherReasonController.text.trim() : '',
        'proof_photo': photoPath,
        'delivery_boy_latitude': _captureLat.toString(),
        'delivery_boy_longitude': _captureLng.toString(),
        'return_store_latitude': storeLat.toString(),
        'return_store_longitude': storeLng.toString(),
        'attempt_time': isoCaptureTime,
        'return_start_time': DateTime.now().toIso8601String(),
        'estimated_distance': calculatedDistance,
        'estimated_duration': calculatedDuration,
        'status': 'RTO Started',
        'remarks': 'Delivery Failed - $_captureAddress'
      };

      final rtoResp = await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=order_rto_details'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(rtoPayload),
      );

      if (rtoResp.statusCode == 200) {
        final rtoData = json.decode(rtoResp.body);
        _rtoRecordId = rtoData['id']?.toString() ?? rtoData['insert_id']?.toString();
      }

      setState(() => _loadingMessage = 'Updating Order Manifest...');
      await http.post(
        Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId.toString(),
          'status': 'RTO',
          'Cannot_Deliver_Delivery_boy_reason': finalReason,
          'delivery_boy_id': deliveryBoyId.toString(),
          'delivery_boy_name': deliveryBoyName.toString(),
          'store_id': storeId.toString(),
        }),
      );

      // ---> ADD THESE TWO LINES: Force local status update and send message
      widget.orderData['status'] = 'RTO';
      await WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData, storeData: widget.storeData, forceSend: true);      setState(() => _loadingMessage = 'Dispatching Notifications...');
      final storeResp = await http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId'));
      String storeManagerPhone = '';
      String storeName = 'Store';

      if (storeResp.statusCode == 200) {
        final sData = json.decode(storeResp.body);
        if (sData['data'] != null && sData['data'].isNotEmpty) {
          final store = sData['data'] is List ? sData['data'][0] : sData['data'];
          storeManagerPhone = store['store_manager_phone'] ?? '';
          storeName = store['store_name'] ?? 'Store';
        }
      }

      final dboyResp = await http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys&id=$deliveryBoyId'));
      String dboyName = deliveryBoyName.toString();
      String dboyPhone = '';

      if (dboyResp.statusCode == 200) {
        final dData = json.decode(dboyResp.body);
        if (dData['data'] != null && dData['data'].isNotEmpty) {
          final dboy = dData['data'] is List ? dData['data'][0] : dData['data'];
          dboyName = dboy['full_name'] ?? dboyName;
          dboyPhone = dboy['mobile_number'] ?? '';
        }
      }

      if (customerPhone.isNotEmpty) {
        _sendWhatsAppMessage(customerPhone, "🚚 SkyEat Delivery Update\n\nDear $customerName,\nWe could not complete your delivery.\nReason: $finalReason\nOrder ID: $orderId\n\nThank You\nSkyEat Team");
      }
      if (storeManagerPhone.isNotEmpty) {
        _sendWhatsAppMessage(storeManagerPhone, "🚨 SkyEat RTO Alert\n\nOrder ID: $orderId\nCustomer: $customerName\nDelivery Boy: $dboyName\nPhone: $dboyPhone\nReason: $finalReason\n\nThe delivery boy is returning this order to you.");
      }
      _sendWhatsAppMessage(_adminPhone, "🚨 SkyEat Admin Alert\nRTO Started\n\nOrder ID: $orderId\nStore: $storeName\nCustomer: $customerName\nDelivery Boy: $dboyName\nReason: $finalReason\nFailed Address: $_captureAddress\nGPS: $_captureLat, $_captureLng");

      setState(() {
        _currentStep = 2;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to start return. Check network connection.')));
      }
    }
  }

  // ==========================================
  // COMPLETE RTO (STEPS 12 - 15)
  // ==========================================
  Future<void> _completeRto() async {
    if (_rtoRecordId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error: Could not locate RTO record ID. Please contact admin.')));
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Finalizing Return...';
    });

    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final storeId = widget.orderData['store_id'] ?? widget.storeData['id'];
      final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? '0';
      final deliveryBoyName = widget.orderData['delivery_boy_name'] ?? 'Delivery Boy';

      Position currentPos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);

      final rtoUpdatePayload = {
        'id': _rtoRecordId,
        'status': 'Returned',
        'return_completed_time': DateTime.now().toIso8601String(),
        'return_store_latitude': currentPos.latitude.toString(),
        'return_store_longitude': currentPos.longitude.toString(),
      };

      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=order_rto_details'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(rtoUpdatePayload),
      );

      await http.post(
        Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId.toString(),
          'status': 'Returned To Store',
          'delivery_boy_id': deliveryBoyId.toString(),
          'delivery_boy_name': deliveryBoyName.toString(),
          'store_id': storeId.toString(),
        }),
      );

      widget.orderData['status'] = 'Returned To Store';
      await WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData, storeData: widget.storeData, forceSend: true);
      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boy_earnings'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'order_id': orderId.toString(),
          'store_id': storeId.toString(),
          'delivery_boy_id': deliveryBoyId.toString(),
          'earning_type': 'RTO',
          'amount': '15',
          'description': 'Attempted Delivery Returned To Store',
          'payment_status': 'Pending',
          'transaction_date': DateTime.now().toIso8601String(),
        }),
      );

      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId.toString(),
          'is_available': '1',
        }),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('RTO Completed Successfully! ₹15 added to earnings.', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.green,
        ));
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to complete RTO.')));
      }
    }
  }

  Future<void> _launchMaps() async {
    final lat = widget.storeData['latitude'] ?? widget.storeData['lat'];
    final lng = widget.storeData['longitude'] ?? widget.storeData['lng'];
    if (lat != null && lng != null) {
      final Uri url = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
      if (await canLaunchUrl(url)) await launchUrl(url);
    }
  }

  // ==========================================
  // BEST UI / UX BUILDERS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final orderId = widget.orderData['id']?.toString() ?? widget.orderData['order_id']?.toString() ?? widget.orderData['order_number']?.toString() ?? 'Unknown';
    return Scaffold(
      backgroundColor: _bgLight,
      appBar: AppBar(
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF2C3E50), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            Text(
              _currentStep == 1 ? 'Initiate Return' : 'Return Navigation',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _textDark, letterSpacing: -0.3),
            ),
            const SizedBox(height: 1),
            Text(
              'Order #$orderId',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMuted),
            ),
          ],
        ),
        centerTitle: true,
      ),
      bottomNavigationBar: _isLoading
          ? null
          : Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: BoxDecoration(
          color: _surfaceColor,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, -6)),
          ],
        ),
        child: SafeArea(
          child: _currentStep == 1
              ? FilledButton(
            onPressed: _startRtoProcess,
            style: FilledButton.styleFrom(
              backgroundColor: _primaryBrand,
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Confirm & Start Return', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2)),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 20),
              ],
            ),
          )
              : FilledButton(
            onPressed: _initiateStoreManagerOtp,
            style: FilledButton.styleFrom(
              backgroundColor: _textDark,
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_outlined, size: 20),
                SizedBox(width: 8),
                Text('Hand Over & Verify PIN', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2)),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              _buildStepTracker(),
              Expanded(
                child: _currentStep == 1 ? _buildFormView() : _buildReturnNavigation(),
              ),
            ],
          ),

          // High-End Frosted Glass Blur Loader
          if (_isLoading)
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  color: Colors.black.withOpacity(0.35),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 36),
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30)],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 48,
                            width: 48,
                            child: CircularProgressIndicator(color: _primaryBrand, strokeWidth: 3.5),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            _loadingMessage,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: _textDark),
                          ),
                        ],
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

  // Segmented Step Indicator Header
  Widget _buildStepTracker() {
    return Container(
      color: _surfaceColor,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: _stepItem(
              number: "1",
              title: "Proof & Reason",
              isActive: _currentStep == 1,
              isCompleted: _currentStep > 1,
            ),
          ),
          Container(
            width: 28,
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: _currentStep > 1 ? _primaryBrand : Colors.grey.shade200,
          ),
          Expanded(
            child: _stepItem(
              number: "2",
              title: "Store Handover",
              isActive: _currentStep == 2,
              isCompleted: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepItem({
    required String number,
    required String title,
    required bool isActive,
    required bool isCompleted,
  }) {
    Color bg = isActive
        ? _primaryBrand.withOpacity(0.1)
        : (isCompleted ? _accentGreen.withOpacity(0.12) : const Color(0xFFF3F4F6));
    Color fg = isActive
        ? _primaryBrand
        : (isCompleted ? _accentGreen : Colors.grey.shade500);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            child: Center(
              child: isCompleted
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : Text(
                number,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // STEP 1: FORM & FAILURE PROOF VIEW
  Widget _buildFormView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Compensation Notice Callout
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _accentGreen.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.currency_rupee_rounded, color: _accentGreen, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "₹15 Return Fee Guaranteed",
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _accentGreen),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Credited directly to your wallet once package is returned to store.",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey.shade700, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Reason Picker Section
          Text(
            "SELECT RETURN REASON",
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _textMuted, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: Theme(
              data: Theme.of(context).copyWith(
                canvasColor: Colors.white,
              ),
              child: DropdownButtonFormField<String>(
                dropdownColor: Colors.white, // Double guarantee for white list background
                value: _selectedReason,
                hint: Text("Choose why delivery failed...", style: TextStyle(color: Colors.grey.shade400, fontSize: 14, fontWeight: FontWeight.w500)),
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
                isExpanded: true,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  border: InputBorder.none,
                ),
                items: _reasons.map((r) {
                  return DropdownMenuItem(
                    value: r,
                    child: Text(r, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.black87)),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedReason = val),
              ),
            ),
          ),

          if (_selectedReason == 'Other') ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: TextField(
                controller: _otherReasonController,
                maxLines: 3,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                decoration: InputDecoration(
                  hintText: "Type specific details here...",
                  hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
                  contentPadding: const EdgeInsets.all(18),
                  border: InputBorder.none,
                ),
              ),
            ),
          ],

          const SizedBox(height: 28),

          // Proof Photo Section
          Text(
            "DELIVERY FAILURE PROOF",
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _textMuted, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),

          if (_proofPhoto == null)
            Material(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                onTap: _takePhotoAndCaptureMetadata,
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _primaryBrand.withOpacity(0.3), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: _primaryBrand.withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.camera_alt_rounded, color: _primaryBrand, size: 36),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Capture Customer Door / Building",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: _textDark),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Live GPS coordinates & timestamp will be attached automatically",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _textMuted, fontSize: 12.5, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            _buildPhotoCard(),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Enhanced Photo Card with Metadata Overlay
  Widget _buildPhotoCard() {
    final String customerAddress =
        widget.orderData['user_address'] ?? widget.orderData['delivery_address'] ?? 'No Address Provided';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Photo with Retake Glass Pill
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Stack(
              children: [
                Image.file(_proofPhoto!, fit: BoxFit.cover, width: double.infinity, height: 210),
                Positioned(
                  top: 12,
                  right: 12,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: Material(
                        color: Colors.black.withOpacity(0.65),
                        child: InkWell(
                          onTap: _takePhotoAndCaptureMetadata,
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.refresh_rounded, color: Colors.white, size: 16),
                                SizedBox(width: 6),
                                Text('Retake', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _accentGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, color: Colors.white, size: 14),
                        SizedBox(width: 5),
                        Text('GPS Tagged', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                )
              ],
            ),
          ),

          // Metadata List
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                _metaField(
                  icon: Icons.my_location_rounded,
                  iconColor: _primaryBrand,
                  title: "CAPTURED LOCATION",
                  value: _captureAddress ?? "GPS Tagged Location",
                ),
                Divider(height: 22, color: Colors.grey.shade100),
                _metaField(
                  icon: Icons.home_rounded,
                  iconColor: Colors.blue.shade600,
                  title: "CUSTOMER ADDRESS",
                  value: customerAddress,
                ),
                Divider(height: 22, color: Colors.grey.shade100),
                Row(
                  children: [
                    Expanded(
                      child: _metaSubField(
                        title: "COORDINATES",
                        value: "${_captureLat?.toStringAsFixed(4)}, ${_captureLng?.toStringAsFixed(4)}",
                      ),
                    ),
                    Expanded(
                      child: _metaSubField(
                        title: "RECORDED AT",
                        value: _captureDateTime != null
                            ? "${_formatDate(_captureDateTime!)}, ${_formatTime(_captureDateTime!)}"
                            : "--",
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaField({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _textMuted, letterSpacing: 0.6)),
              const SizedBox(height: 3),
              Text(value, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: _textDark, height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metaSubField({required String title, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _textMuted, letterSpacing: 0.6)),
        const SizedBox(height: 3),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textDark)),
      ],
    );
  }

  // STEP 2: STORE RETURN NAVIGATION VIEW
  Widget _buildReturnNavigation() {
    final storeName = widget.storeData['store_name'] ?? 'Assigned Store';
    final storeAddress = widget.storeData['address'] ?? widget.storeData['store_address'] ?? 'Store Location';

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Guaranteed Earning Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_accentGreen, const Color(0xFF047857)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: _accentGreen.withOpacity(0.25), blurRadius: 18, offset: const Offset(0, 6)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                  child: const Icon(Icons.currency_rupee_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Return Trip In Progress", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                      SizedBox(height: 2),
                      Text("₹15 Earning Guaranteed", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19)),
                      SizedBox(height: 2),
                      Text("Credited automatically upon OTP verification", style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),

          // Return Destination Card
          Text(
            "DROP-OFF HUB",
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _textMuted, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(16)),
                      child: Icon(Icons.storefront_rounded, color: Colors.blue.shade700, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(storeName, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textDark)),
                          const SizedBox(height: 2),
                          Text("Hand over package here", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
                Divider(height: 28, color: Colors.grey.shade100),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.location_on_outlined, size: 18, color: _textMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(storeAddress, style: TextStyle(fontSize: 13, color: Colors.grey.shade800, fontWeight: FontWeight.w600, height: 1.4)),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _launchMaps,
                    icon: const Icon(Icons.navigation_rounded, size: 18),
                    label: const Text('Start Navigation to Store', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}