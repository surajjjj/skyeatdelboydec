// // store_selection_screen.dart
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'dart:convert';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'auth_service.dart';
// import 'home_screen.dart';
//
// const Color brandGreen = Color(0xFF00C853);
// const Color cardBg = Color(0xFF1E1E1E);
//
// class StoreSelectionScreen extends StatefulWidget {
//   final String city;
//   final String phoneNumber;
//   final String vehicle;
//   final Map<String, dynamic>? deliveryBoy;
//
//   const StoreSelectionScreen({
//     super.key,
//     required this.city,
//     required this.phoneNumber,
//     required this.vehicle,
//     this.deliveryBoy,
//   });
//
//   @override
//   State<StoreSelectionScreen> createState() => _StoreSelectionScreenState();
// }
//
// class _StoreSelectionScreenState extends State<StoreSelectionScreen> {
//   List<dynamic> stores = [];
//   bool isLoading = true;
//   int? selectedStoreId;
//   bool _isSaving = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _fetchStores();
//   }
//
//   Future<void> _fetchStores() async {
//     try {
//       final response = await http.get(
//         Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores'),
//       ).timeout(const Duration(seconds: 15));
//
//       if (response.statusCode == 200) {
//         final data = json.decode(response.body);
//         if (data['status'] == 'success') {
//           setState(() {
//             stores = (data['data'] as List).where((store) {
//               final storeCity = (store['city'] ?? '').toString().toLowerCase();
//               return storeCity.contains(widget.city.toLowerCase());
//             }).toList();
//             isLoading = false;
//           });
//         }
//       }
//     } catch (e) {
//       setState(() => isLoading = false);
//     }
//   }
//
//   Future<void> _saveStoreAndProceed() async {
//     if (selectedStoreId == null) return;
//
//     setState(() => _isSaving = true);
//
//     try {
//       Map<String, dynamic>? deliveryBoy = widget.deliveryBoy;
//
//       // If delivery boy not passed, fetch it
//       if (deliveryBoy == null) {
//         deliveryBoy = await _getDeliveryBoyByPhone(widget.phoneNumber);
//       }
//
//       if (deliveryBoy == null) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Delivery boy not found. Please login again.')),
//         );
//         setState(() => _isSaving = false);
//         return;
//       }
//
//       // Update store_id
//       final success = await _updateStoreId(
//         deliveryBoy['id'].toString(),
//         selectedStoreId!,
//       );
//
//       if (success) {
//         // Fetch updated delivery boy data
//         final updatedDeliveryBoy = await _getDeliveryBoyByPhone(widget.phoneNumber);
//         final finalDeliveryBoy = updatedDeliveryBoy ?? deliveryBoy;
//
//         // Save delivery boy data locally
//         await AuthService.saveDeliveryBoyData(finalDeliveryBoy);
//
//         if (mounted) {
//           // Navigate to home screen
//           Navigator.pushReplacement(
//             context,
//             MaterialPageRoute(
//               builder: (context) => HomeScreen(deliveryBoy: finalDeliveryBoy),
//             ),
//           );
//         }
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Failed to save store. Please try again.')),
//         );
//         setState(() => _isSaving = false);
//       }
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Error: ${e.toString()}')),
//       );
//       setState(() => _isSaving = false);
//     }
//   }
//
//   Future<Map<String, dynamic>?> _getDeliveryBoyByPhone(String phone) async {
//     try {
//       final response = await http.get(
//         Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys'),
//       ).timeout(const Duration(seconds: 15));
//
//       if (response.statusCode == 200) {
//         final data = json.decode(response.body);
//         if (data['status'] == 'success' && data['data'] is List) {
//           final List<dynamic> deliveryBoys = data['data'];
//           for (var boy in deliveryBoys) {
//             if (boy['mobile_number'] == phone) {
//               return boy;
//             }
//           }
//         }
//       }
//       return null;
//     } catch (e) {
//       print('Error fetching delivery boy: $e');
//       return null;
//     }
//   }
//
//   Future<bool> _updateStoreId(String deliveryBoyId, int storeId) async {
//     try {
//       final response = await http.post(
//         Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys&operation=update'),
//         headers: {'Content-Type': 'application/json'},
//         body: json.encode({
//           'id': int.parse(deliveryBoyId),
//           'store_id': storeId,
//         }),
//       ).timeout(const Duration(seconds: 15));
//
//       print('Update store response: ${response.body}');
//
//       if (response.statusCode == 200) {
//         final data = json.decode(response.body);
//         return data['status'] == 'success';
//       }
//       return false;
//     } catch (e) {
//       print('Error updating store: $e');
//       return false;
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.black,
//       appBar: AppBar(
//         backgroundColor: Colors.black,
//         title: const Text('Select store', style: TextStyle(color: Colors.white)),
//         iconTheme: const IconThemeData(color: Colors.white),
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back, color: Colors.white),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: isLoading
//           ? const Center(child: CircularProgressIndicator(color: brandGreen))
//           : stores.isEmpty
//           ? Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: [
//             const Icon(Icons.storefront, color: Colors.grey, size: 80),
//             const SizedBox(height: 16),
//             Text(
//               'No stores found in ${widget.city}',
//               style: const TextStyle(color: Colors.white, fontSize: 18),
//             ),
//             const SizedBox(height: 8),
//             Text(
//               'Please try selecting a different city',
//               style: TextStyle(color: Colors.grey[400]),
//             ),
//             const SizedBox(height: 20),
//             ElevatedButton(
//               onPressed: () {
//                 Navigator.pop(context);
//               },
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: brandGreen,
//               ),
//               child: const Text('Go Back'),
//             ),
//           ],
//         ),
//       )
//           : Column(
//         children: [
//           Padding(
//             padding: const EdgeInsets.all(16.0),
//             child: TextField(
//               style: const TextStyle(color: Colors.white),
//               decoration: InputDecoration(
//                 hintText: 'Search stores in your city',
//                 hintStyle: const TextStyle(color: Colors.grey),
//                 prefixIcon: const Icon(Icons.search, color: brandGreen),
//                 filled: true,
//                 fillColor: cardBg,
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(8),
//                   borderSide: BorderSide.none,
//                 ),
//               ),
//             ),
//           ),
//
//           Padding(
//             padding: const EdgeInsets.symmetric(vertical: 8.0),
//             child: Text(
//               'NEARBY STORES IN ${widget.city.toUpperCase()}',
//               style: const TextStyle(color: Colors.grey, fontSize: 12, letterSpacing: 1.2),
//             ),
//           ),
//
//           Expanded(
//             child: ListView.builder(
//               padding: const EdgeInsets.all(16),
//               itemCount: stores.length,
//               itemBuilder: (context, index) {
//                 final store = stores[index];
//                 final isSelected = selectedStoreId == store['id'];
//
//                 return GestureDetector(
//                   onTap: () => setState(() => selectedStoreId = store['id']),
//                   child: Container(
//                     margin: const EdgeInsets.only(bottom: 16),
//                     padding: const EdgeInsets.all(16),
//                     decoration: BoxDecoration(
//                       color: cardBg,
//                       borderRadius: BorderRadius.circular(12),
//                       border: Border.all(
//                         color: isSelected ? brandGreen : Colors.transparent,
//                         width: 1,
//                       ),
//                     ),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Row(
//                           mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                           children: [
//                             Expanded(
//                               child: Text(
//                                 store['store_name'] ?? 'Store Name',
//                                 style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
//                               ),
//                             ),
//                             Icon(
//                               isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
//                               color: isSelected ? brandGreen : Colors.grey,
//                             )
//                           ],
//                         ),
//                         const SizedBox(height: 8),
//                         Text(
//                           store['address'] ?? 'Store Address',
//                           style: const TextStyle(color: Colors.grey, fontSize: 14),
//                         ),
//                         const SizedBox(height: 4),
//                         Row(
//                           children: [
//                             const Icon(Icons.storefront, color: Colors.grey, size: 16),
//                             const SizedBox(width: 4),
//                             Text(
//                               'Store ID: ${store['id']}',
//                               style: const TextStyle(color: Colors.grey, fontSize: 12),
//                             ),
//                           ],
//                         ),
//                       ],
//                     ),
//                   ),
//                 );
//               },
//             ),
//           ),
//
//           Padding(
//             padding: const EdgeInsets.all(16.0),
//             child: SizedBox(
//               width: double.infinity,
//               height: 50,
//               child: _isSaving
//                   ? const Center(child: CircularProgressIndicator(color: brandGreen))
//                   : ElevatedButton(
//                 onPressed: selectedStoreId == null ? null : _saveStoreAndProceed,
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: brandGreen,
//                   disabledBackgroundColor: Colors.grey[800],
//                 ),
//                 child: const Text('Continue to Dashboard', style: TextStyle(color: Colors.white, fontSize: 16)),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }