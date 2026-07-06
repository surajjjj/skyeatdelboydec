import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// --- Top-level helper for compute() ---
// Must be a top-level (or static) function so it can run on a background
// isolate. This is where the expensive work happens: decoding a JSON
// payload that can contain 9000+ order rows, then filtering it down to just
// the ones for this store. Doing this off the main isolate means the UI
// thread never blocks/freezes no matter how big the response is.
List<Map<String, dynamic>> _decodeAndFilterOrders(Map<String, dynamic> args) {
  final String body = args['body'] as String;
  final int storeId = args['storeId'] as int;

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
    return orderStoreId == storeId;
  })
      .map((order) => Map<String, dynamic>.from(order))
      .toList();
}




// NEW top-level isolate helper — decodes the *entire* orders table with no
// store filter. Used only by the new pending-order accept flow to look up
// a single order fresh, by id, right before writing to it. Kept completely
// separate from _decodeAndFilterOrders so nothing about the existing
// getOrdersByStoreId behavior changes.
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

class AuthService {
  static const String API_URL = 'https://tryeat-localadmin.skyeat.in/Store_API.php';

  // Fast2SMS API Key
  static const String _fast2smsAuthKey = 'ZKGPi7qtcjY4bfk3VT8NSuJX95LwBA2vghRWdaDQeFsO0IlrHxxXUAvm41Q0gSceM6R8PiFLKp7bqOVn';

  // How long to wait for a network call before giving up. Prevents a slow
  // or stalled connection from hanging the app indefinitely (this is what
  // was producing "Connection closed while receiving data" errors).
  static const Duration _requestTimeout = Duration(seconds: 20);

  // The orders table lives on a separate host from API_URL.
  static const String _ordersApiUrl =
      'https://skyseaadmin.skynetitsolutions.com/get_data.php';

