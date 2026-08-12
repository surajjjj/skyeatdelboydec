// lib/auth_service.dart
import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ==========================================
// TOP-LEVEL FUNCTIONS (Outside the class)
// ==========================================

// Decode and filter orders by store_id and optionally delivery_boy_id
// lib/auth_service.dart

// lib/auth_service.dart

// lib/auth_service.dart

// lib/auth_service.dart

List<Map<String, dynamic>> _decodeAndFilterOrders(Map<String, dynamic> args) {
  final String body = args['body'] as String;
  final int storeId = args['storeId'] as int;
  final int? deliveryBoyId = args['deliveryBoyId'] as int?;

  final data = json.decode(body);

  List<dynamic> allOrders = [];
  if (data is Map && data['status'] == 'success' && data['data'] != null) {
    allOrders = data['data'];
  } else if (data is Map && data['data'] != null) {
    allOrders = data['data'];
  } else if (data is List) {
    allOrders = data;
  } else {
    return [];
  }

  return allOrders
      .where((order) {
    final int orderStoreId =
        int.tryParse(order['store_id']?.toString() ?? '0') ?? 0;
    final int orderDeliveryBoyId =
        int.tryParse(order['delivery_boy_id']?.toString() ?? '0') ?? 0;
    final String orderStatus =
    (order['status'] ?? '').toString().toLowerCase().trim();

    // ✅ Store must match
    final bool isStoreMatch = orderStoreId == storeId;

    // ✅ Order must be pending or assign
    final bool isPendingOrAssign = orderStatus == 'pending' ||
        orderStatus == '' ||
        orderStatus == 'assign';

    if (deliveryBoyId != null && deliveryBoyId > 0) {
      // ✅ Must match BOTH store AND delivery boy
      return isStoreMatch &&
          orderDeliveryBoyId == deliveryBoyId &&
          isPendingOrAssign;
    }
    // If no delivery boy specified, only match store
    return isStoreMatch && isPendingOrAssign;
  })
      .map((order) => Map<String, dynamic>.from(order))
      .toList();
}


List<Map<String, dynamic>> _decodeOrdersOnly(String body) {
  final data = json.decode(body);

  List<dynamic> allOrders = [];
  if (data is Map && data['status'] == 'success' && data['data'] != null) {
    allOrders = data['data'];
  } else if (data is Map && data['data'] != null) {
    allOrders = data['data'];
  } else if (data is List) {
    allOrders = data;
  } else {
    return [];
  }

  return allOrders.map((order) => Map<String, dynamic>.from(order)).toList();
}

// ==========================================
// AUTH SERVICE CLASS
// ==========================================
class AuthService {
  static const String API_URL = 'https://tryeat-localadmin.skyeat.in/Store_API.php';

  // Fast2SMS API Key
  static const String _fast2smsAuthKey = 'ZKGPi7qtcjY4bfk3VT8NSuJX95LwBA2vghRWdaDQeFsO0IlrHxxXUAvm41Q0gSceM6R8PiFLKp7bqOVn';

  static const Duration _requestTimeout = Duration(seconds: 20);

  static const String _ordersApiUrl =
      'https://skyseaadmin.skynetitsolutions.com/get_data.php';

