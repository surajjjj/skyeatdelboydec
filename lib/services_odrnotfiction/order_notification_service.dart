import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';
import 'package:audioplayers/audioplayers.dart';

class OrderNotificationService {
  static const String API_URL = 'https://tryeat-localadmin.skyeat.in/Store_API.php';
  static const String ORDERS_API_URL = 'https://skyseaadmin.skynetitsolutions.com/get_data.php';

  static Timer? _pollTimer;
  static bool _isPolling = false;
  static String? _lastOrderKey;
  static Function(Map<String, dynamic>)? _onNewOrder;

  static final AudioPlayer _audioPlayer = AudioPlayer();
  static bool _isAlarmPlaying = false;

  // ✅ VALIDATION
  static String? _currentValidOrderId;
  static Timer? _validationTimer;

  static bool _isAlertShowing = false;

  // ✅ INSTANT OFFLINE RESET
  // Call this manually when the user toggles to OFFLINE
  static Future<void> resetForOffline() async {
    print('🔴 Resetting notification state (Offline / Invalid Order)');
    _stopAlarmImmediately();
    await clearLastOrderKey(); // So the next assignment acts as fresh

    if (_onNewOrder != null) {
      _onNewOrder!({'action': 'close_alert', 'order_id': _currentValidOrderId ?? 'reset'});
    }

    clearCurrentOrder();
  }

  // Call this when a new order is detected
  static void setCurrentOrder(String orderId) {
    _currentValidOrderId = orderId;
    _isAlertShowing = true;
    _startValidationCheck();
  }

