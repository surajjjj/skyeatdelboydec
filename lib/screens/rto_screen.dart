import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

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

  final Color _primaryBrand = const Color(0xFFF95721); // Your brand orange

  @override
  void dispose() {
    _otherReasonController.dispose();
    super.dispose();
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
          _loadingMessage = 'Capturing Exact Location Data...';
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
          SnackBar(content: Text('Failed to capture photo or location: ${e.toString()}')),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a reason.')));
      return;
    }
    if (_selectedReason == 'Other' && _otherReasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a custom reason.')));
      return;
    }
    if (_proofPhoto == null || _captureLat == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Proof photo and location are mandatory.')));
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Uploading proof photo...';
    });

    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final storeId = widget.orderData['store_id'] ?? widget.storeData['id'];
      final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? 'Unknown';
      // Extract delivery boy name from order data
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

      setState(() => _loadingMessage = 'Creating RTO record...');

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

      // -----------------------------------------------------
      // UPDATE: Pass Store ID and Delivery Boy details to prevent NULL
      // -----------------------------------------------------
      setState(() => _loadingMessage = 'Updating order status...');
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

      setState(() => _loadingMessage = 'Notifying stakeholders...');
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to initiate RTO. Please check connection.')));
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
      // Extract delivery boy name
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

      // -----------------------------------------------------
      // UPDATE: Pass Store ID and Delivery Boy details to prevent NULL
      // -----------------------------------------------------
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
  // UPDATED MODERN UI BUILDERS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA), // Clean off-white app background
      appBar: AppBar(
        title: const Text('Return To Store', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        centerTitle: true,
      ),
      // Sticky bottom navigation bar for main CTA buttons (Blinkit/Zepto style)
      bottomNavigationBar: _isLoading ? null : Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))
          ],
        ),
        child: SafeArea(
          child: _currentStep == 1
              ? FilledButton(
            onPressed: _startRtoProcess,
            style: FilledButton.styleFrom(
              backgroundColor: _primaryBrand,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Submit & Start Return', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          )
              : FilledButton(
            onPressed: _completeRto,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.black87,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Returned To Store', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
      body: Stack(
        children: [
          _currentStep == 1 ? _buildFormView() : _buildReturnNavigation(),

          // Premium frosted-glass loading overlay
          if (_isLoading)
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                child: Container(
                  color: Colors.white.withOpacity(0.5),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20)],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: _primaryBrand, strokeWidth: 3),
                          const SizedBox(height: 20),
                          Text(
                            _loadingMessage,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
        ],
      ),
    );
  }

  Widget _buildFormView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Why is this order returning?", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87)),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            value: _selectedReason,
            hint: const Text("Select a reason"),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey),
            isExpanded: true,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _primaryBrand, width: 1.5)),
            ),
            items: _reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontWeight: FontWeight.w500)))).toList(),
            onChanged: (val) => setState(() => _selectedReason = val),
          ),

          if (_selectedReason == 'Other') ...[
            const SizedBox(height: 16),
            TextField(
              controller: _otherReasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: "Type specific reason here...",
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _primaryBrand, width: 1.5)),
              ),
            ),
          ],

          const SizedBox(height: 32),
          const Text("Proof of Delivery Failure", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87)),
          const SizedBox(height: 12),

          if (_proofPhoto == null)
            GestureDetector(
              onTap: _takePhotoAndCaptureMetadata,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 40),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300, width: 1.5),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: _primaryBrand.withOpacity(0.1), shape: BoxShape.circle),
                      child: Icon(Icons.camera_alt_rounded, color: _primaryBrand, size: 32),
                    ),
                    const SizedBox(height: 12),
                    const Text('Tap to capture photo', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 4),
                    const Text('Required for return validation', style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ],
                ),
              ),
            )
          else
            _buildPhotoPreviewCard(),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ==========================================
  // UPDATED PREMIUM PHOTO PREVIEW (Retaining ALL Data)
  // ==========================================
  Widget _buildPhotoPreviewCard() {
    final String customerAddress = widget.orderData['user_address'] ?? widget.orderData['delivery_address'] ?? 'No Address Provided';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Image with Retake Button overlay
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Stack(
              children: [
                Image.file(_proofPhoto!, fit: BoxFit.cover, width: double.infinity, height: 200),
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: _takePhotoAndCaptureMetadata,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.75),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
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
                )
              ],
            ),
          ),

          // Data List
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Customer Address
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.home_work_rounded, color: Colors.blue, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Customer Address", style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black54, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(customerAddress, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, height: 1.4, color: Colors.black87)),
                        ],
                      ),
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFEEEEEE)),
                ),

                // 2. Captured Current Location
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_rounded, color: Colors.red, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Captured Current Location", style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black54, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(_captureAddress ?? 'Unknown Location', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, height: 1.4, color: Colors.black87)),
                        ],
                      ),
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFEEEEEE)),
                ),

                // 3. Latitude & Longitude Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Latitude", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(_captureLat?.toStringAsFixed(8) ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.black87)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Longitude", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(_captureLng?.toStringAsFixed(8) ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.black87)),
                        ],
                      ),
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFEEEEEE)),
                ),

                // 4. Captured Date & Time Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Captured Date", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(_captureDateTime != null ? _formatDate(_captureDateTime!) : '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.black87)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Time", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(_captureDateTime != null ? _formatTime(_captureDateTime!) : '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.black87)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildReturnNavigation() {
    final storeName = widget.storeData['store_name'] ?? 'Assigned Store';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.currency_rupee_rounded, color: Colors.green, size: 24),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Return Earning Pending", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13)),
                      SizedBox(height: 4),
                      Text("₹15 will be added to your earnings upon reaching the store.", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 14, height: 1.3)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          const Text("Return Destination", style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Text(storeName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.black87)),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _launchMaps,
              icon: const Icon(Icons.directions_rounded, color: Colors.blue),
              label: const Text('Start Navigation', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 16)),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.blue.withOpacity(0.05),
                side: BorderSide(color: Colors.blue.shade200, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}