  // ==========================================
  // GET DELIVERY BOY BY PHONE
  // ==========================================
  static Future<Map<String, dynamic>?> getDeliveryBoyByPhone(String phone) async {
    try {
      final response = await http
          .get(Uri.parse('$API_URL?table=delivery_boys'))
          .timeout(_requestTimeout);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] is List) {
          final List<dynamic> deliveryBoys = data['data'];
          for (var boy in deliveryBoys) {
            if (boy['mobile_number'] == phone) {
              return boy;
            }
          }
        }
      }
      return null;
    } catch (e) {
      print('Error fetching delivery boy: $e');
      return null;
    }
  }

  // ==========================================
  // GET DELIVERY BOY BY ID
  // ==========================================
  static Future<Map<String, dynamic>?> getDeliveryBoyById(int id) async {
    try {
      final response = await http.get(
        Uri.parse('$API_URL?table=delivery_boys&id=$id'),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] is List && data['data'].isNotEmpty) {
          return data['data'][0];
        }
      }
      return null;
    } catch (e) {
      print('Error fetching delivery boy by ID: $e');
      return null;
    }
  }

  // ==========================================
  // SEND OTP
  // ==========================================
  static Future<Map<String, dynamic>> sendOTP(String phone) async {
    try {
      String otp = (100000 + DateTime.now().millisecondsSinceEpoch % 900000).toString();

      final Uri smsUri = Uri.parse(
          'https://www.fast2sms.com/dev/bulkV2'
              '?authorization=$_fast2smsAuthKey'
              '&route=dlt'
              '&sender_id=Skyeat'
              '&message=181220'
              '&variables_values=$otp'
              '&flash=0'
              '&numbers=$phone'
              '&schedule_time='
      );

      print('🔄 Attempting to send OTP via Fast2SMS...');

      final response = await http.get(smsUri).timeout(_requestTimeout);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);

        if (responseData['return'] == true) {
          print('✅ SUCCESS: 📱 OTP for $phone: $otp sent successfully via Fast2SMS');
          return {
            'success': true,
            'otp': otp,
            'message': 'OTP sent successfully',
          };
        } else {
          print('❌ FAST2SMS API ERROR: ${responseData['message']}');
          return {
            'success': false,
            'error': responseData['message'] ?? 'Failed to send OTP via Fast2SMS',
          };
        }
      } else {
        print('❌ SERVER ERROR: Fast2SMS returned status code ${response.statusCode}');
        return {
          'success': false,
          'error': 'Server error: Failed to connect to SMS gateway.',
        };
      }
    } catch (e) {
      print('❌ CATCH ERROR: Failed to execute OTP request. Error: $e');
      return {
        'success': false,
        'error': 'Failed to send OTP: ${e.toString()}',
      };
    }
  }

  // ==========================================
  // GET ORDERS BY STORE ID (with optional delivery_boy_id filter)
  // ==========================================
  static Future<List<Map<String, dynamic>>> getOrdersByStoreId(
      int storeId, {
        int? deliveryBoyId,
      }) async {
    try {
      final response = await http
          .get(Uri.parse(
          '$_ordersApiUrl?table=skymart_order&store_id=$storeId'))
          .timeout(_requestTimeout);

      print('Orders API Response Status: ${response.statusCode}');

      if (response.statusCode != 200) {
        return [];
      }

      // ✅ Use top-level function (not inside class)
      final storeOrders = await compute(_decodeAndFilterOrders, {
        'body': response.body,
        'storeId': storeId,
        'deliveryBoyId': deliveryBoyId,
      });

      print('Filtered orders count: ${storeOrders.length}');
      return storeOrders;
    } catch (e) {
      print('Error fetching orders: $e');
      return [];
    }
  }

  // ==========================================
  // UPDATE DELIVERY BOY AVAILABILITY (is_available)
  // ==========================================
  static Future<bool> updateDeliveryBoyAvailability(int deliveryBoyId, bool isAvailable) async {
    try {
      final response = await http
          .post(
        Uri.parse('$API_URL?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId,
          'is_available': isAvailable ? 1 : 0,
        }),
      )
          .timeout(_requestTimeout);

      print('Update availability response (${response.statusCode}): ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['status'] == 'success';
      }
      return false;
    } catch (e) {
      print('Error updating availability: $e');
      return false;
    }
  }

  // ==========================================
  // UPDATE DELIVERY BOY STATUS (is_active)
  // ==========================================
  static Future<bool> updateDeliveryBoyStatus(int deliveryBoyId, bool isActive) async {
    try {
      final response = await http
          .post(
        Uri.parse('$API_URL?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId,
          'is_active': isActive ? 1 : 0,
        }),
      )
          .timeout(_requestTimeout);

      print('Update status response (${response.statusCode}): ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['status'] == 'success';
      }
      return false;
    } catch (e) {
      print('Error updating delivery boy status: $e');
      return false;
    }
  }

  // ==========================================
  // GET STORE BY ID
  // ==========================================
  static Future<Map<String, dynamic>?> getStoreById(dynamic storeId) async {
    try {
      final response = await http
          .get(Uri.parse('$API_URL?table=stores'))
          .timeout(_requestTimeout);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] is List) {
          final List<dynamic> stores = data['data'];

          for (var store in stores) {
            if (store['id'].toString() == storeId.toString()) {
              return store;
            }
          }
        }
      }
      return null;
    } catch (e) {
      print('Error fetching store data: $e');
      return null;
    }
  }

  // ==========================================
  // SAVE DELIVERY BOY DATA
  // ==========================================
  static Future<void> saveDeliveryBoyData(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('delivery_boy_data', json.encode(data));
    await prefs.setBool('is_logged_in', true);
  }

  // ==========================================
  // GET SAVED DELIVERY BOY DATA
  // ==========================================
  static Future<Map<String, dynamic>?> getSavedDeliveryBoyData() async {
    final prefs = await SharedPreferences.getInstance();
    final dataString = prefs.getString('delivery_boy_data');
    if (dataString != null) {
      return json.decode(dataString);
    }
    return null;
  }

  // ==========================================
  // CHECK LOGIN STATUS
  // ==========================================
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('is_logged_in') ?? false;
  }

  // ==========================================
  // LOGOUT
  // ==========================================
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('delivery_boy_data');
    await prefs.setBool('is_logged_in', false);
  }

  // ==========================================
  // PENDING ORDER METHODS
  // ==========================================

  static bool _isUnclaimed(Map<String, dynamic> order) {
    final dbId = order['delivery_boy_id'];
    if (dbId == null) return true;
    final s = dbId.toString().trim().toLowerCase();
    return s.isEmpty || s == '0' || s == 'null';
  }

  static bool _isPendingStatus(Map<String, dynamic> order) {
    final status =
    (order['status'] ?? order['order_status'] ?? '').toString().trim().toLowerCase();
    // ✅ Include "assign" status
    return status.isEmpty || status == 'pending' || status == 'assign';
  }

  static Future<List<Map<String, dynamic>>> getPendingOrdersForStore(int storeId) async {
    try {
      final response = await http
          .get(Uri.parse('$_ordersApiUrl?table=skymart_order&store_id=$storeId'))
          .timeout(_requestTimeout);

      if (response.statusCode != 200) return [];

      // ✅ Use top-level function
      final storeOrders = await compute(_decodeAndFilterOrders, {
        'body': response.body,
        'storeId': storeId,
      });

      return storeOrders
          .where((o) => _isPendingStatus(o) && _isUnclaimed(o))
          .toList();
    } catch (e) {
      print('Error fetching pending orders: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getOrderById(dynamic orderId) async {
    try {
      final response = await http
          .get(Uri.parse('$_ordersApiUrl?table=skymart_order'))
          .timeout(_requestTimeout);

      if (response.statusCode != 200) return null;

      // ✅ Use top-level function
      final allOrders = await compute(_decodeOrdersOnly, response.body);

      for (final order in allOrders) {
        if (order['id'].toString() == orderId.toString()) {
          return order;
        }
      }
      return null;
    } catch (e) {
      print('Error fetching order by id: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>> acceptOrder({
    required dynamic orderId,
    required int deliveryBoyId,
    required String deliveryBoyName,
  }) async {
    try {
      final fresh = await getOrderById(orderId);

      if (fresh == null) {
        return {'success': false, 'error': 'Order not found'};
      }

      if (!_isUnclaimed(fresh)) {
        return {
          'success': false,
          'alreadyAccepted': true,
          'error': 'This order is already accepted',
        };
      }

      final response = await http
          .post(
        Uri.parse('$_ordersApiUrl?table=skymart_order&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': orderId,
          'delivery_boy_id': deliveryBoyId,
          'delivery_boy_name': deliveryBoyName,
        }),
      )
          .timeout(_requestTimeout);

      print('Accept order response (${response.statusCode}): ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          return {'success': true};
        }
        final msg = (data['message'] ?? '').toString().toLowerCase();
        if (msg.contains('already')) {
          return {
            'success': false,
            'alreadyAccepted': true,
            'error': 'This order is already accepted',
          };
        }
        return {'success': false, 'error': data['message'] ?? 'Failed to accept order'};
      }
      return {'success': false, 'error': 'Server error while accepting order'};
    } catch (e) {
      print('Error accepting order: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<void> dismissPendingOrderLocally(dynamic orderId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'dismissed_pending_orders';
    final existing = prefs.getStringList(key) ?? <String>[];
    final idStr = orderId.toString();
    if (!existing.contains(idStr)) {
      existing.add(idStr);
      await prefs.setStringList(key, existing);
    }
  }

  static Future<Set<String>> getLocallyDismissedOrderIds() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList('dismissed_pending_orders') ?? <String>[];
    return existing.toSet();
  }
}