  // ✅ SAFE VALIDATION - Check every 4 seconds (Prevent Server Timeout/DDOS)
  static void _startValidationCheck() {
    _validationTimer?.cancel();
    _validationTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      _validateCurrentOrder();
    });
  }

  // Check if the current order is still valid (store_id not NULL)
  static Future<void> _validateCurrentOrder() async {
    if (_currentValidOrderId == null) return;

    try {
      final response = await http.get(
        Uri.parse('$ORDERS_API_URL?table=skymart_order&id=${_currentValidOrderId}'),
      ).timeout(const Duration(seconds: 6)); // Increased timeout to 6 seconds to prevent random fails

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        bool isOrderStillValid = false;

        if (data['status'] == 'success' && data['data'] != null) {
          dynamic orderData = data['data'];
          Map<String, dynamic>? order;

          if (orderData is List && orderData.isNotEmpty) {
            if (orderData[0] is Map) {
              order = orderData[0] as Map<String, dynamic>;
            }
          } else if (orderData is Map) {
            order = orderData as Map<String, dynamic>;
          }

          if (order != null) {
            final storeId = order['store_id'];
            if (storeId != null &&
                storeId.toString().trim().isNotEmpty &&
                storeId.toString().toLowerCase() != 'null' &&
                storeId.toString().trim() != '0') {
              isOrderStillValid = true;
            }
          }
        }

        // If the order is gone, removed, or the store_id became null
        if (!isOrderStillValid) {
          print('🔴 Order $_currentValidOrderId no longer valid (store_id = NULL or empty)');
          print('🛑 STOPPING EVERYTHING IMMEDIATELY!');

          await resetForOffline();
        }
      }
    } catch (e) {
      print('Error validating order: $e');
    }
  }

  // ✅ IMMEDIATE STOP - No delays!
  static void _stopAlarmImmediately() async {
    try {
      _isAlarmPlaying = false;
      await _audioPlayer.stop();
      await Vibration.cancel();
      print('🔇 Alarm stopped immediately!');
    } catch (e) {
      print('Error stopping alarm: $e');
    }
  }

  // Clear the current order and stop validation
  static void clearCurrentOrder() {
    _currentValidOrderId = null;
    _isAlertShowing = false;
    _validationTimer?.cancel();
    _validationTimer = null;
  }

  static void startPolling({
    required int storeId,
    required int deliveryBoyId,
    required Function(Map<String, dynamic>) onNewOrder,
  }) {
    _onNewOrder = onNewOrder;
    _isPolling = true;
    _loadLastOrderKey();

    _pollTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_isPolling) {
        _checkNewOrders(storeId, deliveryBoyId);
      }
    });
  }

  static void stopPolling() {
    _isPolling = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _stopAlarm();
    _validationTimer?.cancel();
    _validationTimer = null;
    _currentValidOrderId = null;
    _isAlertShowing = false;
  }

  static Future<void> _loadLastOrderKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_order_key');
      _lastOrderKey = null;
    } catch (e) {
      print('Error loading last order: $e');
    }
  }

  static Future<void> _saveLastOrder(
      String orderId,
      String updatedAt,
      ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${orderId}_$updatedAt';
      await prefs.setString('last_order_key', key);
      _lastOrderKey = key;
    } catch (e) {
      print('Error saving last order: $e');
    }
  }

  // Wipes memory so the next poll accurately reflects reality
  static Future<void> clearLastOrderKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_order_key');
      _lastOrderKey = null;
      print('🧹 Cleared _lastOrderKey Memory');
    } catch (e) {
      print('Error clearing last order key: $e');
    }
  }

  static Future<void> _checkNewOrders(int storeId, int deliveryBoyId) async {
    try {
      // STEP 1: STRICT LIVE DATABASE CHECK (Active & Online)
      final boyResponse = await http.get(
        Uri.parse('$API_URL?table=delivery_boys&id=$deliveryBoyId'),
      ).timeout(const Duration(seconds: 10));

      if (boyResponse.statusCode == 200) {
        final boyData = json.decode(boyResponse.body);
        if (boyData['status'] == 'success' && boyData['data'] != null && boyData['data'].isNotEmpty) {
          final currentBoy = boyData['data'][0];

          final isActive = currentBoy['is_active']?.toString();
          final isAvailable = currentBoy['is_available']?.toString();

          if (isActive != '1' || isAvailable != '1') {
            // ✅ BACKGROUND RE-SYNC: If offline but state wasn't cleared yet, force clear.
            // NOTE: Removed `_lastOrderKey != null` so memory isn't wiped just because boy gets busy with an order.
            if (_isAlertShowing || _currentValidOrderId != null) {
              await resetForOffline();
            }
            return;
          }
        } else {
          return;
        }
      } else {
        return;
      }

      // STEP 2: FETCH ASSIGNED ORDERS
      final response = await http.get(
        Uri.parse('$ORDERS_API_URL?table=skymart_order&store_id=$storeId'),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<dynamic> orders = [];

        if (data['status'] == 'success' && data['data'] != null) {
          orders = data['data'];
        } else if (data is List) {
          orders = data;
        }

        final validOrders = orders.where((order) {
          final rawStoreId = order['store_id'];

          if (rawStoreId == null ||
              rawStoreId.toString().trim().isEmpty ||
              rawStoreId.toString().toLowerCase() == 'null' ||
              rawStoreId.toString().trim() == '0') {
            return false;
          }

          final orderStatus = (order['status'] ?? '').toString().toLowerCase().trim();
          final orderStoreId = rawStoreId.toString().trim();
          final orderDeliveryBoyId = order['delivery_boy_id']?.toString().trim() ?? '';

          final isPendingOrAssign = orderStatus == 'pending' ||
              orderStatus == '' ||
              orderStatus == 'assign' ||
              orderStatus == 'assigned';

          final isStoreMatch = orderStoreId == storeId.toString();
          final isAssignedToThisBoy = orderDeliveryBoyId == deliveryBoyId.toString();

          return isPendingOrAssign && isStoreMatch && isAssignedToThisBoy;
        }).toList();

        if (validOrders.isNotEmpty) {
          validOrders.sort((a, b) {
            final dateA = DateTime.tryParse(a['updated_at']?.toString() ?? '') ?? DateTime(2000);
            final dateB = DateTime.tryParse(b['updated_at']?.toString() ?? '') ?? DateTime(2000);
            final dateComparison = dateA.compareTo(dateB);
            if (dateComparison != 0) return dateComparison;

            final idA = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
            final idB = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
            return idA.compareTo(idB);
          });

          final latestOrder = validOrders.last;
          final orderId = latestOrder['id']?.toString() ?? '';
          final updatedAt = latestOrder['updated_at']?.toString() ?? '';

          final currentOrderKey = '${orderId}_$updatedAt';

          if (_lastOrderKey == null || currentOrderKey != _lastOrderKey) {
            print('🔔 NEW/RE-ASSIGNED ORDER DETECTED: $currentOrderKey');

            await _saveLastOrder(orderId, updatedAt);

            // ✅ SET THE CURRENT ORDER FOR VALIDATION
            setCurrentOrder(orderId);

            await playAlarm();

            if (_onNewOrder != null) {
              _onNewOrder!(latestOrder);
            }
          }
        }
      }
    } catch (e) {
      print('Error checking new orders: $e');
    }
  }

  // ==========================================
  // PLAY ALARM
  // ==========================================
  static Future<void> playAlarm() async {
    try {
      if (!_isAlarmPlaying) {
        _isAlarmPlaying = true;
        await _audioPlayer.play(AssetSource('sounds/happy-bells-notification.mp3'));
        _audioPlayer.setReleaseMode(ReleaseMode.loop);
      }

      if (await Vibration.hasVibrator() ?? false) {
        Vibration.vibrate(pattern: [500, 500], repeat: 0);
      }
    } catch (e) {
      print('Error playing alarm: $e');
    }
  }

  static Future<void> _stopAlarm() async {
    try {
      _isAlarmPlaying = false;
      await _audioPlayer.stop();
      await Vibration.cancel();
    } catch (e) {
      print('Error stopping alarm: $e');
    }
  }

  static Future<void> stopAlarm() async {
    await _stopAlarm();
    _validationTimer?.cancel();
    _validationTimer = null;
    _currentValidOrderId = null;
    _isAlertShowing = false;
  }

  // ==========================================
  // ACCEPT ORDER
  // ==========================================
  static Future<Map<String, dynamic>> acceptOrder({
    required dynamic orderId,
    required int deliveryBoyId,
    required String deliveryBoyName,
  }) async {
    try {
      // Stop validation immediately
      _validationTimer?.cancel();
      _validationTimer = null;
      _currentValidOrderId = null;
      _isAlertShowing = false;

      final response = await http.post(
        Uri.parse('$ORDERS_API_URL?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId,
          'status': 'Accepted',
        }),
      ).timeout(const Duration(seconds: 15));

      await stopAlarm();

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          return {'success': true, 'data': data};
        }
        return {'success': false, 'error': data['message'] ?? 'Failed to accept order'};
      }
      return {'success': false, 'error': 'Server error: ${response.statusCode}'};
    } catch (e) {
      await stopAlarm();
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==========================================
  // REJECT ORDER (WITH SMART REASSIGNMENT)
  // ==========================================
  static Future<Map<String, dynamic>> rejectOrder({
    required dynamic orderId,
    required String reason,
    required int storeId,
    required int currentBoyId,
    required String currentBoyName,
  }) async {
    try {
      // Stop validation immediately
      _validationTimer?.cancel();
      _validationTimer = null;
      _currentValidOrderId = null;
      _isAlertShowing = false;

      // 1. CHECK FOR OTHER AVAILABLE BOYS IN THE SAME STORE
      final boyResponse = await http.get(
          Uri.parse('$API_URL?table=delivery_boys')
      ).timeout(const Duration(seconds: 10));

      int? nextBoyId;
      String? nextBoyName;

      if (boyResponse.statusCode == 200) {
        final boyData = json.decode(boyResponse.body);
        if (boyData['status'] == 'success' && boyData['data'] != null) {
          List boys = boyData['data'];
          for (var b in boys) {
            int bId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
            int bStoreId = int.tryParse(b['store_id']?.toString() ?? '0') ?? 0;
            int bActive = int.tryParse(b['is_active']?.toString() ?? '0') ?? 0;
            int bAvailable = int.tryParse(b['is_available']?.toString() ?? '0') ?? 0;

            if (bStoreId == storeId && bActive == 1 && bAvailable == 1 && bId != currentBoyId) {
              nextBoyId = bId;
              nextBoyName = b['full_name'] ?? b['username'] ?? 'Delivery Boy';
              break;
            }
          }
        }
      }

      bool forcedSelf = false;
      Map<String, dynamic> updatePayload;

      if (nextBoyId != null) {
        updatePayload = {
          'id': orderId,
          'delivery_boy_id': nextBoyId,
          'delivery_boy_name': nextBoyName,
          'status': 'Assign',
          'delivery_boy_reject_order_reason': reason,
        };
      } else {
        forcedSelf = true;
        updatePayload = {
          'id': orderId,
          'delivery_boy_id': currentBoyId,
          'delivery_boy_name': currentBoyName,
          'status': 'Assign',
          'delivery_boy_reject_order_reason': '$reason (Forced Reassign: No others available)',
        };
      }

      final response = await http.post(
        Uri.parse('$ORDERS_API_URL?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(updatePayload),
      ).timeout(const Duration(seconds: 15));

      await stopAlarm();
      await clearLastOrderKey(); // Crucial to ensure next assignment triggers

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          return {'success': true, 'forced_self': forcedSelf, 'data': data};
        }
        return {'success': false, 'error': data['message'] ?? 'Failed to reject order'};
      }
      return {'success': false, 'error': 'Server error: ${response.statusCode}'};
    } catch (e) {
      await stopAlarm();
      await clearLastOrderKey(); // Crucial to ensure next assignment triggers
      return {'success': false, 'error': e.toString()};
    }
  }
}