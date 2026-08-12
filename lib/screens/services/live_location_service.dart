// lib/services/live_location_service.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LiveLocationService {
  // Singleton Pattern
  static final LiveLocationService _instance = LiveLocationService._internal();
  factory LiveLocationService() => _instance;
  LiveLocationService._internal();

  Timer? _timer;
  int? _deliveryBoyId;
  Position? _lastSentPosition;

  bool _isUpdating = false;
  bool _hasShownGpsWarning = false;

  /// Starts the 3-second live location tracking loop
  void startTracking(int deliveryBoyId, Function() onGpsDisabled) {
    if (_timer != null && _timer!.isActive) return; // Already running

    _deliveryBoyId = deliveryBoyId;
    debugPrint("🟢 Started Live Location Tracking for Delivery Boy: $_deliveryBoyId");

    // Every 3 seconds
    _timer = Timer.periodic(const Duration(seconds: 3), (_) async {
      await _processLocationUpdate(onGpsDisabled);
    });
  }

  /// Stops tracking when offline or logged out
  void stopTracking() {
    _timer?.cancel();
    _timer = null;
    _deliveryBoyId = null;
    _lastSentPosition = null;
    _hasShownGpsWarning = false;
    debugPrint("🔴 Stopped Live Location Tracking");
  }

  /// The core logic executed every 3 seconds
  Future<void> _processLocationUpdate(Function() onGpsDisabled) async {
    if (_isUpdating || _deliveryBoyId == null) return;

    try {
      _isUpdating = true;

      // 1. Check if GPS is enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!_hasShownGpsWarning) {
          onGpsDisabled(); // Show UI warning
          _hasShownGpsWarning = true;
        }
        return; // Don't proceed without GPS
      }
      _hasShownGpsWarning = false;

      // 2. Check Location Permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) return;

      // 3. Read current location
      // Using a 2-second time limit so it doesn't freeze the 3-second loop if GPS is weak
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 2),
      );

      // 4. Prevent spam: Only send if the location actually changed (moved > 2 meters)
      if (_lastSentPosition != null) {
        double distance = Geolocator.distanceBetween(
          _lastSentPosition!.latitude, _lastSentPosition!.longitude,
          position.latitude, position.longitude,
        );

        if (distance < 2.0) {
          return; // Skip API call, hasn't moved enough
        }
      }

      // 5. Send to Database
      final url = Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys');

      final response = await http.put(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': _deliveryBoyId,
          'latitude': position.latitude.toString(),
          'longitude': position.longitude.toString(),
        }),
      ).timeout(const Duration(seconds: 3)); // 3 sec timeout for internet loss

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          _lastSentPosition = position; // Successfully saved
          debugPrint("📍 Live Location Updated: ${position.latitude}, ${position.longitude}");
        }
      }
    } on TimeoutException {
      debugPrint("⏳ Live Location Update: No Internet connection. Will retry.");
    } catch (e) {
      debugPrint("⚠️ Live Location Error: $e");
    } finally {
      _isUpdating = false;
    }
  }
}