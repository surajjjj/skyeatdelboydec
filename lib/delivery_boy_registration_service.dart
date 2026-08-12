// lib/services/delivery_boy_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as path;

class DeliveryBoyService {
  static const String API_URL = 'https://tryeat-localadmin.skyeat.in/Store_API.php';

  // ==========================================
  // UPLOAD IMAGE
  // ==========================================
  static Future<String?> uploadImage(String? imagePath, String type) async {
    if (imagePath == null || imagePath.isEmpty) {
      print('❌ Image path is null or empty');
      return null;
    }

    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        print('❌ File does not exist: $imagePath');
        return null;
      }

      print('📤 Uploading image: $type - ${file.path}');

      final uri = Uri.parse('$API_URL?table=delivery_boys');
      final request = http.MultipartRequest('POST', uri);

      final fileExtension = path.extension(file.path);
      final contentType = fileExtension.toLowerCase() == '.png'
          ? MediaType('image', 'png')
          : MediaType('image', 'jpeg');

      request.files.add(
        await http.MultipartFile.fromPath(
          type,
          file.path,
          contentType: contentType,
        ),
      );

      final response = await request.send().timeout(const Duration(seconds: 30));
      final responseBody = await response.stream.bytesToString();

      print('📥 Upload response status: ${response.statusCode}');
      print('📥 Upload response body: $responseBody');

      if (response.statusCode == 200) {
        final data = json.decode(responseBody);
        if (data['status'] == 'success' && data['uploads'] != null) {
          final uploadPath = data['uploads'][type];
          if (uploadPath != null && uploadPath.isNotEmpty) {
            print('✅ Image uploaded successfully: $uploadPath');
            return uploadPath;
          }
        }
        print('❌ Upload failed: ${data['message'] ?? 'Unknown error'}');
        return null;
      } else {
        print('❌ HTTP error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('❌ Error uploading image: $e');
      return null;
    }
  }

  // ==========================================
  // UPDATE DELIVERY BOY LOCATION (NEW)
  // ==========================================
  static Future<bool> updateLocation(int deliveryBoyId, double lat, double lng) async {
    try {
      if (deliveryBoyId == 0) return false;

      print('📍 Updating Location -> ID: $deliveryBoyId | Lat: $lat | Lng: $lng');

      // We use the existing API which acts as an UPDATE if 'id' is passed
      final response = await http.post(
        Uri.parse('$API_URL?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId,
          'latitude': lat.toString(),
          'longitude': lng.toString(),
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          print('✅ Location successfully updated in DB.');
          return true;
        }
      }
      print('❌ Location update failed: ${response.body}');
      return false;
    } catch (e) {
      print('❌ Error updating location: $e');
      return false;
    }
  }

