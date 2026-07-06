import 'package:flutter/material.dart';

class OrderDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> orderData;

  const OrderDetailsScreen({super.key, required this.orderData});

  // Helper color function for order status
  Color _getStatusColor(dynamic status) {
    String st = status?.toString().toLowerCase() ?? '';
    if (st.contains('pending')) return Colors.orange;
    if (st.contains('process')) return Colors.blue;
    if (st.contains('complete') || st.contains('deliver')) return Colors.green;
    if (st.contains('cancel')) return Colors.red;
    return Colors.grey;
  }

  // --- IMPROVED: Helper function to clean messy image URLs ---
  String _cleanImageUrl(String? url) {
    if (url == null || url.isEmpty) return '';

    // Check if URL has protocol
    if (url.contains('://')) {
      // Split at protocol
      final parts = url.split('://');
      if (parts.length == 2) {
        // Clean the path part (after protocol)
        final cleanedPath = parts[1].replaceAll(RegExp(r'/+/'), '/');
        return '${parts[0]}://$cleanedPath';
      }
    }

    // If no protocol, just clean all slashes
    return url.replaceAll(RegExp(r'/+/'), '/');
  }

  @override
  Widget build(BuildContext context) {
    final status = orderData['status'] ?? 'Unknown';
    final statusColor = _getStatusColor(status);

    // Safely extract items list
    List<dynamic> items = [];
    if (orderData['items'] != null && orderData['items'] is List) {
      items = orderData['items'];
    }

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('Order #${orderData['id'] ?? 'N/A'}'),
        backgroundColor: const Color(0xFFF95721),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- STATUS BANNER ---
            Container(
              width: double.infinity,
              color: statusColor.withOpacity(0.1),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: statusColor),
                  const SizedBox(width: 12),
                  Text(
                    'Status: ${status.toString().toUpperCase()}',
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- CUSTOMER DETAILS CARD ---
                  const Text("Customer Details", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDetailRow(Icons.person, 'Name', orderData['user_name']),
                          const Divider(),
                          _buildDetailRow(Icons.phone, 'Phone', orderData['user_phone']),
                          const Divider(),
                          _buildDetailRow(Icons.location_on, 'Address', orderData['user_address']),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // --- ORDER INFO CARD ---
                  const Text("Order Information", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDetailRow(Icons.calendar_today, 'Date & Time', '${orderData['order_date']} | ${orderData['order_time']}'),
                          const Divider(),
                          _buildDetailRow(Icons.payment, 'Payment Method', orderData['payment_method']),
                          const Divider(),
                          _buildDetailRow(Icons.local_shipping, 'Courier Charges', '₹${orderData['courier_charges'] ?? '0.00'}'),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // --- ORDER ITEMS LIST ---
                  Text("Items (${items.length})", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // --- UPDATED: Image loading with cleaned URL and loading/error handling ---
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  _cleanImageUrl(item['item_image']),
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF95721)),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) {
                                    // Debug print to check the URL
                                    print('Image load error: $error');
                                    print('Image URL: ${_cleanImageUrl(item['item_image'])}');
                                    return Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey[300],
                                      child: const Icon(
                                        Icons.image_not_supported,
                                        color: Colors.grey,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Item Details
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['item_name'] ?? 'Unknown Item',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Qty: ${item['quantity']}  •  Size: ${item['small_cart_fee'] ?? 'N/A'}',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Item Price
                              Text(
                                '₹${item['price']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFFF95721),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // --- BILLING SUMMARY ---
                  Card(
                    color: Colors.orange[50],
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.orange[200]!),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Grand Total",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            "₹${orderData['grand_total_cut_del_charge'] ?? orderData['net_payable_hotel'] ?? '0.00'}",
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF95721),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
      // --- BOTTOM ACTION BAR ---
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton(
            onPressed: () {
              // TODO: Add logic for delivery boy actions (Accept, Update Status, etc.)
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF95721),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              "UPDATE ORDER STATUS",
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Helper widget to build rows for the details cards
  Widget _buildDetailRow(IconData icon, String title, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value?.toString().isNotEmpty == true ? value.toString() : 'N/A',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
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