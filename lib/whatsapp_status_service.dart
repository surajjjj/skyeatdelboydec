import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class WhatsAppStatusService {
  // Existing API Key from your project
  static const String _waApiKey = 'f74fc11fdd3e4c9d94f45bd3176362fd';

  // FIX: Added 'forceSend' parameter to bypass the local lock when clicking a button
  // FIX: Added 'storeData' to avoid making a slow HTTP request if we already have the store data
  static Future<void> checkAndSendStatusWhatsApp(Map<String, dynamic> orderData, {Map<String, dynamic>? storeData, bool forceSend = false}) async {
    try {
      final rawStatus = orderData['status']?.toString().trim();
      if (rawStatus == null || rawStatus.isEmpty) return;

      // 1. Normalize Status (ignores case and spaces)
      final statusMap = {
        'accepted': 'Accepted',
        'picked up': 'Picked Up',
        'returned to store': 'Returned To Store',
        'cancelled': 'Cancelled',
        'rto': 'RTO',
        'delivered': 'Delivered'
      };

      final normalizedStatus = statusMap[rawStatus.toLowerCase()];
      if (normalizedStatus == null) return; // Invalid status

      final orderId = orderData['id']?.toString() ?? orderData['order_id']?.toString() ?? '';
      if (orderId.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      final key = 'whatsapp_sent_${orderId}_$normalizedStatus';

      // 2. Check if message was already sent (Bypassed if forceSend is true)
      if (!forceSend && prefs.getBool(key) == true) {
        debugPrint('[WHATSAPP] Already sent for status: $normalizedStatus. Skipping (forceSend is false).');
        return;
      }

      // 3. Fetch store details to get Store Manager Name and Phone
      String storeManagerPhone = storeData?['store_manager_phone']?.toString() ?? '';
      String storeManagerName = storeData?['store_manager_name']?.toString() ?? 'Store Manager';

      // Fallback just in case storeData isn't provided
      if (storeManagerPhone.isEmpty) {
        final storeId = orderData['store_id']?.toString() ?? '';
        if (storeId.isNotEmpty) {
          try {
            final url = Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&id=$storeId');
            final response = await http.get(url).timeout(const Duration(seconds: 10));
            if (response.statusCode == 200) {
              final decoded = json.decode(response.body);
              if (decoded['data'] != null && decoded['data'].isNotEmpty) {
                final store = decoded['data'] is List ? decoded['data'][0] : decoded['data'];
                storeManagerPhone = store['store_manager_phone']?.toString() ?? '';
                storeManagerName = store['store_manager_name']?.toString() ?? 'Store Manager';
              }
            }
          } catch (e) {
            debugPrint('WhatsAppService: Store Fetch Error: $e');
          }
        }
      }

      final customerName = orderData['user_name']?.toString() ?? 'Customer';
      final userPhone = orderData['user_phone']?.toString() ?? '';
      final deliveryBoyName = orderData['delivery_boy_name']?.toString() ?? 'Delivery Boy';

      String customerMessage = '';
      String storeMessage = '';

      // Prepare exact beautiful messages
      switch (normalizedStatus) {
        case 'Accepted':
          customerMessage = '''🌟 *TryEat Order Update* 🌟\n\nHello *$customerName* 👋\n\nGreat news! 🎉 Your order *#$orderId* has been *accepted successfully*. ✅\n\n🛍️ Our team is now preparing your order with care.\n🚚 We’ll keep you updated as it moves towards you.\n\nThank you for choosing *TryEat* ❤️\n\n_Freshness delivered with care._''';
          storeMessage = '''🔔 *TryEat – New Order Update*\n\nHello *$storeManagerName* 👋\n\nOrder *#$orderId* has been *accepted successfully*. ✅\n\n👤 Customer: *$customerName*\n📞 Customer: *$userPhone*\n🚚 Delivery Boy: *$deliveryBoyName*\n\nPlease proceed with the order preparation.\n\nThank you,\n*TryEat Team* 🤝''';
          break;
        case 'Picked Up':
          customerMessage = '''🚚 *TryEat Order Update*\n\nHello *$customerName* 👋\n\nGreat news! 🎉 Your order *#$orderId* has been *picked up by our delivery partner*.\n\n🛵 Your order is now *on its way to you*.\n📍 Our delivery partner is heading towards your location.\n\nPlease keep your phone available in case our delivery partner needs to contact you.\n\nThank you for choosing *TryEat* ❤️\n\n_Freshness delivered with care._''';
          storeMessage = '''🚚 *TryEat – Order Update*\n\nHello *$storeManagerName* 👋\n\nOrder *#$orderId* has been *picked up by the delivery partner*. ✅\n\n👤 Customer: *$customerName*\n🚚 Delivery Boy: *$deliveryBoyName*\n\nThe order is now *on its way to the customer*. 📍\n\nThank you,\n*TryEat Team* 🤝''';
          break;
        case 'Returned To Store':
        case 'RTO':
          customerMessage = '''🔄 *TryEat Order Update*\n\nHello *$customerName* 👋\n\nWe’re sorry for the inconvenience. Your order *#$orderId* has been *returned to the store*.\n\n🏪 Our team is reviewing the situation and will update you with the next steps.\n\nWe appreciate your patience and understanding. 🙏\n\n❤️ *TryEat Team*''';
          storeMessage = '''🔄 *TryEat – Return Update*\n\nHello *$storeManagerName* 👋\n\nOrder *#$orderId* has been *returned to the store*.\n\n👤 Customer: *$customerName*\n🚚 Delivery Boy: *$deliveryBoyName*\n\nPlease verify the returned order and take the necessary action.\n\n*TryEat Team* 🤝''';
          break;
        case 'Cancelled':
          customerMessage = '''❌ *TryEat Order Update*\n\nHello *$customerName* 👋\n\nYour order *#$orderId* has been *cancelled*.\n\nWe’re sorry we couldn’t complete your order this time. 🙏\n\nIf you need any assistance, our support team is happy to help.\n\nThank you for choosing *TryEat* ❤️''';
          storeMessage = '''❌ *TryEat – Order Update*\n\nHello *$storeManagerName* 👋\n\nOrder *#$orderId* has been *cancelled*.\n\n👤 Customer: *$customerName*\n📞 Customer: *$userPhone*\n\nPlease check the order and update the store records accordingly.\n\n*TryEat Team* 🤝''';
          break;
        case 'Delivered':
          customerMessage = '''🎉 *TryEat Order Delivered!* 🎉\n\nHello *$customerName* 👋\n\nYour order *#$orderId* has been *delivered successfully*. ✅📦\n\nWe hope everything arrived just the way you expected. 😊\n\nThank you for choosing *TryEat* ❤️\n\n⭐ We look forward to serving you again!\n\n_Freshness delivered with care._''';
          storeMessage = '''✅ *TryEat – Delivery Completed*\n\nHello *$storeManagerName* 👋\n\nOrder *#$orderId* has been *delivered successfully*. 🎉\n\n👤 Customer: *$customerName*\n🚚 Delivery Boy: *$deliveryBoyName*\n\nOrder delivery has been completed successfully.\n\nThank you,\n*TryEat Team* 🤝''';
          break;
      }

      bool isCustomerSent = false;
      bool isStoreSent = false;

      // 4. Send to Customer
      if (userPhone.isNotEmpty) {
        isCustomerSent = await _sendWhatsAppMessage(userPhone, customerMessage);
      } else {
        isCustomerSent = true; // Ignore if missing phone so it doesn't block the other sender
      }

      // 5. Send to Store Manager
      if (storeManagerPhone.isNotEmpty) {
        isStoreSent = await _sendWhatsAppMessage(storeManagerPhone, storeMessage);
      } else {
        isStoreSent = true; // Ignore if missing phone so it doesn't block the other sender
      }

      // 6. Strict Duplicate Prevention Logic
      // FIX: ONLY MARK AS SENT IF BOTH SUCCEEDED. If one fails, the key is not saved, and polling will retry it later.
      if (isCustomerSent && isStoreSent) {
        await prefs.setBool(key, true);
        debugPrint('[WHATSAPP] Successfully sent and saved key: $key');
      } else {
        debugPrint('[WHATSAPP] One or both messages failed. Key not saved. Will retry on next poll.');
      }

    } catch (e) {
      debugPrint('WhatsAppStatusService Overall Error: $e');
    }
  }

  // Uses existing auth & formatting rules
  static Future<bool> _sendWhatsAppMessage(String rawPhone, String message) async {
    if (rawPhone.isEmpty) return false;
    try {
      String phone = rawPhone.replaceAll(RegExp(r'[^\d]'), '');
      if (phone.length == 10) phone = '91$phone'; // Apply India Country Code if necessary

      final url = Uri.parse(
          'https://wapi.iconicsolution.co.in/wapp/v2/api/send?apikey=$_waApiKey&mobile=$phone&msg=${Uri.encodeComponent(message)}');

      // Increased timeout to 10s for better reliability
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return true;
      }
      return false;
    } catch (e) {
      debugPrint("WhatsApp HTTP API Error: $e");
      return false; // Let the polling retry the send later since we returned false
    }
  }
}