  // ==========================================
  // SAVE DELIVERY BOY
  // ==========================================
  static Future<Map<String, dynamic>> saveDeliveryBoy({
    required String phoneNumber,
    required String fullName,
    required String vehicleType,
    required String city,
    required int storeId,
    required String panNumber,
    String? panImagePath,
    String? documentFrontPath,
    String? documentBackPath,
    String? faceImagePath,

  }) async {
    try {
      print('📤 Starting saveDeliveryBoy for phone: $phoneNumber');

      // Upload images first
      final uploadedPanImage = await uploadImage(panImagePath, 'pan');
      final uploadedFrontImage = await uploadImage(documentFrontPath, 'document_front');
      final uploadedBackImage = await uploadImage(documentBackPath, 'document_back');
      final uploadedFaceImage = await uploadImage(faceImagePath, 'face');

      print('📸 Upload results:');
      print('  PAN: $uploadedPanImage');
      print('  Front: $uploadedFrontImage');
      print('  Back: $uploadedBackImage');
      print('  Face: $uploadedFaceImage');

      // Check if delivery boy exists
      final existingBoy = await getDeliveryBoyByPhone(phoneNumber);

      final username = 'DB_${phoneNumber.isNotEmpty ? phoneNumber : DateTime.now().millisecondsSinceEpoch.toString()}';
      final email = 'delivery_${phoneNumber.isNotEmpty ? phoneNumber : DateTime.now().millisecondsSinceEpoch.toString()}@tryeat.com';

      print('📝 Generated username: $username');
      print('📝 Generated email: $email');

      Map<String, dynamic> requestData = {
        'mobile_number': phoneNumber,
        'full_name': fullName.isNotEmpty ? fullName : 'Delivery Boy',
        'username': username,
        'email': email,
        'vehicle_type': vehicleType,
        'city': city,
        'store_id': storeId,
        'pan_number': panNumber,
        'is_active': 0, // ✅ Default 0 - pending admin approval
        'is_available': 0,
        'joined_date': DateTime.now().toIso8601String().split('T')[0],
      };

      // Add image paths if uploaded
      if (uploadedPanImage != null && uploadedPanImage.isNotEmpty) {
        requestData['pan_image'] = uploadedPanImage;
      }
      if (uploadedFrontImage != null && uploadedFrontImage.isNotEmpty) {
        requestData['document_front_image'] = uploadedFrontImage;
      }
      if (uploadedBackImage != null && uploadedBackImage.isNotEmpty) {
        requestData['document_back_image'] = uploadedBackImage;
      }
      if (uploadedFaceImage != null && uploadedFaceImage.isNotEmpty) {
        requestData['face_image'] = uploadedFaceImage;
      }

      if (existingBoy != null) {
        requestData['id'] = existingBoy['id'];
        print('📤 Updating existing delivery boy ID: ${existingBoy['id']}');
      } else {
        print('📤 Creating new delivery boy');
      }

      print('📤 Request data: $requestData');

      final response = await http.post(
        Uri.parse('$API_URL?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestData),
      ).timeout(const Duration(seconds: 30));

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final id = data['id'] ?? (existingBoy != null ? existingBoy['id'] : 0);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt('delivery_boy_id', id);
          await prefs.setString('delivery_boy_data', json.encode(requestData));
          print('✅ Delivery boy saved successfully with ID: $id');
          return {
            'success': true,
            'id': id,
            'data': data,
          };
        }
        print('❌ API returned error: ${data['message']}');
        return {'success': false, 'error': data['message'] ?? 'Failed to save'};
      }
      print('❌ HTTP error: ${response.statusCode}');
      return {'success': false, 'error': 'Server error: ${response.statusCode}'};
    } catch (e) {
      print('❌ Error saving delivery boy: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==========================================
  // GET DELIVERY BOY BY PHONE
  // ==========================================
  static Future<Map<String, dynamic>?> getDeliveryBoyByPhone(String phone) async {
    try {
      final response = await http.get(
        Uri.parse('$API_URL?table=delivery_boys'),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] is List) {
          final List<dynamic> boys = data['data'];
          for (var boy in boys) {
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
  // SAVE PAYMENT TRANSACTION - FIXED (No Activation)
  // ==========================================
  static Future<Map<String, dynamic>> savePaymentTransaction({
    required int deliveryBoyId,
    required String razorpayPaymentId,
    required String transactionId,
    required double amount,
    required String method,
    required String status, // 'pending', 'success', 'cancel'
  }) async {
    try {
      if (deliveryBoyId == 0) {
        return {
          'success': false,
          'error': 'Delivery boy ID is required'
        };
      }

      // Map status to database enum values
      String dbStatus = 'pending';
      if (status.toLowerCase() == 'success') {
        dbStatus = 'success';
      } else if (status.toLowerCase() == 'cancel' || status.toLowerCase() == 'cancelled') {
        dbStatus = 'cancel';
      } else if (status.toLowerCase() == 'failed') {
        dbStatus = 'cancel';
      }

      final Map<String, dynamic> requestData = {
        'delivery_boy_id': deliveryBoyId,
        'razorpay_payment_id': razorpayPaymentId.isNotEmpty ? razorpayPaymentId : 'N/A',
        'transaction_id': transactionId.isNotEmpty ? transactionId : 'N/A',
        'amount': amount.toStringAsFixed(2),
        'method': method.isNotEmpty ? method : 'razorpay',
        'status': dbStatus,
      };

      print('📤 Saving payment transaction: $requestData');

      final response = await http.post(
        Uri.parse('$API_URL?table=delivery_boys_payment_transactions'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestData),
      ).timeout(const Duration(seconds: 30));

      print('📥 Payment response status: ${response.statusCode}');
      print('📥 Payment response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          // ✅ REMOVED: Do NOT activate delivery boy here
          // Activation is done by admin manually
          print('✅ Payment transaction recorded successfully (status: $status)');
          return {
            'success': true,
            'data': data,
            'message': 'Payment transaction recorded successfully',
            'id': data['id'] ?? 0,
          };
        } else {
          return {
            'success': false,
            'error': data['message'] ?? 'Failed to record payment transaction',
          };
        }
      } else {
        return {
          'success': false,
          'error': 'Server error: ${response.statusCode} - ${response.body}',
        };
      }
    } catch (e) {
      print('❌ Error saving payment: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  // ==========================================
  // GET STORE BY ID
  // ==========================================
  static Future<Map<String, dynamic>?> getStoreById(int storeId) async {
    try {
      final response = await http.get(
        Uri.parse('$API_URL?table=stores&id=$storeId'),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] is List && data['data'].isNotEmpty) {
          return data['data'][0];
        }
      }
      return null;
    } catch (e) {
      print('Error fetching store: $e');
      return null;
    }
  }

  // ==========================================
  // ACTIVATE DELIVERY BOY - Admin Only
  // ==========================================
  static Future<Map<String, dynamic>> activateDeliveryBoy(int deliveryBoyId) async {
    try {
      final response = await http.post(
        Uri.parse('$API_URL?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId,
          'is_active': 1,
          'is_available': 1,
        }),
      ).timeout(const Duration(seconds: 20));

      final data = json.decode(response.body);
      print('📥 Activation response: ${response.body}');
      return {
        'success': data['status'] == 'success',
        'message': data['message'] ?? 'Activated',
      };
    } catch (e) {
      print('Error activating: $e');
      return {'success': false, 'error': e.toString()};
    }
  }
}