import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math'; // Added for random OTP generation
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/screens/rto_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

import '../whatsapp_status_service.dart';

class ActiveDeliveryScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final Map<String, dynamic> storeData;

  const ActiveDeliveryScreen({
    super.key,
    required this.orderData,
    required this.storeData,
  });

  @override
  State<ActiveDeliveryScreen> createState() => _ActiveDeliveryScreenState();
}

class _ActiveDeliveryScreenState extends State<ActiveDeliveryScreen> with WidgetsBindingObserver {  // YOUR PROVIDED GOOGLE MAPS API KEY
  static const String _googleApiKey = 'AIzaSyBLcNB8R6m1PigssleaaOIsKEJG9zsYtxQ';
  Key _mapKey = UniqueKey();
  GoogleMapController? _mapController;
  Position? _currentPosition;
  Timer? _refreshTimer;
  Timer? _orderTimer;


  bool _isMapReady = false;
  bool _isRecoveringMap = false;

  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};

  double _storeLat = 0;
  double _storeLng = 0;
  double _customerLat = 0;
  double _customerLng = 0;

  String _distanceText = "--";
  String _eta = "Calculating...";
  int _orderMinutesAgo = 0;

  bool _isRefreshing = false;
  bool _isGeocoding = true;
  bool _geocodingFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);    _storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? '0') ?? 0;
    _storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? '0') ?? 0;

    _calculateOrderTime();
    _initLocationAndRouting();

    // 5-second polling for Rider Location, Route, and Order Status Updates
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) => _autoRefreshData());
    // 1-minute polling for "Order placed XX minutes ago"
    _orderTimer = Timer.periodic(const Duration(minutes: 1), (_) => _calculateOrderTime());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _orderTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }



  // ==========================================
  // APP LIFECYCLE (RESUME/BACKGROUND) HANDLING
  // ==========================================
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleAppResumed();
    }
  }

  // Future<void> _handleAppResumed() async {
  //   // 1. Force the Google Map widget to rebuild to fix the Android black screen issue
  //   if (mounted) {
  //     setState(() {
  //       _mapKey = UniqueKey();
  //     });
  //   }
  //
  //   try {
  //     // 2. App may have been asleep for hours/days. Get fresh rider coordinates.
  //     Position newPosition = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  //     _currentPosition = newPosition;
  //
  //     // 3. Recalculate route and ETA from the NEW fresh location to the EXISTING customer location
  //     if (_customerLat != 0 && _customerLng != 0 && !_geocodingFailed) {
  //       await _fetchRouteAndETA();
  //     }
  //
  //     // 4. Update the markers and adjust the camera bounds
  //     if (mounted) {
  //       setState(() {
  //         _updateMarkers();
  //       });
  //     }
  //   } catch (e) {
  //     debugPrint("Error resuming app location: $e");
  //   }
  // }


  Future<void> _handleAppResumed() async {
    if (!mounted) return;
    if (_isRecoveringMap) return; // Prevent multiple rapid resume events

    _isRecoveringMap = true;

    try {
      _isMapReady = false;
      _mapController = null; // Sever tie to old, corrupted map controller

      // 1. Force the Google Map widget to rebuild to fix the Android black screen
      if (mounted) {
        setState(() {
          _mapKey = UniqueKey();
        });
      }

      // Wait a moment for the flutter framework to unmount the old map
      await Future<void>.delayed(const Duration(milliseconds: 300));

      if (!mounted) return;

      // 2. App may have been asleep for hours/days. Get fresh rider coordinates.
      final Position newPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;
      _currentPosition = newPosition;

      // 3. Recalculate route and ETA from the NEW fresh location to the EXISTING customer location
      if (_customerLat != 0 && _customerLng != 0 && !_geocodingFailed) {
        await _fetchRouteAndETA();
      }

      // 4. Update the markers
      if (mounted) {
        setState(() {
          _updateMarkers();
        });
      }

      // DO NOT call _fitMapBounds() here.
      // The NEW GoogleMap widget's onMapCreated callback will handle it safely.

    } catch (e) {
      debugPrint("Error recovering ActiveDeliveryScreen: $e");
    } finally {
      if (mounted) {
        _isRecoveringMap = false;
      }
    }
  }
  // ==========================================
  // DATA EXTRACTION & TIMERS
  // ==========================================
  void _calculateOrderTime() {
    try {
      final orderDateStr = widget.orderData['order_date'] ?? widget.orderData['created_at'];
      if (orderDateStr != null) {
        final orderDate = DateTime.parse(orderDateStr.toString());
        if (mounted) {
          setState(() {
            _orderMinutesAgo = DateTime.now().difference(orderDate).inMinutes;
          });
        }
      }
    } catch (e) {
      _orderMinutesAgo = 0;
    }
  }

  // ==========================================
  // MAP, GEOCODING & DIRECTIONS LOGIC
  // ==========================================
  Future<void> _initLocationAndRouting() async {
    try {
      _currentPosition = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);

      // 1. Convert the physical text address into GPS Coordinates
      await _geocodeCustomerAddress();

      // 2. Fetch the road route if geocoding was successful
      if (!_geocodingFailed) {
        await _fetchRouteAndETA();
      }

      _updateMarkers();
    } catch (e) {
      debugPrint("Error initializing location: $e");
      if (mounted) setState(() => _eta = "Locating...");
    }
  }

  Future<void> _geocodeCustomerAddress() async {
    final String rawAddress = widget.orderData['user_address'] ?? '';

    if (rawAddress.trim().isEmpty) {
      debugPrint('GEOCODING: Address is empty.');
      if (mounted) setState(() { _isGeocoding = false; _geocodingFailed = true; });
      return;
    }

    // Safe normalization for search without modifying the original DB string
    String searchAddress = rawAddress.replaceAll(RegExp(r'\s+'), ' ').trim();

    debugPrint('====================================');
    debugPrint('CUSTOMER ADDRESS BEING SENT: $searchAddress');

    bool geocodeSuccess = false;

    // 1. TRY GOOGLE GEOCODING API
    try {
      final url = 'https://maps.googleapis.com/maps/api/geocode/json?address=${Uri.encodeComponent(searchAddress)}&key=$_googleApiKey';
      final response = await http.get(Uri.parse(url));

      debugPrint('GEOCODING HTTP STATUS: ${response.statusCode}');
      debugPrint('GEOCODING RESPONSE: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final status = data['status'];

        debugPrint('GEOCODING GOOGLE STATUS: $status');

        if (status == 'OK' && data['results'].isNotEmpty) {
          final location = data['results'][0]['geometry']['location'];

          _customerLat = double.parse(location['lat'].toString());
          _customerLng = double.parse(location['lng'].toString());

          debugPrint('GEOCODING SUCCESS (GOOGLE): Lat=$_customerLat, Lng=$_customerLng');
          geocodeSuccess = true;
        } else {
          // Diagnostic output for ZERO_RESULTS, REQUEST_DENIED, etc.
          if (data.containsKey('error_message')) {
            debugPrint('GEOCODING ERROR MESSAGE: ${data['error_message']}');
          }
        }
      }
    } catch (e) {
      debugPrint('Google Geocoding exception: $e');
    }

    // 2. FALLBACK TO FLUTTER GEOCODING PACKAGE
    // If the Google API fails, denies the request, or yields zero results.
    if (!geocodeSuccess) {
      debugPrint('GOOGLE GEOCODING FAILED. ATTEMPTING FALLBACK (geocoding package)...');
      try {
        final locations = await locationFromAddress(searchAddress);
        if (locations.isNotEmpty) {
          _customerLat = locations.first.latitude;
          _customerLng = locations.first.longitude;

          debugPrint('GEOCODING SUCCESS (FALLBACK): Lat=$_customerLat, Lng=$_customerLng');
          geocodeSuccess = true;
        }
      } catch (e) {
        debugPrint('Fallback Geocoding exception: $e');
      }
    }

    // 3. FINAL STATE UPDATE
    if (mounted) {
      setState(() {
        _isGeocoding = false;
        _geocodingFailed = !geocodeSuccess;
      });
    }

    if (!geocodeSuccess) {
      debugPrint('GEOCODING COMPLETELY FAILED: Unable to extract coordinates.');
    }
  }

  // Future<void> _geocodeCustomerAddress() async {
  //   final String rawAddress = widget.orderData['user_address'] ?? '';
  //
  //   if (rawAddress.trim().isEmpty) {
  //     debugPrint('GEOCODING: Address is empty.');
  //     if (mounted) setState(() { _isGeocoding = false; _geocodingFailed = true; });
  //     return;
  //   }
  //
  //   // Safe normalization for search without modifying the original DB string
  //   // This removes excessive spaces or weird formatting that might break the API
  //   String searchAddress = rawAddress.replaceAll(RegExp(r'\s+'), ' ').trim();
  //
  //   debugPrint('====================================');
  //   debugPrint('CUSTOMER ADDRESS BEING SENT: $searchAddress');
  //
  //   try {
  //     final url = 'https://maps.googleapis.com/maps/api/geocode/json?address=${Uri.encodeComponent(searchAddress)}&key=$_googleApiKey';
  //     final response = await http.get(Uri.parse(url));
  //
  //     debugPrint('GEOCODING HTTP STATUS: ${response.statusCode}');
  //     debugPrint('GEOCODING RESPONSE: ${response.body}');
  //
  //     if (response.statusCode == 200) {
  //       final data = json.decode(response.body);
  //       final status = data['status'];
  //
  //       debugPrint('GEOCODING GOOGLE STATUS: $status');
  //
  //       if (status == 'OK' && data['results'].isNotEmpty) {
  //         final location = data['results'][0]['geometry']['location'];
  //
  //         _customerLat = double.parse(location['lat'].toString());
  //         _customerLng = double.parse(location['lng'].toString());
  //
  //         debugPrint('GEOCODING SUCCESS: Lat=$_customerLat, Lng=$_customerLng');
  //
  //         if (mounted) {
  //           setState(() {
  //             _isGeocoding = false;
  //             _geocodingFailed = false;
  //           });
  //         }
  //         return;
  //       } else {
  //         // Diagnostic output for ZERO_RESULTS, REQUEST_DENIED, etc.
  //         if (data.containsKey('error_message')) {
  //           debugPrint('GEOCODING ERROR MESSAGE: ${data['error_message']}');
  //         }
  //       }
  //     }
  //   } catch (e) {
  //     debugPrint('Geocoding exception: $e');
  //   }
  //
  //   // Fallback if the Google API fails, denies the request, or yields zero results.
  //   debugPrint('GEOCODING FAILED: Unable to extract coordinates.');
  //   if (mounted) setState(() { _isGeocoding = false; _geocodingFailed = true; });
  // }
  Future<void> _fetchRouteAndETA() async {
    if (_currentPosition == null || _customerLat == 0 || _customerLng == 0) return;

    try {
      final url = 'https://maps.googleapis.com/maps/api/directions/json?origin=${_currentPosition!.latitude},${_currentPosition!.longitude}&destination=$_customerLat,$_customerLng&key=$_googleApiKey';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final leg = route['legs'][0];

          final String polylineEncoded = route['overview_polyline']['points'];

          if (mounted) {
            setState(() {
              _distanceText = leg['distance']['text'];
              _eta = leg['duration']['text'];

              _polylines.clear();
              _polylines.add(Polyline(
                polylineId: const PolylineId('route'),
                color: Colors.blue.shade700,
                width: 5,
                points: _decodePolyline(polylineEncoded),
              ));
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Directions API error: $e');
    }
  }

  // Google Maps Polyline Decoder function
  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return points;
  }

  Future<void> _autoRefreshData() async {
    if (_isRefreshing) return;
    _isRefreshing = true;

    try {
      // 1. Refresh Live Position
      Position newPosition = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);

      // Calculate distance moved to prevent spamming Google Directions API unnecessarily
      double distanceMoved = 0;
      if (_currentPosition != null) {
        distanceMoved = Geolocator.distanceBetween(
            _currentPosition!.latitude, _currentPosition!.longitude,
            newPosition.latitude, newPosition.longitude
        );
      }

      _currentPosition = newPosition;

      // Only re-fetch the actual road route if the rider moved more than 20 meters
      if (distanceMoved > 20 && !_geocodingFailed) {
        await _fetchRouteAndETA();
      }

      // Store old address to detect if it changes during DB fetch
      String oldAddress = widget.orderData['user_address'] ?? '';

      // 2. Fetch Order updates from your DB for instant payment changes
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final orderUrl = 'https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&id=$orderId';
      final orderResp = await http.get(Uri.parse(orderUrl)).timeout(const Duration(seconds: 4));

      if (orderResp.statusCode == 200) {
        final data = json.decode(orderResp.body);
        if (data['status'] == 'success' && data['data'] != null) {

          Map<String, dynamic> newData = {};
          if (data['data'] is Map) {
            newData = Map<String, dynamic>.from(data['data']);
          } else if (data['data'] is List && data['data'].isNotEmpty) {
            newData = Map<String, dynamic>.from(data['data'][0]);
          }

          if (newData.isNotEmpty && mounted) {
            setState(() {
              widget.orderData.addAll(newData);
            });
            WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData);          }
        }
      }

      // 3. Re-geocode ONLY if the address changed or became newly available
      String newAddress = widget.orderData['user_address'] ?? '';
      bool addressChanged = oldAddress.trim() != newAddress.trim() && newAddress.trim().isNotEmpty;
      bool addressNewlyAvailable = oldAddress.trim().isEmpty && newAddress.trim().isNotEmpty && _geocodingFailed;

      if (addressChanged || addressNewlyAvailable) {
        debugPrint('Address change detected during polling. Retrying geocoding...');
        await _geocodeCustomerAddress();

        // If successful, calculate the route immediately
        if (!_geocodingFailed) {
          await _fetchRouteAndETA();
        }
      }

      if (mounted) {
        setState(() {
          _updateMarkers();
        });
      }
    } catch (e) {
      // Silent fail to prevent UI lag
    } finally {
      _isRefreshing = false;
    }
  }
  void _updateMarkers() {
    if (_currentPosition == null) return;

    _markers.clear();

    // Store Marker (Origin)
    if (_storeLat != 0) {
      _markers.add(Marker(
        markerId: const MarkerId('store'),
        position: LatLng(_storeLat, _storeLng),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: const InfoWindow(title: 'Store'),
      ));
    }

    // Customer Marker (Destination - Blue)
    if (!_geocodingFailed && _customerLat != 0) {
      _markers.add(Marker(
        markerId: const MarkerId('customer'),
        position: LatLng(_customerLat, _customerLng),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: const InfoWindow(title: 'Customer'),
      ));
    }

    // Rider Marker (Live - Green)
    _markers.add(Marker(
      markerId: const MarkerId('rider'),
      position: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      infoWindow: const InfoWindow(title: 'You'),
      anchor: const Offset(0.5, 0.5),
    ));

    // _fitMapBounds();

    if (_isMapReady && _mapController != null) {
      _fitMapBounds();
    }
  }

  // void _fitMapBounds() {
  //   if (_mapController == null || _currentPosition == null || _customerLat == 0) return;
  //
  //   LatLngBounds bounds = LatLngBounds(
  //     southwest: LatLng(
  //       _currentPosition!.latitude < _customerLat ? _currentPosition!.latitude : _customerLat,
  //       _currentPosition!.longitude < _customerLng ? _currentPosition!.longitude : _customerLng,
  //     ),
  //     northeast: LatLng(
  //       _currentPosition!.latitude > _customerLat ? _currentPosition!.latitude : _customerLat,
  //       _currentPosition!.longitude > _customerLng ? _currentPosition!.longitude : _customerLng,
  //     ),
  //   );
  //   _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
  // }

  Future<void> _fitMapBounds() async {
    if (!mounted ||
        !_isMapReady ||
        _mapController == null ||
        _currentPosition == null ||
        _customerLat == 0 ||
        _customerLng == 0) {
      return;
    }

    try {
      LatLngBounds bounds = LatLngBounds(
        southwest: LatLng(
          _currentPosition!.latitude < _customerLat ? _currentPosition!.latitude : _customerLat,
          _currentPosition!.longitude < _customerLng ? _currentPosition!.longitude : _customerLng,
        ),
        northeast: LatLng(
          _currentPosition!.latitude > _customerLat ? _currentPosition!.latitude : _customerLat,
          _currentPosition!.longitude > _customerLng ? _currentPosition!.longitude : _customerLng,
        ),
      );

      await _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
    } catch (e) {
      debugPrint('Map camera recovery failed safely: $e');
    }
  }
  // ==========================================
  // ACTIONS
  // ==========================================
  Future<void> _launchCall(String phone) async {
    final Uri url = Uri.parse('tel:$phone');
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  Future<void> _launchWhatsApp(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri url = Uri.parse('whatsapp://send?phone=$cleanPhone');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('WhatsApp not installed')));
    }
  }

  // ---> UPDATED NAVIGATION LOGIC <---
  Future<void> _launchGoogleMapsNavigation() async {
    final String address = widget.orderData['user_address'] ?? '';

    // Primary flow: Use precise Latitude and Longitude
    if (_customerLat != 0 && _customerLng != 0) {
      // Direct intent for Google Maps App
      final Uri androidAppUrl = Uri.parse('google.navigation:q=$_customerLat,$_customerLng&mode=d');
      // Universal Web Fallback
      final Uri webUrl = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$_customerLat,$_customerLng&travelmode=driving');

      try {
        if (Platform.isAndroid && await canLaunchUrl(androidAppUrl)) {
          await launchUrl(androidAppUrl, mode: LaunchMode.externalApplication);
          return;
        }
      } catch (e) {
        debugPrint('App URL launch failed: $e');
      }

      if (await canLaunchUrl(webUrl)) {
        await launchUrl(webUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not open Google Maps. Please install the app.'))
          );
        }
      }
    }
    // Fallback flow: Use Address String if Geocoding failed but address exists
    else if (address.trim().isNotEmpty && address != 'No Address') {
      debugPrint('Navigating using string address fallback: $address');
      final Uri fallbackWebUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}');

      if (await canLaunchUrl(fallbackWebUrl)) {
        await launchUrl(fallbackWebUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Navigation unavailable for this address.'))
          );
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Customer address is not available for navigation.'))
        );
      }
    }
  }
  // ==========================================
  // UI BUILDERS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. FULL SCREEN GOOGLE MAP
          GoogleMap(
            key: _mapKey, // <--- ADD THIS LINE
            initialCameraPosition: CameraPosition(
              target: LatLng(
                  _customerLat != 0 ? _customerLat : (_currentPosition?.latitude ?? 20.5937),
                  _customerLng != 0 ? _customerLng : (_currentPosition?.longitude ?? 78.9629)
              ),
              zoom: 15,
            ),
            myLocationEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: false,
            mapToolbarEnabled: false,
            markers: _markers,
            polylines: _polylines,
            // onMapCreated: (controller) => _mapController = controller,

        onMapCreated: (controller) {
          if (!mounted) return;

          _mapController = controller;
          _isMapReady = true;

          // PostFrameCallback guarantees the widget tree has finished drawing
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_isMapReady) return;
            _fitMapBounds();
          });
        },

          ),

          // Loading overlay if geocoding
          if (_isGeocoding)
            Positioned.fill(
              child: Container(
                color: Colors.white.withOpacity(0.7),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text("Finding customer location...", style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),

          // 2. TOP CARDS (ETA & Order Timer)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildEtaCard(),
                  const SizedBox(height: 10),
                  _buildOrderTimerCard(),
                ],
              ),
            ),
          ),

          // 3. DRAGGABLE BOTTOM SHEET (Customer Card & Actions)
          _buildDraggableCustomerSheet(),
        ],
      ),
    );
  }

  Widget _buildEtaCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Arriving in", style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold)),
              Text(_geocodingFailed ? "N/A" : _eta, style: const TextStyle(color: Colors.green, fontSize: 24, fontWeight: FontWeight.w900)),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                const Icon(Icons.route, color: Colors.blue, size: 20),
                const SizedBox(height: 4),
                Text(_geocodingFailed ? "--" : _distanceText, style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderTimerCard() {
    Color timerColor = Colors.green;
    if (_orderMinutesAgo > 45) {
      timerColor = Colors.red;
    } else if (_orderMinutesAgo > 30) {
      timerColor = Colors.orange;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: timerColor.withOpacity(0.9),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: timerColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Center(
        child: Text(
          "Order placed $_orderMinutesAgo minutes ago",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildDraggableCustomerSheet() {
    return DraggableScrollableSheet(
      initialChildSize: 0.45,
      minChildSize: 0.25,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 15, offset: Offset(0, -5))],
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40, height: 5,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildCustomerDetails(),
                  const SizedBox(height: 20),
                  _buildPaymentBanner(),
                  const SizedBox(height: 24),
                  _buildActionButtons(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomerDetails() {
    final String fullName = widget.orderData['user_name'] ?? 'Customer';
    final String phone = widget.orderData['user_phone'] ?? '';
    final String address = widget.orderData['user_address'] ?? 'No Address';
    final String landmark = widget.orderData['landmark'] ?? '';
    final String instructions = widget.orderData['delivery_notes'] ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.black87), overflow: TextOverflow.ellipsis),
            ),
            Row(
              children: [
                // Only show if we have valid coordinates OR a valid address string to fall back on
                if ((_customerLat != 0 && _customerLng != 0) || (address != 'No Address' && address.trim().isNotEmpty)) ...[
                  IconButton(
                    onPressed: _launchGoogleMapsNavigation,
                    icon: const Icon(Icons.navigation, color: Colors.blueAccent),
                    style: IconButton.styleFrom(backgroundColor: Colors.blue.shade50),
                  ),
                  const SizedBox(width: 8),
                ],
                IconButton(
                  onPressed: () => _launchCall(phone),
                  icon: const Icon(Icons.phone, color: Colors.indigo),
                  style: IconButton.styleFrom(backgroundColor: Colors.indigo.shade50),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => _launchWhatsApp(phone),
                  icon: const Icon(Icons.chat, color: Colors.green),
                  style: IconButton.styleFrom(backgroundColor: Colors.green.shade50),
                ),
              ],
            )
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.location_on, color: Colors.red, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_geocodingFailed)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Text("Unable to locate exact coordinates on map. Showing rough area.", style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  Text(address, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black87)),
                  if (landmark.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text("Landmark: $landmark", style: const TextStyle(fontSize: 13, color: Colors.grey)),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (instructions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.orange, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(instructions, style: TextStyle(fontSize: 13, color: Colors.orange.shade900))),
              ],
            ),
          )
        ]
      ],
    );
  }

  Widget _buildPaymentBanner() {
    final String paymentMethodStr = (widget.orderData['payment_method'] ?? '').toString().trim().toUpperCase();

    final bool isCOD = paymentMethodStr == 'COD' || paymentMethodStr.contains('CASH');
    final bool isPending = paymentMethodStr == 'PENDING';

    double amount = 0.0;

    final totalAmount = widget.orderData['total_amount'];
    final grandTotalCut = widget.orderData['grand_total_cut_del_charge'];

    if (totalAmount != null && totalAmount.toString() != 'null') {
      double parsedTotal = double.tryParse(totalAmount.toString()) ?? 0.0;
      if (parsedTotal > 0) {
        amount = parsedTotal;
      }
    }

    if (amount == 0.0 && grandTotalCut != null && grandTotalCut.toString() != 'null') {
      amount = double.tryParse(grandTotalCut.toString()) ?? 0.0;
    }

    if (isCOD) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            const Text("COLLECT CASH", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 16)),
            const SizedBox(height: 4),
            Text("₹${amount.toStringAsFixed(2)}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
          ],
        ),
      );
    } else if (isPending) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.orange.shade600,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            const Text("PAYMENT PENDING", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 16)),
            const SizedBox(height: 4),
            Text("₹${amount.toStringAsFixed(2)}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
            const SizedBox(height: 4),
            const Text("CONFIRM ONLINE PAYMENT OR COLLECT CASH", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ),
      );
    } else {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.green.shade600,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          children: [
            Text("PREPAID", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 18)),
            const SizedBox(height: 4),
            Text("DO NOT COLLECT CASH", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
          ],
        ),
      );
    }
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DeliveryConfirmationScreen(
                    orderData: widget.orderData,
                    storeData: widget.storeData,
                    orderMinutesAgo: _orderMinutesAgo,
                  ),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF95721),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Reached Customer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) => CannotFindAddressSheet(orderData: widget.orderData),
                  );
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('I Cannot Find Address', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RtoProcessScreen(
                        orderData: widget.orderData,
                        storeData: widget.storeData,
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: Colors.red.shade300),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text('Cannot Deliver', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =================================================
// I CANNOT FIND ADDRESS - CONTACT SHEET
// =================================================
class CannotFindAddressSheet extends StatefulWidget {
  final Map<String, dynamic> orderData;
  const CannotFindAddressSheet({super.key, required this.orderData});

  @override
  State<CannotFindAddressSheet> createState() => _CannotFindAddressSheetState();
}

class _CannotFindAddressSheetState extends State<CannotFindAddressSheet> {
  bool _isLoadingStore = true;
  String _storeManagerName = 'Store Manager';
  String _storeManagerPhone = '';

  @override
  void initState() {
    super.initState();
    _fetchStoreManagerDetails();
  }

  Future<void> _fetchStoreManagerDetails() async {
    try {
      final storeId = widget.orderData['store_id'];

      if (storeId == null) {
        if (mounted) setState(() => _isLoadingStore = false);
        return;
      }

      final url = Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores');
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        List<dynamic> storeList = [];
        if (decoded is List) {
          storeList = decoded;
        } else if (decoded is Map && decoded.containsKey('data')) {
          storeList = decoded['data'] is List ? decoded['data'] : [];
        }

        final store = storeList.firstWhere(
              (s) => s['id'].toString() == storeId.toString() || s['store_id'].toString() == storeId.toString(),
          orElse: () => null,
        );

        if (store != null && mounted) {
          setState(() {
            _storeManagerName = store['store_manager_name']?.toString().isNotEmpty == true
                ? store['store_manager_name'].toString()
                : 'Store Manager';
            _storeManagerPhone = store['store_manager_phone']?.toString() ?? '';
            _isLoadingStore = false;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint("Failed to fetch store details: $e");
    }
    if (mounted) {
      setState(() => _isLoadingStore = false);
    }
  }

  Future<void> _launchCall(String phone) async {
    final Uri url = Uri.parse('tel:$phone');
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    final String customerName = widget.orderData['user_name'] ?? 'Customer';
    final String customerPhone = widget.orderData['user_phone'] ?? '';
    final bool hasStorePhone = _storeManagerPhone.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 5,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 20),
          const Text("Need Help?", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black87)),
          const SizedBox(height: 4),
          const Text("Choose whom you want to contact.", style: TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w600)),
          const SizedBox(height: 24),

          _buildContactCard(
            title: "👤 Customer",
            name: customerName,
            phone: customerPhone,
            buttonText: "Call Customer",
            isAvailable: customerPhone.isNotEmpty,
            onTap: () => _launchCall(customerPhone),
            unavailableText: "Customer phone not available",
          ),
          const SizedBox(height: 16),

          _isLoadingStore
              ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
              : _buildContactCard(
            title: "🏪 Store Manager",
            name: _storeManagerName,
            phone: _storeManagerPhone,
            buttonText: "Call Store Manager",
            isAvailable: hasStorePhone,
            onTap: () => _launchCall(_storeManagerPhone),
            unavailableText: "Store manager phone number not available.",
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildContactCard({
    required String title,
    required String name,
    required String phone,
    required String buttonText,
    required bool isAvailable,
    required VoidCallback onTap,
    required String unavailableText,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.black87)),
          const SizedBox(height: 8),
          Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black54)),
          if (isAvailable) Text(phone, style: const TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(height: 16),
          if (!isAvailable)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(unavailableText, style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isAvailable ? onTap : null,
              icon: const Icon(Icons.phone, size: 18),
              label: Text(buttonText, style: const TextStyle(fontWeight: FontWeight.bold)),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.blue.shade600,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade600,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DeliveryConfirmationScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final Map<String, dynamic> storeData;
  final int orderMinutesAgo;

  const DeliveryConfirmationScreen({
    super.key,
    required this.orderData,
    required this.storeData,
    required this.orderMinutesAgo,
  });

  @override
  State<DeliveryConfirmationScreen> createState() => _DeliveryConfirmationScreenState();
}


class _DeliveryConfirmationScreenState extends State<DeliveryConfirmationScreen> {
  int _currentStep = 1; // 1: OTP, 2: Payment COD, 3: QR (Online), 4: Photo, 5: Cancel Order
  bool _isLoading = false;
  String _loadingMessage = '';
  bool _isSubmittingPayment = false;

  // OTP State
  final TextEditingController _otpController = TextEditingController();
  int _otpAttempts = 0;
  String _generatedOtp = '';

  // Payment State
  double _amountToCollect = 0;
  String _qrImageUrl = '';
  String _razorpayLinkId = '';
  Timer? _qrTimer;
  int _qrCountdown = 600; // 10 minutes

  // Photo State
  File? _deliveryPhoto;
  File? _deliveryFacePhoto;
  Position? _deliveryProofPos;
  String _deliveryProofAddress = '';
  DateTime? _deliveryProofTime;

  // Cancel Order State
  String? _selectedCancelReason;
  final TextEditingController _otherCancelReasonController = TextEditingController();
  final String _waApiKey = 'f74fc11fdd3e4c9d94f45bd3176362fd';
  final String _adminPhone = '919876543210';

  final List<String> _cancelReasons = [
    'Customer Changed Mind',
    'Customer Ordered by Mistake',
    'Customer Refused Delivery',
    'Customer Not Available',
    'Customer Phone Switched Off',
    'Wrong Address',
    'Duplicate Order',
    'Payment Issue',
    'Long Delivery Time',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _calculateAmount();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sendOtpToCustomer();
    });
  }

  @override
  void dispose() {
    _otpController.dispose();
    _otherCancelReasonController.dispose();
    _qrTimer?.cancel();
    super.dispose();
  }

  // ==========================================
  // AMOUNT CALCULATION & OTP (UNCHANGED)
  // ==========================================
  void _calculateAmount() {
    final totalAmount = widget.orderData['total_amount'];
    final grandTotalCut = widget.orderData['grand_total_cut_del_charge'];

    if (totalAmount != null && totalAmount.toString() != 'null') {
      _amountToCollect = double.tryParse(totalAmount.toString()) ?? 0.0;
    }

    if (_amountToCollect == 0.0 && grandTotalCut != null && grandTotalCut.toString() != 'null') {
      _amountToCollect = double.tryParse(grandTotalCut.toString()) ?? 0.0;
    }
  }

  Future<void> _sendOtpToCustomer() async {
    setState(() { _isLoading = true; _loadingMessage = 'Generating OTP...'; });
    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      String phone = widget.orderData['user_phone'] ?? '';
      phone = phone.replaceAll(RegExp(r'[^\d]'), '');
      if (phone.length > 10) phone = phone.substring(phone.length - 10);

      if (phone.isEmpty) {
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer phone number is missing.')));
        return;
      }

      _generatedOtp = (1000 + Random().nextInt(9000)).toString();
      final String fast2smsUrl = 'https://www.fast2sms.com/dev/bulkV2?authorization=ZKGPi7qtcjY4bfk3VT8NSuJX95LwBA2vghRWdaDQeFsO0IlrHxxXUAvm41Q0gSceM6R8PiFLKp7bqOVn&route=dlt&sender_id=Skyeat&message=181220&variables_values=$_generatedOtp&flash=0&numbers=$phone&schedule_time=';

      await http.get(Uri.parse(fast2smsUrl));
      await http.post(
        Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId.toString(),
          'delivery_otp': _generatedOtp,
        }),
      );

      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('OTP SMS sent successfully!')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error sending OTP: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtp() async {
    final enteredOtp = _otpController.text.trim();
    if (enteredOtp.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter 4-digit OTP')));
      return;
    }

    setState(() { _isLoading = true; _loadingMessage = 'Verifying OTP...'; });
    await Future.delayed(const Duration(milliseconds: 500));

    if (enteredOtp == _generatedOtp) {
      _proceedToPaymentCheck();
    } else {
      _otpAttempts++;
      if (_otpAttempts >= 3) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Max attempts reached. Please call customer.')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid OTP. Please try again.')));
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  void _proceedToPaymentCheck() {
    final paymentStr = (widget.orderData['payment_method'] ?? '').toString().trim().toUpperCase();

    if (paymentStr == 'ONLINE' || paymentStr == 'PREPAID' || paymentStr == 'PAID') {
      setState(() => _currentStep = 4);
    } else if (paymentStr == 'COD' || paymentStr.contains('CASH') || paymentStr == 'PENDING') {
      setState(() => _currentStep = 2);
    } else {
      if (_amountToCollect <= 0) {
        setState(() => _currentStep = 4);
      } else {
        setState(() => _currentStep = 2);
      }
    }
  }

  // ==========================================
  // CANCEL ORDER LOGIC (NEW)
  // ==========================================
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


  Future<void> _submitCancellation() async {
    if (_selectedCancelReason == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a cancellation reason.')));
      return;
    }
    if (_selectedCancelReason == 'Other' && _otherCancelReasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a custom reason.')));
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Processing Cancellation...';
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      final storeId = widget.orderData['store_id'] ?? widget.storeData['id'];

      // Extract Delivery Boy Data (From Widget first, fallback to SharedPreferences)
      final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? prefs.getString('delivery_boy_id') ?? '0';
      final deliveryBoyName = widget.orderData['delivery_boy_name'] ?? prefs.getString('delivery_boy_name') ?? 'Delivery Boy';

      final finalReason = _selectedCancelReason == 'Other' ? _otherCancelReasonController.text.trim() : _selectedCancelReason!;
      final customerName = widget.orderData['user_name'] ?? 'Customer';
      final customerPhone = widget.orderData['user_phone'] ?? '';

      // STEP 1: Update skymart_order
      await http.post(
        Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId.toString(),
          'status': 'Cancelled',
          'payment_status': 'Cancelled',
          'failed_reason': 'Customer Cancelled',
          'Cannot_Deliver_Delivery_boy_reason': finalReason,
          'customer_cancel_reason': finalReason, // Fallback for DB Schema safety
          'delivery_boy_id': deliveryBoyId.toString(), // CRITICAL: Kept intact
          'delivery_boy_name': deliveryBoyName.toString(), // CRITICAL: Kept intact
          'store_id': storeId.toString(), // CRITICAL: Kept intact
          'updated_at': DateTime.now().toIso8601String()
        }),
      );

      // Force local status update and send message
      widget.orderData['status'] = 'Cancelled';
      await WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData, storeData: widget.storeData, forceSend: true);
      // STEP 2: Update delivery_boys (Make available)
      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId.toString(),
          'is_available': '1'
        }),
      );

      // NOTE: delivery_boy_earnings insert intentionally SKIPPED on cancellation.
      // No "Attempt Fee" row is created anymore.

      // STEP 3 (was STEP 4): Fetch Store Manager Phone
      String storeManagerPhone = '';
      try {
        final storeResp = await http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId'));
        if (storeResp.statusCode == 200) {
          final sData = json.decode(storeResp.body);
          if (sData['data'] != null && sData['data'].isNotEmpty) {
            final store = sData['data'] is List ? sData['data'][0] : sData['data'];
            storeManagerPhone = store['store_manager_phone'] ?? '';
          }
        }
      } catch (e) {
        debugPrint('Store fetch error: $e');
      }

      // STEP 4 (was STEP 5): Send WhatsApp Notifications
      if (customerPhone.isNotEmpty) {
        _sendWhatsAppMessage(customerPhone, "Your SkyEat order has been cancelled.\nReason:\n$finalReason");
      }
      if (storeManagerPhone.isNotEmpty) {
        _sendWhatsAppMessage(storeManagerPhone, "Customer cancelled Order #$orderId.\nReason:\n$finalReason");
      }
      _sendWhatsAppMessage(_adminPhone, "Order #$orderId cancelled by customer.\nReason:\n$finalReason");

      // SUCCESS: Navigate to Home/Dashboard
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Order Cancelled Successfully.'),
          backgroundColor: Colors.orange,
        ));
        Navigator.popUntil(context, (route) => route.isFirst); // Returns to Dashboard
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to cancel order: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Future<void> _submitCancellation() async {
  //   if (_selectedCancelReason == null) {
  //     ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a cancellation reason.')));
  //     return;
  //   }
  //   if (_selectedCancelReason == 'Other' && _otherCancelReasonController.text.trim().isEmpty) {
  //     ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a custom reason.')));
  //     return;
  //   }
  //
  //   setState(() {
  //     _isLoading = true;
  //     _loadingMessage = 'Processing Cancellation...';
  //   });
  //
  //   try {
  //     final prefs = await SharedPreferences.getInstance();
  //
  //     final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
  //     final storeId = widget.orderData['store_id'] ?? widget.storeData['id'];
  //
  //     // Extract Delivery Boy Data (From Widget first, fallback to SharedPreferences)
  //     final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? prefs.getString('delivery_boy_id') ?? '0';
  //     final deliveryBoyName = widget.orderData['delivery_boy_name'] ?? prefs.getString('delivery_boy_name') ?? 'Delivery Boy';
  //
  //     final finalReason = _selectedCancelReason == 'Other' ? _otherCancelReasonController.text.trim() : _selectedCancelReason!;
  //     final customerName = widget.orderData['user_name'] ?? 'Customer';
  //     final customerPhone = widget.orderData['user_phone'] ?? '';
  //
  //     // STEP 1: Update skymart_order
  //     await http.post(
  //       Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
  //       headers: {'Content-Type': 'application/json'},
  //       body: json.encode({
  //         'id': orderId.toString(),
  //         'status': 'Cancelled',
  //         'payment_status': 'Cancelled',
  //         'failed_reason': 'Customer Cancelled',
  //         'Cannot_Deliver_Delivery_boy_reason': finalReason,
  //         'customer_cancel_reason': finalReason, // Fallback for DB Schema safety
  //         'delivery_boy_id': deliveryBoyId.toString(), // CRITICAL: Kept intact
  //         'delivery_boy_name': deliveryBoyName.toString(), // CRITICAL: Kept intact
  //         'store_id': storeId.toString(), // CRITICAL: Kept intact
  //         'updated_at': DateTime.now().toIso8601String()
  //       }),
  //     );
  //
  //     // ---> ADD THESE TWO LINES: Force local status update and send message
  //     widget.orderData['status'] = 'Cancelled';
  //     WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData);
  //
  //     // STEP 2: Update delivery_boys (Make available)
  //     await http.post(
  //       Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
  //       headers: {'Content-Type': 'application/json'},
  //       body: json.encode({
  //         'id': deliveryBoyId.toString(),
  //         'is_available': '1'
  //       }),
  //     );
  //
  //     // STEP 3: Insert delivery_boy_earnings (Attempt Fee)
  //     await http.post(
  //       Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boy_earnings'),
  //       headers: {'Content-Type': 'application/json'},
  //       body: json.encode({
  //         'order_id': orderId.toString(),
  //         'store_id': storeId.toString(),
  //         'delivery_boy_id': deliveryBoyId.toString(),
  //         'earning_type': 'Attempt',
  //         'amount': '15',
  //         'payment_status': 'Pending',
  //         'description': 'Customer Cancelled Order',
  //         'transaction_date': DateTime.now().toIso8601String()
  //       }),
  //     );
  //
  //     // STEP 4: Fetch Store Manager Phone
  //     String storeManagerPhone = '';
  //     try {
  //       final storeResp = await http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId'));
  //       if (storeResp.statusCode == 200) {
  //         final sData = json.decode(storeResp.body);
  //         if (sData['data'] != null && sData['data'].isNotEmpty) {
  //           final store = sData['data'] is List ? sData['data'][0] : sData['data'];
  //           storeManagerPhone = store['store_manager_phone'] ?? '';
  //         }
  //       }
  //     } catch (e) {
  //       debugPrint('Store fetch error: $e');
  //     }
  //
  //     // STEP 5: Send WhatsApp Notifications
  //     if (customerPhone.isNotEmpty) {
  //       _sendWhatsAppMessage(customerPhone, "Your SkyEat order has been cancelled.\nReason:\n$finalReason");
  //     }
  //     if (storeManagerPhone.isNotEmpty) {
  //       _sendWhatsAppMessage(storeManagerPhone, "Customer cancelled Order #$orderId.\nReason:\n$finalReason");
  //     }
  //     _sendWhatsAppMessage(_adminPhone, "Order #$orderId cancelled by customer.\nReason:\n$finalReason");
  //
  //     // SUCCESS: Navigate to Home/Dashboard
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
  //         content: Text('Order Cancelled Successfully. ₹15 Attempt Fee Added.'),
  //         backgroundColor: Colors.orange,
  //       ));
  //       Navigator.popUntil(context, (route) => route.isFirst); // Returns to Dashboard
  //     }
  //
  //   } catch (e) {
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to cancel order: $e')));
  //     }
  //   } finally {
  //     if (mounted) setState(() => _isLoading = false);
  //   }
  // }

  // ==========================================
  // RAZORPAY & PHOTO LOGIC (UNCHANGED)
  // ==========================================
  Future<void> _generateRazorpayQr() async {
    setState(() { _isLoading = true; _loadingMessage = 'Generating QR Payment...'; });
    try {
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];
      const String keyId = 'rzp_live_HUNOMjFHSvTPg9';
      const String keySecret = '0W4N92jj8yJXUASk6fCsmrn6';
      final String basicAuth = 'Basic ${base64Encode(utf8.encode('$keyId:$keySecret'))}';

      final response = await http.post(
        Uri.parse('https://api.razorpay.com/v1/payment_links'),
        headers: {'Authorization': basicAuth, 'Content-Type': 'application/json'},
        body: json.encode({
          "amount": (_amountToCollect * 100).toInt(),
          "currency": "INR",
          "accept_partial": false,
          "description": "SkyEat Order #$orderId",
          "customer": {
            "name": widget.orderData['user_name'] ?? 'Customer',
            "contact": widget.orderData['user_phone'] ?? ''
          },
          "notify": {"sms": false, "email": false}
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        final String shortUrl = data['short_url'];
        _razorpayLinkId = data['id'];
        _qrImageUrl = 'https://api.qrserver.com/v1/create-qr-code/?size=250x250&data=${Uri.encodeComponent(shortUrl)}';

        setState(() { _currentStep = 3; _qrCountdown = 600; });
        _startQrTimer();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to generate Razorpay link.')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to generate QR.')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startQrTimer() {
    _qrTimer?.cancel();
    _qrTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_qrCountdown > 0) {
        setState(() => _qrCountdown--);
        if (_qrCountdown % 5 == 0) _checkRazorpayStatus();
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _checkRazorpayStatus() async {
    if (_razorpayLinkId.isEmpty) return;
    try {
      const String keyId = 'rzp_live_HUNOMjFHSvTPg9';
      const String keySecret = '0W4N92jj8yJXUASk6fCsmrn6';
      final String basicAuth = 'Basic ${base64Encode(utf8.encode('$keyId:$keySecret'))}';

      final response = await http.get(
        Uri.parse('https://api.razorpay.com/v1/payment_links/$_razorpayLinkId'),
        headers: {'Authorization': basicAuth},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'paid') {
          _qrTimer?.cancel();
          if (mounted) {
            setState(() { _isLoading = true; _loadingMessage = 'Payment Successful...'; });
            await Future.delayed(const Duration(seconds: 1));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment Received Successfully!'), backgroundColor: Colors.green));
            setState(() { _isLoading = false; _currentStep = 4; });
          }
        }
      }
    } catch (e) {}
  }

  Future<void> _takeDeliveryPhoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera, imageQuality: 50);

    if (pickedFile != null) {
      setState(() { _isLoading = true; _loadingMessage = 'Capturing Delivery Proof...'; });

      try {
        _deliveryProofPos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
        _deliveryProofTime = DateTime.now();
        List<Placemark> placemarks = await placemarkFromCoordinates(_deliveryProofPos!.latitude, _deliveryProofPos!.longitude);
        if(placemarks.isNotEmpty) {
          _deliveryProofAddress = "${placemarks[0].name}, ${placemarks[0].locality}, ${placemarks[0].postalCode}";
        }
      } catch (e) {
        _deliveryProofAddress = "Location Unavailable";
      }

      setState(() {
        _deliveryPhoto = File(pickedFile.path);
        _isLoading = false;
      });
    }
  }

  Future<void> _takeFacePhoto() async {
    final picker = ImagePicker();
    final faceFile = await picker.pickImage(source: ImageSource.camera, preferredCameraDevice: CameraDevice.front, imageQuality: 50);

    if (faceFile != null) {
      setState(() { _isLoading = true; _loadingMessage = 'Capturing Face Photo...'; });
      await Future.delayed(const Duration(milliseconds: 300));
      setState(() { _deliveryFacePhoto = File(faceFile.path); _isLoading = false; });
    }
  }

  Future<void> _completeDeliveryFlow() async {
    if (_isSubmittingPayment) return;
    setState(() { _isSubmittingPayment = true; _isLoading = true; });

    try {
      final prefs = await SharedPreferences.getInstance();
      final orderId = widget.orderData['id'] ?? widget.orderData['order_id'];

      final deliveryBoyId = widget.orderData['delivery_boy_id'] ?? prefs.getString('delivery_boy_id') ?? '0';
      final deliveryBoyName = widget.orderData['delivery_boy_name'] ?? prefs.getString('delivery_boy_name') ?? '';

      setState(() => _loadingMessage = 'Uploading Photos...');
      String photoPath = '';
      String facePhotoPath = '';

      if (_deliveryPhoto != null) {
        var req = http.MultipartRequest('POST', Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=upload_delivery_proof_photo'));
        req.files.add(await http.MultipartFile.fromPath('delivery_proof_photo', _deliveryPhoto!.path));

        if (_deliveryFacePhoto != null) {
          req.files.add(await http.MultipartFile.fromPath('delivery_proof_photo_face', _deliveryFacePhoto!.path));
        }

        var res = await http.Response.fromStream(await req.send());
        if (res.statusCode == 200) {
          final decoded = json.decode(res.body);
          if (decoded['uploads'] != null) {
            photoPath = decoded['uploads']['delivery_proof_photo'] ?? '';
            facePhotoPath = decoded['uploads']['delivery_proof_photo_face'] ?? '';
          } else {
            photoPath = decoded['photo_path'] ?? '';
          }
        }
      }

      final paymentMethodStr = (widget.orderData['payment_method'] ?? '').toString().trim().toUpperCase();
      bool isPrepaid = paymentMethodStr == 'ONLINE' || paymentMethodStr == 'PREPAID' || paymentMethodStr == 'PAID';

      String finalPaymentMethod = 'Cash';
      String paymentType = 'COD';

      if (isPrepaid) {
        finalPaymentMethod = 'Online';
        paymentType = 'Prepaid';
      } else {
        if (_razorpayLinkId.isNotEmpty) {
          finalPaymentMethod = 'Online';
          paymentType = 'Prepaid';
        } else {
          finalPaymentMethod = 'Cash';
          paymentType = 'COD';
        }
      }

      setState(() => _loadingMessage = 'Saving Transaction...');
      Map<String, dynamic> transactionData = {
        'order_id': orderId.toString(),
        'store_id': widget.storeData['id'].toString(),
        'delivery_boy_id': deliveryBoyId.toString(),
        'customer_name': widget.orderData['user_name'] ?? 'Customer',
        'customer_phone': widget.orderData['user_phone'] ?? '',
        'customer_address': widget.orderData['user_address'] ?? '',
        'payment_method': finalPaymentMethod,
        'payment_type': paymentType,
        'amount': _amountToCollect.toString(),
        'payment_status': 'Success',
        'delivery_proof_photo': photoPath,
        'delivery_proof_photo_face': facePhotoPath,
        'delivery_photo_latitude': _deliveryProofPos?.latitude.toString() ?? '0.0',
        'delivery_photo_longitude': _deliveryProofPos?.longitude.toString() ?? '0.0',
        'delivery_photo_address': _deliveryProofAddress,
        'delivery_photo_taken_at': _deliveryProofTime?.toIso8601String() ?? DateTime.now().toIso8601String(),
      };

      if (finalPaymentMethod == 'Online') {
        transactionData['razorpay_order_id'] = _razorpayLinkId.isEmpty ? 'PREPAID' : _razorpayLinkId;
        transactionData['payment_gateway'] = 'Razorpay';
      } else {
        transactionData['collected_by'] = deliveryBoyId.toString();
        transactionData['collected_at'] = DateTime.now().toIso8601String();
        transactionData['submitted_to_store'] = 'No';
      }

      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_payment_transactions'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(transactionData),
      );

      setState(() => _loadingMessage = 'Updating Order Status...');
      await http.post(
        Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId.toString(),
          'status': 'Delivered',
          'payment_status': 'Paid',
          'delivery_boy_id': deliveryBoyId.toString(),
          'delivery_boy_name': deliveryBoyName.toString(),
          'store_id': widget.storeData['id'].toString(),
          'delivered_order_date': DateTime.now().toIso8601String()
        }),
      );

      // ---> ADD THESE TWO LINES: Force local status update and send message
      widget.orderData['status'] = 'Delivered';
      await WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData, storeData: widget.storeData, forceSend: true);
      setState(() => _loadingMessage = 'Updating Status...');
      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId.toString(),
          'is_available': '1'
        }),
      );

      setState(() => _loadingMessage = 'Saving Earnings...');
      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boy_earnings'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'order_id': orderId.toString(),
          'store_id': widget.storeData['id'].toString(),
          'delivery_boy_id': deliveryBoyId.toString(),
          'earning_type': 'Delivery',
          'amount': '45',
          'payment_status': 'Pending',
          'description': 'Successful Delivery',
          'transaction_date': DateTime.now().toIso8601String()
        }),
      );

      bool earnedBonus = false;
      if (widget.orderMinutesAgo < 25) {
        earnedBonus = true;
        await http.post(
          Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boy_earnings'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'order_id': orderId.toString(),
            'store_id': widget.storeData['id'].toString(),
            'delivery_boy_id': deliveryBoyId.toString(),
            'earning_type': 'Bonus',
            'amount': '10',
            'payment_status': 'Pending',
            'description': 'Fast Delivery Bonus',
            'transaction_date': DateTime.now().toIso8601String()
          }),
        );
      }

      setState(() => _loadingMessage = 'Completing Delivery...');
      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted) {
        Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (context) => DeliverySuccessScreen(
                  orderData: widget.orderData,
                  earnedBonus: earnedBonus,
                )
            )
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to complete: $e')));
    } finally {
      if (mounted) setState(() { _isLoading = false; _isSubmittingPayment = false; });
    }
  }

  // ==========================================
  // UI BUILDERS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
            _currentStep == 5 ? 'Cancel Order' : 'Complete Delivery',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: true,
        leading: _currentStep == 5
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _currentStep = 2))
            : null,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              _buildStepIndicator(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _buildActiveStep(),
                ),
              ),
            ],
          ),

          if (_isLoading)
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(
                  color: Colors.black.withOpacity(0.2),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 40),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, spreadRadius: 5)],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            height: 50, width: 50,
                            child: CircularProgressIndicator(color: Color(0xFFF95721), strokeWidth: 4),
                          ),
                          const SizedBox(height: 24),
                          Text(_loadingMessage, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.black87), textAlign: TextAlign.center),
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

  Widget _buildStepIndicator() {
    if (_currentStep == 5) return const SizedBox(); // Hide step indicator on Cancel Screen

    int activeVisualStep = 1;
    if (_currentStep == 2 || _currentStep == 3) activeVisualStep = 2;
    if (_currentStep == 4) activeVisualStep = 3;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Row(
        children: [
          _stepPill(1, "OTP", activeVisualStep >= 1),
          _stepLine(activeVisualStep >= 2),
          _stepPill(2, "Payment", activeVisualStep >= 2),
          _stepLine(activeVisualStep >= 3),
          _stepPill(3, "Verify", activeVisualStep >= 3),
        ],
      ),
    );
  }

  Widget _stepPill(int step, String label, bool isActive) {
    return Expanded(
      flex: 2,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFF95721) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.white : Colors.grey.shade600,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepLine(bool isActive) {
    return Expanded(
      flex: 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 3,
        color: isActive ? const Color(0xFFF95721) : Colors.grey.shade200,
      ),
    );
  }

  Widget _buildActiveStep() {
    switch (_currentStep) {
      case 1: return _buildOtpStep();
      case 2: return _buildCodStep();
      case 3: return _buildQrStep();
      case 4: return _buildPhotoStep();
      case 5: return _buildCancelOrderStep(); // New Cancel Step
      default: return const SizedBox();
    }
  }

  // ==========================================
  // STEP 1: OTP UI
  // ==========================================
  Widget _buildOtpStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.security_rounded, size: 64, color: Colors.blue.shade700),
          const SizedBox(height: 16),
          const Text("Verify Customer", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text("Enter the 4-digit PIN sent to the customer.", style: TextStyle(color: Colors.grey, fontSize: 14), textAlign: TextAlign.center),
          const SizedBox(height: 40),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20)],
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                TextField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 24, color: Colors.black87),
                  decoration: InputDecoration(
                    counterText: "",
                    hintText: "••••",
                    hintStyle: TextStyle(color: Colors.grey.shade300, letterSpacing: 24),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(vertical: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFF95721), width: 2)),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: _verifyOtp,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF95721),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: const Text('VERIFY & CONTINUE', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ActionChip(
                onPressed: _sendOtpToCustomer,
                avatar: const Icon(Icons.refresh, size: 16, color: Colors.black54),
                label: const Text('Resend OTP', style: TextStyle(fontWeight: FontWeight.bold)),
                backgroundColor: Colors.grey.shade200,
                side: BorderSide.none,
              ),
              const SizedBox(width: 16),
              ActionChip(
                onPressed: () {
                  final phone = widget.orderData['user_phone'] ?? '';
                  if(phone.isNotEmpty) launchUrl(Uri.parse('tel:$phone'));
                },
                avatar: const Icon(Icons.phone, size: 16, color: Colors.blue),
                label: const Text('Call Customer', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                backgroundColor: Colors.blue.shade50,
                side: BorderSide.none,
              ),
            ],
          ),

          const SizedBox(height: 40),

          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _currentStep = 5), // Navigates directly to Cancel Order Step
              icon: Icon(Icons.cancel_outlined, color: Colors.red.shade400),
              label: Text(
                "Customer Wants to Cancel Order",
                style: TextStyle(
                    color: Colors.red.shade600,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.red.shade600
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }



  // ==========================================
  // STEP 2: CASH COLLECTION UI + CANCEL BUTTON
  // ==========================================
  Widget _buildCodStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Payment Due", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text("Please collect the following amount.", style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 24),

          // Premium Amount Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32),
            decoration: BoxDecoration(
              gradient: LinearEffect(
                colors: [Colors.red.shade600, Colors.red.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.red.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))],
            ),
            child: Column(
              children: [
                const Text("TO COLLECT", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                const SizedBox(height: 8),
                Text("₹${_amountToCollect.toStringAsFixed(0)}", style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: Colors.white)),
              ],
            ),
          ),

          const SizedBox(height: 40),
          const Text("Select Payment Method", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () {
                      showDialog(
                          context: context,
                          builder: (c) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            title: const Text("Confirm Cash", style: TextStyle(fontWeight: FontWeight.bold)),
                            content: Text("Did you receive exactly ₹$_amountToCollect in cash?", style: const TextStyle(fontSize: 16)),
                            actionsPadding: const EdgeInsets.all(16),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c), child: const Text("NO", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                              FilledButton(
                                  onPressed: () {
                                    Navigator.pop(c);
                                    setState(() { _isLoading = true; _loadingMessage = 'Processing Cash...'; });
                                    Future.delayed(const Duration(milliseconds: 600), () {
                                      setState(() { _isLoading = false; _currentStep = 4; });
                                    });
                                  },
                                  style: FilledButton.styleFrom(backgroundColor: Colors.green, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                  child: const Text("YES, RECEIVED", style: TextStyle(fontWeight: FontWeight.bold))
                              ),
                            ],
                          )
                      );
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                            child: Icon(Icons.payments_rounded, color: Colors.green.shade600, size: 36),
                          ),
                          const SizedBox(height: 12),
                          const Text("CASH", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w900, fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: _generateRazorpayQr,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                            child: Icon(Icons.qr_code_scanner_rounded, color: Colors.blue.shade600, size: 36),
                          ),
                          const SizedBox(height: 12),
                          const Text("UPI / QR", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w900, fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 40),
          // CANCEL ORDER BUTTON
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _currentStep = 5),
              icon: Icon(Icons.cancel_outlined, color: Colors.red.shade400),
              label: Text("Customer Wants to Cancel Order", style: TextStyle(color: Colors.red.shade600, fontWeight: FontWeight.bold, decoration: TextDecoration.underline, decorationColor: Colors.red.shade600)),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 5: CANCEL ORDER REASON UI (NEW)
  // ==========================================
  Widget _buildCancelOrderStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle),
                child: Icon(Icons.warning_rounded, color: Colors.red.shade600, size: 28),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Customer Cancelled", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black87)),
                    Text("Please select a reason below.", style: TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          const Text("Why did the customer cancel?", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87)),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            value: _selectedCancelReason,
            hint: const Text("Select a reason"),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey),
            isExpanded: true,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.red.shade400, width: 1.5)),
            ),
            items: _cancelReasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontWeight: FontWeight.w500)))).toList(),
            onChanged: (val) => setState(() => _selectedCancelReason = val),
          ),

          if (_selectedCancelReason == 'Other') ...[
            const SizedBox(height: 16),
            TextField(
              controller: _otherCancelReasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: "Enter exact reason here...",
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.red.shade400, width: 1.5)),
              ),
            ),
          ],

          const SizedBox(height: 48),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton(
              onPressed: _submitCancellation,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Submit Cancellation', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  // ==========================================
  // STEP 3: QR ONLINE PAYMENT UI
  // ==========================================
  Widget _buildQrStep() {
    String minutes = (_qrCountdown ~/ 60).toString().padLeft(2, '0');
    String seconds = (_qrCountdown % 60).toString().padLeft(2, '0');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Text("Scan To Pay", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(widget.orderData['user_name'] ?? 'Customer', style: const TextStyle(fontSize: 16, color: Colors.grey)),
          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
            decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(30)),
            child: Text("₹${_amountToCollect.toStringAsFixed(0)}", style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.blue.shade800)),
          ),
          const SizedBox(height: 32),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 24, spreadRadius: 2)],
            ),
            child: Column(
              children: [
                Image.network(_qrImageUrl, height: 220, width: 220, fit: BoxFit.cover, errorBuilder: (c,e,s) => const Icon(Icons.qr_code, size: 220, color: Colors.grey)),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.timer_outlined, color: Colors.red, size: 20),
                    const SizedBox(width: 8),
                    Text("Expires in $minutes:$seconds", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
          const Text("Waiting for successful payment...", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
          const SizedBox(height: 24),

          TextButton(
            onPressed: () {
              _qrTimer?.cancel();
              setState(() => _currentStep = 2);
            },
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24)),
            child: const Text("Cancel & Collect Cash Instead", style: TextStyle(color: Colors.black54, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 4: PHOTO CAPTURE UI
  // ==========================================
  Widget _buildPhotoStep() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                child: Icon(Icons.verified_user_rounded, color: Colors.green.shade600, size: 28),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Delivery Proof", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black87)),
                    Text("Capture proof to complete.", style: TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPhotoCard(
                    title: "1. Package Location",
                    subtitle: "Photo of the package at drop-off.",
                    icon: Icons.inventory_2_rounded,
                    imageFile: _deliveryPhoto,
                    onTap: _takeDeliveryPhoto,
                    locationText: _deliveryProofAddress,
                  ),

                  const SizedBox(height: 16),

                  AnimatedSize(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    child: _deliveryPhoto == null
                        ? const SizedBox.shrink()
                        : Column(
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: Icon(Icons.arrow_downward_rounded, color: Colors.grey),
                        ),
                        _buildPhotoCard(
                          title: "2. Delivery Boy Face",
                          subtitle: "Selfie for verification.",
                          icon: Icons.face_retouching_natural_rounded,
                          imageFile: _deliveryFacePhoto,
                          onTap: _takeFacePhoto,
                          locationText: "",
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          if (_deliveryPhoto != null && _deliveryFacePhoto == null)
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: _takeFacePhoto,
                icon: const Icon(Icons.camera_front, size: 22),
                label: const Text('Next: Take Face Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.blue.shade600,
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),

          if (_deliveryPhoto != null && _deliveryFacePhoto != null)
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: _completeDeliveryFlow,
                icon: const Icon(Icons.check_circle_outline, size: 22),
                label: const Text('Mark As Delivered', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  elevation: 4,
                  shadowColor: Colors.green.withOpacity(0.4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required File? imageFile,
    required VoidCallback onTap,
    required String locationText,
  }) {
    final bool hasImage = imageFile != null;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: hasImage ? Colors.white : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: hasImage ? Colors.green.shade300 : Colors.grey.shade200, width: hasImage ? 2 : 1),
        boxShadow: hasImage ? [BoxShadow(color: Colors.green.withOpacity(0.1), blurRadius: 15, spreadRadius: 1)] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Icon(hasImage ? Icons.check_circle : icon, color: hasImage ? Colors.green : Colors.black54, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: hasImage ? Colors.green.shade800 : Colors.black87)),
                      Text(subtitle, style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                if (hasImage)
                  TextButton.icon(
                    onPressed: onTap,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text("Retake"),
                    style: TextButton.styleFrom(foregroundColor: Colors.blue.shade700, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                  )
              ],
            ),
          ),

          if (!hasImage)
            InkWell(
              onTap: onTap,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              child: Container(
                width: double.infinity,
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(19)),
                  border: Border(top: BorderSide(color: Colors.grey.shade100)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
                      child: Icon(Icons.camera_alt_rounded, size: 32, color: Colors.blue.shade600),
                    ),
                    const SizedBox(height: 12),
                    Text("Tap to capture", style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
              ),
            ),

          if (hasImage)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
              child: Stack(
                children: [
                  Image.file(imageFile, width: double.infinity, height: 220, fit: BoxFit.cover),

                  if (locationText.isNotEmpty)
                    Positioned(
                      bottom: 12,
                      left: 12,
                      right: 12,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.location_on, color: Colors.white, size: 16),
                                const SizedBox(width: 8),
                                Expanded(child: Text(locationText, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
                              ],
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

// Utility class for drawing gradient backgrounds
class LinearEffect extends LinearGradient {
  const LinearEffect({required super.colors, super.begin, super.end});
}

// =========================================================
// DELIVERY COMPLETE SUCCESS SCREEN
// =========================================================
class DeliverySuccessScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final bool earnedBonus;

  const DeliverySuccessScreen({super.key, required this.orderData, required this.earnedBonus});

  @override
  State<DeliverySuccessScreen> createState() => _DeliverySuccessScreenState();
}

class _DeliverySuccessScreenState extends State<DeliverySuccessScreen> {
  @override
  void initState() {
    super.initState();
    // Auto redirect back to orders list
    Timer(const Duration(seconds: 5), () {
      if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
    });
  }

  Future<void> _goOffline() async {
    try {
      final dboyId = widget.orderData['delivery_boy_id'] ?? '0';
      await http.post(
        Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'id': dboyId.toString(), 'is_available': '0'}),
      );
    } catch (_) {}
    if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green.shade600,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 100),
              const SizedBox(height: 24),
              const Text("Delivery Complete!", style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 8),
              const Text("Great Job!", style: TextStyle(fontSize: 16, color: Colors.white70)),

              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    Text("Order #${widget.orderData['id'] ?? widget.orderData['order_id']}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    const SizedBox(height: 8),
                    Text(widget.orderData['user_name'] ?? 'Customer', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    const Divider(height: 32),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Delivery Earnings", style: TextStyle(fontWeight: FontWeight.w600)),
                        Text("₹45", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green.shade700, fontSize: 18)),
                      ],
                    ),
                    if (widget.earnedBonus) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Fast Delivery Bonus", style: TextStyle(fontWeight: FontWeight.w600)),
                          Text("+₹10", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.orange.shade700, fontSize: 18)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) => const Icon(Icons.star, color: Colors.amber, size: 24)),
                    )
                  ],
                ),
              ),

              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.green.shade700),
                  child: const Text('Go Online For Next Order', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _goOffline,
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  child: const Text("Take Break (Go Offline)", style: TextStyle(decoration: TextDecoration.underline)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}