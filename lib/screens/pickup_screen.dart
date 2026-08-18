
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:http_parser/http_parser.dart';

import '../whatsapp_status_service.dart';
import 'active_delivery_screen.dart';

class PickupScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final Map<String, dynamic> storeData;

  const PickupScreen({
    super.key,
    required this.orderData,
    required this.storeData,
  });

  @override
  State<PickupScreen> createState() => _PickupScreenState();
}

class _PickupScreenState extends State<PickupScreen> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  StreamSubscription<Position>? _positionStream;
  Timer? _autoRefreshTimer;

  final Set<Marker> _markers = {};

  bool _hasReachedStore = false;
  bool _isVerified = false;
  bool _isConfirming = false;
  File? _pickupPhoto;
  bool _isPhotoMandatory = true;

  double _storeLat = 0;
  double _storeLng = 0;
  double _distanceInMeters = 0;
  String _eta = "Calculating...";

  bool _isFetchingLocation = true;
  bool _isManualRefreshing = false;
  bool _isAutoRefreshing = false;

  List<Map<String, dynamic>> _orderItems = [];
  List<bool> _itemChecklist = [];

  bool _isChecklistExpanded = true;

  // Upload progress
  double _uploadProgress = 0.0;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _parseItems();
    _setupLocationAndMap();
    _startAutoRefresh();


  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _positionStream?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  // ==========================================
  // PARSE ITEMS FROM SKYMART_ORDER
  // ==========================================
  void _parseItems() {
    final order = widget.orderData;
    List<Map<String, dynamic>> items = [];

    try {
      dynamic rawItems = order['items'] ?? order['order_items'] ?? order['products'] ?? order['cart_items'];

      if (rawItems is String && rawItems.isNotEmpty) {
        try {
          rawItems = json.decode(rawItems);
        } catch (_) {}
      }

      if (rawItems is List && rawItems.isNotEmpty) {
        for (var item in rawItems) {
          if (item is Map<String, dynamic>) {
            items.add({
              'name': item['name'] ?? item['product_name'] ?? item['title'] ?? item['item_name'] ?? 'Item',
              'quantity': int.tryParse(item['quantity']?.toString() ?? item['qty']?.toString() ?? '1') ?? 1,
              'price': double.tryParse(item['price']?.toString() ?? item['unit_price']?.toString() ?? '0') ?? 0,
            });
          } else if (item is String) {
            try {
              final decoded = json.decode(item);
              if (decoded is Map<String, dynamic>) {
                items.add({
                  'name': decoded['name'] ?? decoded['product_name'] ?? decoded['title'] ?? decoded['item_name'] ?? item,
                  'quantity': int.tryParse(decoded['quantity']?.toString() ?? decoded['qty']?.toString() ?? '1') ?? 1,
                  'price': double.tryParse(decoded['price']?.toString() ?? decoded['unit_price']?.toString() ?? '0') ?? 0,
                });
              } else {
                items.add({'name': item, 'quantity': 1, 'price': 0});
              }
            } catch (_) {
              items.add({'name': item, 'quantity': 1, 'price': 0});
            }
          }
        }
      }

      if (items.isEmpty && order['shopify_raw_data'] != null) {
        final rawShopify = order['shopify_raw_data'];
        Map<String, dynamic>? shopifyJson;

        if (rawShopify is Map<String, dynamic>) {
          shopifyJson = rawShopify;
        } else if (rawShopify is String && rawShopify.isNotEmpty) {
          try {
            shopifyJson = json.decode(rawShopify);
          } catch (_) {}
        }

        if (shopifyJson != null && shopifyJson['line_items'] is List) {
          for (var lineItem in shopifyJson['line_items']) {
            if (lineItem is Map<String, dynamic>) {
              items.add({
                'name': lineItem['name'] ?? lineItem['title'] ?? 'Item',
                'quantity': int.tryParse(lineItem['quantity']?.toString() ?? '1') ?? 1,
                'price': double.tryParse(lineItem['price']?.toString() ?? '0') ?? 0,
              });
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error parsing order items: $e');
    }

    if (items.isEmpty) {
      final productName = order['product_name'] ?? order['item_name'] ?? order['title'] ?? 'Order Item';
      items.add({
        'name': productName,
        'quantity': int.tryParse(order['quantity']?.toString() ?? '1') ?? 1,
        'price': double.tryParse(order['price']?.toString() ?? '0') ?? 0,
      });
    }

    _orderItems = items;
    if (_itemChecklist.length != _orderItems.length) {
      _itemChecklist = List.generate(_orderItems.length, (index) => false);
    }
  }

  // ==========================================
  // ULTRA-FAST AUTO REFRESH (1 Second Polling)
  // ==========================================
  void _startAutoRefresh() {
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _silentAutoRefresh();
    });
  }

  bool _hasDataChanged(Map<String, dynamic> oldData, Map<String, dynamic> newData) {
    for (final key in newData.keys) {
      if (oldData[key]?.toString() != newData[key]?.toString()) {
        return true;
      }
    }
    return false;
  }

  Future<void> _silentAutoRefresh() async {
    if (_isAutoRefreshing || _isManualRefreshing) return;
    _isAutoRefreshing = true;

    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final storeId = widget.storeData['id'] ?? widget.orderData['store_id'];

      final orderUrl = 'https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&id=$orderId';
      final storeUrl = 'https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId';

      final List<dynamic> results = await Future.wait([
        http.get(Uri.parse(orderUrl)).timeout(const Duration(seconds: 5)),
        http.get(Uri.parse(storeUrl)).timeout(const Duration(seconds: 5)),
      ]);

      final http.Response orderResp = results[0];
      final http.Response storeResp = results[1];

      bool dataUpdated = false;

      if (orderResp.statusCode == 200) {
        final data = json.decode(orderResp.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final payload = data['data'];
          Map<String, dynamic> newOrderData;
          if (payload is List && payload.isNotEmpty) {
            newOrderData = payload[0] as Map<String, dynamic>;
          } else if (payload is Map) {
            newOrderData = payload as Map<String, dynamic>;
          } else {
            throw Exception("Invalid format");
          }

          if (_hasDataChanged(widget.orderData, newOrderData)) {
            widget.orderData.addAll(newOrderData);
            dataUpdated = true;
            WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData);          }
        }
      }

      if (storeResp.statusCode == 200) {
        final data = json.decode(storeResp.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final payload = data['data'];
          Map<String, dynamic> newStoreData;
          if (payload is List && payload.isNotEmpty) {
            newStoreData = payload[0] as Map<String, dynamic>;
          } else if (payload is Map) {
            newStoreData = payload as Map<String, dynamic>;
          } else {
            throw Exception("Invalid format");
          }

          if (_hasDataChanged(widget.storeData, newStoreData)) {
            widget.storeData.addAll(newStoreData);
            dataUpdated = true;
          }
        }
      }

      if (dataUpdated && mounted) {
        setState(() {
          _storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? widget.storeData['lat']?.toString() ?? '0') ?? _storeLat;
          _storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? widget.storeData['lng']?.toString() ?? '0') ?? _storeLng;
          _parseItems();
          _calculateDistanceAndETA();

          if (_storeLat != 0 && _storeLng != 0) {
            _markers.clear();
            _markers.add(
              Marker(
                markerId: const MarkerId('store_marker'),
                position: LatLng(_storeLat, _storeLng),
                infoWindow: InfoWindow(title: widget.storeData['store_name'] ?? 'Store'),
                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
              ),
            );
          }
        });
      }
    } catch (e) {
      // Silently ignore background polling errors
    } finally {
      _isAutoRefreshing = false;
    }
  }

  // ==========================================
  // MANUAL FULL REFRESH LOGIC
  // ==========================================
  Future<void> _handleFullRefresh() async {
    setState(() {
      _isManualRefreshing = true;
    });

    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final storeId = widget.storeData['id'] ?? widget.orderData['store_id'];

      final orderUrl = 'https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&id=$orderId';
      final storeUrl = 'https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId';

      final List<dynamic> results = await Future.wait([
        http.get(Uri.parse(orderUrl)).timeout(const Duration(seconds: 10)),
        http.get(Uri.parse(storeUrl)).timeout(const Duration(seconds: 10)),
        Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high).catchError((_) => _currentPosition),
      ]);

      final http.Response orderResp = results[0];
      final http.Response storeResp = results[1];
      final Position? latestPos = results[2];

      bool dataUpdated = false;

      if (orderResp.statusCode == 200) {
        final data = json.decode(orderResp.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final payload = data['data'];
          Map<String, dynamic> newOrderData;
          if (payload is List && payload.isNotEmpty) {
            newOrderData = payload[0] as Map<String, dynamic>;
          } else if (payload is Map) {
            newOrderData = payload as Map<String, dynamic>;
          } else {
            throw Exception("Invalid order data format");
          }
          widget.orderData.addAll(newOrderData);
          dataUpdated = true;
        }
      } else {
        throw Exception("Failed to fetch latest order details.");
      }

      if (storeResp.statusCode == 200) {
        final data = json.decode(storeResp.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final payload = data['data'];
          Map<String, dynamic> newStoreData;
          if (payload is List && payload.isNotEmpty) {
            newStoreData = payload[0] as Map<String, dynamic>;
          } else if (payload is Map) {
            newStoreData = payload as Map<String, dynamic>;
          } else {
            throw Exception("Invalid store data format");
          }
          widget.storeData.addAll(newStoreData);
          dataUpdated = true;
        }
      } else {
        throw Exception("Failed to fetch latest store details.");
      }

      if (dataUpdated && mounted) {
        setState(() {
          if (latestPos != null) _currentPosition = latestPos;
          _storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? widget.storeData['lat']?.toString() ?? '0') ?? _storeLat;
          _storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? widget.storeData['lng']?.toString() ?? '0') ?? _storeLng;
          _parseItems();
          _calculateDistanceAndETA();

          if (_storeLat != 0 && _storeLng != 0) {
            _markers.clear();
            _markers.add(
              Marker(
                markerId: const MarkerId('store_marker'),
                position: LatLng(_storeLat, _storeLng),
                infoWindow: InfoWindow(title: widget.storeData['store_name'] ?? 'Store'),
                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
              ),
            );

            if (_mapController != null) {
              _mapController!.animateCamera(
                CameraUpdate.newLatLngZoom(LatLng(_storeLat, _storeLng), 15),
              );
            }
          }

          _isManualRefreshing = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data refreshed successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isManualRefreshing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error refreshing data: ${e.toString().split(':').last.trim()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  // ==========================================
  // FETCH INITIAL STORE COORDINATES & GPS
  // ==========================================
  Future<void> _resolveStoreCoordinates() async {
    double lat = double.tryParse(widget.storeData['latitude']?.toString() ?? widget.storeData['lat']?.toString() ?? '0') ?? 0;
    double lng = double.tryParse(widget.storeData['longitude']?.toString() ?? widget.storeData['lng']?.toString() ?? '0') ?? 0;

    if (lat == 0 || lng == 0) {
      try {
        final storeId = widget.storeData['id'] ?? widget.orderData['store_id'];
        final url = 'https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId';

        final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success' && data['data'] != null) {
            final payload = data['data'];
            Map<String, dynamic> store;
            if (payload is List && payload.isNotEmpty) {
              store = payload[0] as Map<String, dynamic>;
            } else if (payload is Map) {
              store = payload as Map<String, dynamic>;
            } else {
              throw Exception("Format");
            }
            lat = double.tryParse(store['latitude']?.toString() ?? store['lat']?.toString() ?? '0') ?? 0;
            lng = double.tryParse(store['longitude']?.toString() ?? store['lng']?.toString() ?? '0') ?? 0;
          }
        }
      } catch (e) {
        debugPrint('Error fetching live store coordinates: $e');
      }
    }

    if (mounted) {
      setState(() {
        _storeLat = lat;
        _storeLng = lng;
        _isFetchingLocation = false;
      });
    }
  }

  Future<void> _setupLocationAndMap() async {
    await _resolveStoreCoordinates();

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    try {
      Position initialPos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      if (mounted) {
        setState(() {
          _currentPosition = initialPos;
          _calculateDistanceAndETA();
        });
      }
    } catch (e) {
      debugPrint('Could not get initial position: $e');
    }

    if (_storeLat != 0 && _storeLng != 0 && mounted) {
      setState(() {
        _markers.add(
          Marker(
            markerId: const MarkerId('store_marker'),
            position: LatLng(_storeLat, _storeLng),
            infoWindow: InfoWindow(title: widget.storeData['store_name'] ?? 'Store'),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          ),
        );
      });

      if (_mapController != null && _currentPosition != null) {
        _mapController!.animateCamera(CameraUpdate.newLatLngZoom(
            LatLng(_currentPosition!.latitude, _currentPosition!.longitude), 15));
      }
    }

    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
    ).listen((Position position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _calculateDistanceAndETA();
        });

        if (_mapController != null && !_hasReachedStore) {
          _mapController!.animateCamera(CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)));
        }
      }
    });
  }

  void _calculateDistanceAndETA() {
    if (_currentPosition == null || _storeLat == 0 || _storeLng == 0) return;

    _distanceInMeters = Geolocator.distanceBetween(
      _currentPosition!.latitude, _currentPosition!.longitude,
      _storeLat, _storeLng,
    );

    int minutes = (_distanceInMeters / 333).ceil();
    if (minutes < 1) minutes = 1;

    if (_distanceInMeters < 50) {
      _eta = "Arrived";
    } else {
      _eta = "$minutes min";
    }
  }

  // ==========================================
  // ACTIONS
  // ==========================================

  Future<void> _launchMaps() async {
    if (_storeLat == 0 || _storeLng == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Store coordinates not available!'), backgroundColor: Colors.red),
      );
      return;
    }

    final Uri url = Uri.parse('google.navigation:q=$_storeLat,$_storeLng&mode=d');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      final Uri webUrl = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$_storeLat,$_storeLng');
      if (await canLaunchUrl(webUrl)) {
        await launchUrl(webUrl);
      }
    }
  }

  Future<void> _callStore() async {
    final phone = widget.storeData['store_phone']?.toString() ?? widget.storeData['store_manager_phone']?.toString();
    if (phone != null && phone.isNotEmpty) {
      final Uri url = Uri.parse('tel:$phone');
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Store phone number is missing'), backgroundColor: Colors.orange),
      );
    }
  }

  // ==========================================
  // TAKE PHOTO
  // ==========================================
  Future<void> _takePhoto() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 70,
      );

      if (pickedFile != null && mounted) {
        setState(() {
          _pickupPhoto = File(pickedFile.path);
          _uploadProgress = 0.0;
          _isUploading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to capture photo: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ==========================================
  // CONFIRM PICKUP - FIXED (Removed store_id)
  // ==========================================
  Future<void> _confirmPickup() async {
    // Validation
    if (!_isVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please verify all items before confirming pickup'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_isPhotoMandatory && _pickupPhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please capture a photo of the pickup'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Check if any items are checked
    bool hasCheckedItems = _itemChecklist.any((checked) => checked);
    if (!hasCheckedItems) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one item to pickup'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isConfirming = true;
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? '';
      // REMOVED: storeId - not needed for order_delivery_details

      // Build JSON arrays
      List<Map<String, dynamic>> orderItems = _orderItems.map((item) => {
        'name': item['name'] ?? 'Item',
        'qty': item['quantity'] ?? 1,
      }).toList();

      List<Map<String, dynamic>> pickupItems = [];
      List<Map<String, dynamic>> notPickupItems = [];

      for (int i = 0; i < _orderItems.length; i++) {
        if (_itemChecklist[i]) {
          pickupItems.add({
            'name': _orderItems[i]['name'] ?? 'Item',
            'qty': _orderItems[i]['quantity'] ?? 1,
          });
        } else {
          notPickupItems.add({
            'name': _orderItems[i]['name'] ?? 'Item',
            'qty': _orderItems[i]['quantity'] ?? 1,
          });
        }
      }

      // Create multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=order_delivery_details'),
      );

      // Add all fields as form data - NO store_id
      request.fields['order_id'] = orderId.toString();
      request.fields['delivery_boy_id'] = deliveryBoyId.toString();
      request.fields['order_items'] = json.encode(orderItems);
      request.fields['pickup_order_items'] = json.encode(pickupItems);
      request.fields['not_pickup_order_items'] = json.encode(notPickupItems);

      // Add photo file if exists
      if (_pickupPhoto != null) {
        setState(() {
          _uploadProgress = 10.0;
        });

        var fileStream = http.ByteStream(_pickupPhoto!.openRead());
        var fileLength = await _pickupPhoto!.length();

        var multipartFile = http.MultipartFile(
          'store_order_pickup_photo',
          fileStream,
          fileLength,
          filename: 'pickup_${DateTime.now().millisecondsSinceEpoch}.jpg',
          contentType: MediaType('image', 'jpeg'),
        );

        request.files.add(multipartFile);

        setState(() {
          _uploadProgress = 30.0;
        });
      }

      // Send request with timeout
      var streamedResponse = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException('Upload timed out. Please try again.');
        },
      );

      setState(() {
        _uploadProgress = 70.0;
      });

      var response = await http.Response.fromStream(streamedResponse);

      setState(() {
        _uploadProgress = 90.0;
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success') {
          // Success - now update order status
          await _updateOrderStatus(orderId);
        } else {
          throw Exception(data['message'] ?? 'Failed to save pickup details');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }

    } catch (e) {
      if (mounted) {
        setState(() {
          _isConfirming = false;
          _isUploading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red.shade800,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  // ==========================================
  // UPDATE ORDER STATUS TO "Picked Up"
  // ==========================================
  Future<void> _updateOrderStatus(dynamic orderId) async {
    try {
      final response = await http.post(
        Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId.toString(),
          'status': 'Picked Up',
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success') {
          widget.orderData['status'] = 'Picked Up';
          await WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData, storeData: widget.storeData, forceSend: true);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✅ Pickup confirmed successfully!'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 2),
              ),
            );

            // Navigate to ActiveDeliveryScreen
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => ActiveDeliveryScreen(
                  orderData: widget.orderData,
                  storeData: widget.storeData,
                ),
              ),
            );
          }
        } else {
          throw Exception(data['message'] ?? 'Failed to update order status');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  // ==========================================
  // HELPERS FOR AMOUNT
  // ==========================================
  double _getOrderTotalAmount() {
    double amount = 0.0;
    final totalAmount = widget.orderData['total_amount'];
    final grandTotalCut = widget.orderData['grand_total_cut_del_charge'];
    final grandTotal = widget.orderData['grand_total'];

    if (totalAmount != null && totalAmount.toString().trim().isNotEmpty && totalAmount.toString() != 'null') {
      amount = double.tryParse(totalAmount.toString()) ?? 0.0;
    } else if (grandTotalCut != null && grandTotalCut.toString().trim().isNotEmpty && grandTotalCut.toString() != 'null') {
      amount = double.tryParse(grandTotalCut.toString()) ?? 0.0;
    } else if (grandTotal != null && grandTotal.toString().trim().isNotEmpty && grandTotal.toString() != 'null') {
      amount = double.tryParse(grandTotal.toString()) ?? 0.0;
    }
    return amount;
  }

  // ==========================================
  // UI BUILDERS
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final storeName = widget.storeData['store_name'] ?? 'Unknown Store';

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF95721),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Go to Store', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            Text(storeName, style: const TextStyle(fontSize: 13, color: Colors.white70)),
          ],
        ),
        actions: [
          _isManualRefreshing
              ? const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
              ),
            ),
          )
              : IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _handleFullRefresh,
            tooltip: 'Refresh All Data',
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // MAP SECTION
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.35,
                child: _isFetchingLocation
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFFF95721)))
                    : GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: LatLng(_storeLat == 0 ? 20.5937 : _storeLat, _storeLng == 0 ? 78.9629 : _storeLng),
                    zoom: _storeLat == 0 ? 4 : 15,
                  ),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: true,
                  zoomControlsEnabled: false,
                  markers: _markers,
                  onMapCreated: (controller) => _mapController = controller,
                ),
              ),

              // CONTENT SECTION
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStoreInfoCard(),
                        const SizedBox(height: 16),
                        _buildOrderDetailsCard(),
                        const SizedBox(height: 16),
                        _buildItemsChecklistCard(),
                        if (_hasReachedStore) ...[
                          const SizedBox(height: 16),
                          _buildPickupVerificationCard(),
                        ],
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Upload Progress Overlay
          if (_isUploading)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.5),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF95721)),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Uploading Pickup Details...',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_uploadProgress.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: _uploadProgress / 100,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFF95721)),
                          minHeight: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomSheet: _buildBottomBar(),
    );
  }

  Widget _buildStoreInfoCard() {
    final storeName = widget.storeData['store_name'] ?? 'Unknown Store';
    final storeAddress = widget.storeData['full_address'] ?? widget.storeData['address'] ?? 'Address not available';

    String distanceText = "Calculating...";
    if (_currentPosition != null && _storeLat != 0) {
      distanceText = _distanceInMeters > 1000
          ? "${(_distanceInMeters / 1000).toStringAsFixed(1)} km away"
          : "${_distanceInMeters.toStringAsFixed(0)} m away";
    }

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.storefront, color: Color(0xFFF95721), size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    storeName,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(storeAddress, style: const TextStyle(color: Color(0xFF4B5563), fontSize: 13, height: 1.3)),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      Icon(Icons.directions_bike, size: 16, color: Colors.orange.shade900),
                      const SizedBox(width: 6),
                      Text(distanceText, style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      Icon(Icons.access_time, size: 16, color: Colors.green.shade900),
                      const SizedBox(width: 6),
                      Text("ETA: $_eta", style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 28, color: Color(0xFFE5E7EB)),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _callStore,
                    icon: const Icon(Icons.call, size: 18, color: Color(0xFF1F2937)),
                    label: const Text('Call Store', style: TextStyle(color: Color(0xFF1F2937), fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _launchMaps,
                    icon: const Icon(Icons.navigation, size: 18),
                    label: const Text('Navigate', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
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

  Widget _buildOrderDetailsCard() {
    final orderId = widget.orderData['id'] ?? widget.orderData['order_id'] ?? 'N/A';

    final String rawPayment = (widget.orderData['payment_method'] ?? 'PREPAID').toString();
    final String paymentMethodStr = rawPayment.toUpperCase();

    final bool isCOD = paymentMethodStr.contains('CASH') || paymentMethodStr.contains('COD');
    final bool isPending = paymentMethodStr.contains('PENDING');

    final double amount = _getOrderTotalAmount();

    String paymentTitle;
    if (isCOD) {
      paymentTitle = 'COLLECT CASH';
    } else if (isPending) {
      paymentTitle = 'PAYMENT: PENDING';
    } else {
      paymentTitle = 'PAYMENT: $paymentMethodStr';
    }

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Order ID', style: TextStyle(color: Color(0xFF6B7280), fontSize: 12, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(
                  '#$orderId',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isCOD ? Colors.red.shade50 : (isPending ? Colors.orange.shade50 : Colors.green.shade50),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: isCOD ? Colors.red.shade200 : (isPending ? Colors.orange.shade200 : Colors.green.shade200)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    paymentTitle,
                    style: TextStyle(
                      color: isCOD ? Colors.red.shade800 : (isPending ? Colors.orange.shade800 : Colors.green.shade800),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (isCOD || isPending || amount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '₹${amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: isCOD ? Colors.red.shade900 : (isPending ? Colors.orange.shade900 : Colors.green.shade900),
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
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

  Widget _buildItemsChecklistCard() {
    final double amount = _getOrderTotalAmount();
    int pickedCount = _itemChecklist.where((checked) => checked).length;

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _isChecklistExpanded,
          onExpansionChanged: (val) => setState(() => _isChecklistExpanded = val),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          title: const Text(
            'Items to Pick',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF111827)),
          ),
          subtitle: Text(
            '${_orderItems.length} Items total • $pickedCount picked',
            style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13, fontWeight: FontWeight.w500),
          ),
          children: [
            const Divider(height: 1, color: Color(0xFFE5E7EB)),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _orderItems.length,
              separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF3F4F6)),
              itemBuilder: (context, index) {
                final item = _orderItems[index];
                final name = item['name'] ?? 'Item';
                final qty = item['quantity'] ?? 1;

                return CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: const Color(0xFFF95721),
                  checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  side: const BorderSide(color: Color(0xFF9CA3AF), width: 1.5),
                  title: Text(
                    '$name',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _itemChecklist[index] ? Colors.grey.shade500 : const Color(0xFF111827),
                      decoration: _itemChecklist[index] ? TextDecoration.lineThrough : TextDecoration.none,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Qty: $qty',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _itemChecklist[index] ? Colors.grey.shade400 : const Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  value: _itemChecklist[index],
                  onChanged: _hasReachedStore
                      ? (bool? value) {
                    setState(() {
                      _itemChecklist[index] = value ?? false;
                    });
                  }
                      : null,
                );
              },
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: const Color(0xFFF9FAFB),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Picked: $pickedCount/${_orderItems.length}',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF111827), fontSize: 14),
                  ),
                  Text(
                    'Total: ₹${amount.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFF95721), fontSize: 15),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickupVerificationCard() {
    int pickedCount = _itemChecklist.where((checked) => checked).length;
    bool allItemsPicked = pickedCount == _orderItems.length && _orderItems.isNotEmpty;

    return Card(
      color: Colors.orange.shade50,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.orange.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pickup Verification', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF111827))),
            const SizedBox(height: 12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: Colors.green.shade700,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Items Verified & Picked Up', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF111827))),
                  if (pickedCount > 0 && pickedCount < _orderItems.length)
                    Text(
                      '⚠️ ${_orderItems.length - pickedCount} item(s) not picked',
                      style: TextStyle(fontSize: 12, color: Colors.orange.shade700),
                    ),
                  if (allItemsPicked)
                    const Text(
                      '✅ All items picked!',
                      style: TextStyle(fontSize: 12, color: Colors.green),
                    ),
                ],
              ),
              value: _isVerified,
              onChanged: (val) => setState(() => _isVerified = val ?? false),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _takePhoto,
                    icon: Icon(
                      _pickupPhoto == null ? Icons.camera_alt : Icons.check_circle,
                      color: _pickupPhoto == null ? Colors.orange.shade900 : Colors.green.shade800,
                      size: 18,
                    ),
                    label: Text(
                      _pickupPhoto == null
                          ? 'Capture Photo ${_isPhotoMandatory ? '*' : ''}'
                          : 'Photo Captured ✓',
                      style: TextStyle(
                        color: _pickupPhoto == null ? Colors.orange.shade900 : Colors.green.shade800,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: _pickupPhoto == null ? Colors.orange.shade300 : Colors.green.shade300,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    ),
                  ),
                ),
                if (_pickupPhoto != null)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        _pickupPhoto!,
                        width: 50,
                        height: 50,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
              ],
            ),
            if (_isPhotoMandatory && _pickupPhoto == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '* Photo is required',
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    int pickedCount = _itemChecklist.where((checked) => checked).length;
    bool canConfirm = _isVerified && (_pickupPhoto != null || !_isPhotoMandatory) && pickedCount > 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, -5)),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: !_hasReachedStore
              ? FilledButton(
            onPressed: () => setState(() => _hasReachedStore = true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF95721),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('I Have Reached Store', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          )
              : FilledButton(
            onPressed: canConfirm && !_isConfirming ? _confirmPickup : null,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.green.shade600,
              disabledBackgroundColor: Colors.grey.shade300,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: _isConfirming
                ? const SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
                : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Confirm Pickup',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}