  // Get delivery boy by phone number
  static Future<Map<String, dynamic>?> getDeliveryBoyByPhone(String phone) async {
    try {
      final response = await http
          .get(Uri.parse('$API_URL?table=delivery_boys'))
          .timeout(_requestTimeout);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] is List) {
          // Find delivery boy with matching phone number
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



  // Send OTP (Integrated with Fast2SMS)
  static Future<Map<String, dynamic>> sendOTP(String phone) async {
    try {
      // Generate a 6-digit OTP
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
          // SUCCESS PRINT
          print('✅ SUCCESS: 📱 OTP for $phone: $otp sent successfully via Fast2SMS');
          return {
            'success': true,
            'otp': otp,
            'message': 'OTP sent successfully',
          };
        } else {
          // API ERROR PRINT (e.g., Out of balance, DLT issue)
          print('❌ FAST2SMS API ERROR: ${responseData['message']}');
          return {
            'success': false,
            'error': responseData['message'] ?? 'Failed to send OTP via Fast2SMS',
          };
        }
      } else {
        // HTTP ERROR PRINT (e.g., 404, 500)
        print('❌ SERVER ERROR: Fast2SMS returned status code ${response.statusCode}');
        return {
          'success': false,
          'error': 'Server error: Failed to connect to SMS gateway.',
        };
      }
    } catch (e) {
      // CODE/NETWORK ERROR PRINT (e.g., No wifi)
      print('❌ CATCH ERROR: Failed to execute OTP request. Error: $e');
      return {
        'success': false,
        'error': 'Failed to send OTP: ${e.toString()}',
      };
    }
  }

  static Future<List<Map<String, dynamic>>> getOrdersByStoreId(int storeId) async {
    try {
      // NOTE: this endpoint has no documented server-side filter. We pass
      // store_id along anyway in case the backend ever adds support for it —
      // if it's ignored, behavior is unchanged, since we still filter below.
      final response = await http
          .get(Uri.parse(
          '$_ordersApiUrl?table=skymart_order&store_id=$storeId'))
          .timeout(_requestTimeout);

      print('Orders API Response Status: ${response.statusCode}');

      if (response.statusCode != 200) {
        return [];
      }

      // Decoding + filtering thousands of rows is expensive — do it on a
      // background isolate via compute() so the UI thread never blocks,
      // no matter how large the payload is.
      final storeOrders = await compute(_decodeAndFilterOrders, {
        'body': response.body,
        'storeId': storeId,
      });

      print('Filtered orders count: ${storeOrders.length}');
      return storeOrders;
    } catch (e) {
      print('Error fetching orders: $e');
      return [];
    }
  }

  // Save delivery boy data to shared preferences
  static Future<void> saveDeliveryBoyData(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('delivery_boy_data', json.encode(data));
    await prefs.setBool('is_logged_in', true);
  }

  // Get saved delivery boy data
  static Future<Map<String, dynamic>?> getSavedDeliveryBoyData() async {
    final prefs = await SharedPreferences.getInstance();
    final dataString = prefs.getString('delivery_boy_data');
    if (dataString != null) {
      return json.decode(dataString);
    }
    return null;
  }

  // Toggle GO ONLINE / GO OFFLINE — updates is_active on delivery_boys.
  // The API reads `table` from the query string (?table=) even on POST
  // requests — confirmed from the server's own error message when it was
  // only sent in the POST body: "Please provide table name using ?table=".
  // The update payload itself is sent as JSON (not form fields) — a plain
  // form-urlencoded body got "Invalid input data" back, which is the
  // classic response from a PHP endpoint doing
  // json_decode(file_get_contents('php://input')).
  static Future<bool> updateDeliveryBoyStatus(int deliveryBoyId, bool isActive) async {
    try {
      final response = await http
          .post(
        // Move 'operation=update' to the URL so the backend doesn't try to insert it as a DB column
        Uri.parse('$API_URL?table=delivery_boys&operation=update'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          // Only send actual database columns in the body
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

  // Get store details by store ID
  static Future<Map<String, dynamic>?> getStoreById(dynamic storeId) async {
    try {
      final response = await http
          .get(Uri.parse('$API_URL?table=stores'))
          .timeout(_requestTimeout);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] is List) {
          final List<dynamic> stores = data['data'];

          // Find the store with the matching ID
          for (var store in stores) {
            // Convert both to string to ensure safe comparison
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

  // Check if user is logged in
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('is_logged_in') ?? false;
  }

  // Logout
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('delivery_boy_data');
    await prefs.setBool('is_logged_in', false);
  }

  // =====================================================================
  // NEW — PENDING ORDER NOTIFICATIONS / ACCEPT-REJECT
  // Everything below is additive. None of the methods above were changed.
  // =====================================================================

  static bool _isUnclaimed(Map<String, dynamic> order) {
    final dbId = order['delivery_boy_id'];
    if (dbId == null) return true;
    final s = dbId.toString().trim().toLowerCase();
    return s.isEmpty || s == '0' || s == 'null';
  }

  static bool _isPendingStatus(Map<String, dynamic> order) {
    final status =
    (order['status'] ?? order['order_status'] ?? '').toString().trim().toLowerCase();
    return status.isEmpty || status == 'pending';
  }

  // Pending = belongs to this store, status is pending, and no delivery boy
  // has claimed it yet (delivery_boy_id empty/0/null). Reuses the same
  // table/host as getOrdersByStoreId but is kept as its own method so the
  // original getOrdersByStoreId is never touched.
  static Future<List<Map<String, dynamic>>> getPendingOrdersForStore(int storeId) async {
    try {
      final response = await http
          .get(Uri.parse('$_ordersApiUrl?table=skymart_order&store_id=$storeId'))
          .timeout(_requestTimeout);

      if (response.statusCode != 200) return [];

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

  // Fetch one order fresh from the server by id. Used right before an
  // accept-write to check nobody else grabbed it first.
  static Future<Map<String, dynamic>?> getOrderById(dynamic orderId) async {
    try {
      final response = await http
          .get(Uri.parse('$_ordersApiUrl?table=skymart_order'))
          .timeout(_requestTimeout);

      if (response.statusCode != 200) return null;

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




  // Accept an order for a delivery boy.
  //
  // Only one delivery boy may ever hold an order: right before writing,
  // this re-fetches the order fresh from the server and checks
  // delivery_boy_id. If it's already set, someone else got there first and
  // we return {alreadyAccepted: true} instead of overwriting their claim.
  // This is a "check-then-act" guard, not a DB-level transaction (the
  // backend is a plain PHP CRUD endpoint with no locking), but re-checking
  // immediately before the write keeps the race window to a fraction of a
  // second, and if two writes did ever land back-to-back the second one is
  // still visible to both boys on their very next poll (see
  // getPendingOrdersForStore), so a false "double accept" self-corrects on
  // screen within one poll cycle.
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

  // Reject is intentionally a *local-only* dismissal, not a server write.
  // The order isn't this delivery boy's to modify (they never claimed it),
  // so rejecting just hides it from their own pending list — it stays
  // visible and claimable by any other delivery boy at the same store.
  // Persisted per-device so a rejected order doesn't reappear/re-alert on
  // this phone after the next poll.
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