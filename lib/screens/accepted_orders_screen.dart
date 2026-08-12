import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;



class AcceptedOrdersCard extends StatelessWidget {
  final int deliveryBoyId;
  final int orderCount; // 👈 NEW PARAMETER
  final VoidCallback onTap;

  const AcceptedOrdersCard({
    super.key,
    required this.deliveryBoyId,
    required this.orderCount, // 👈 REQUIRED HERE
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Icon(Icons.fact_check, color: Colors.blue, size: 28),
                  const SizedBox(height: 8),
                  Text(
                    orderCount.toString(), // 👈 SHOWS THE NUMBER (0, 1, 2, 3...)
                    style: const TextStyle(
                      fontSize: 22, // Made it slightly larger for numbers
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Accepted Orders',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AcceptedOrdersScreen extends StatefulWidget {
  final int deliveryBoyId;

  const AcceptedOrdersScreen({
    super.key,
    required this.deliveryBoyId,
  });

  @override
  State<AcceptedOrdersScreen> createState() => _AcceptedOrdersScreenState();
}

class _AcceptedOrdersScreenState extends State<AcceptedOrdersScreen> {
  // 1. ⚡ ADD STATIC CACHE: Remembers orders even when screen is closed
  static List<Map<String, dynamic>> _cachedOrders = [];

  List<Map<String, dynamic>> _acceptedOrders = [];
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();

    // 2. ⚡ INSTANT LOAD: If we have cached data, show it immediately
    if (_cachedOrders.isNotEmpty) {
      _acceptedOrders = List.from(_cachedOrders);
      _isLoading = false; // Don't show the spinner!
    }

    // 3. ⚡ SILENT UPDATE: Fetch latest data in the background
    _fetchAcceptedOrders(isBackgroundRefresh: _cachedOrders.isNotEmpty);
  }

  // ==========================================
  // FETCH & FILTER ACCEPTED ORDERS
  // ==========================================
  // Added a parameter to know if we should show a loading spinner
  Future<void> _fetchAcceptedOrders({bool isBackgroundRefresh = false}) async {
    // Only show spinner if we have NO cached data
    if (!isBackgroundRefresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
    }

    try {
      final url = 'https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order';
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> allOrders = data['data'];

          // Filter orders for this specific delivery boy AND where status contains "accept"
          final filteredOrders = allOrders.where((order) {
            final String status = (order['status'] ?? order['order_status'] ?? '').toString().toLowerCase();
            final String orderBoyId = (order['delivery_boy_id'] ?? '').toString();
            final String myBoyId = widget.deliveryBoyId.toString();

            // Match Delivery Boy ID
            bool isMyOrder = (orderBoyId == myBoyId);

            // Match Status (Handles 'Accepted', 'Accepts', 'Accept')
            bool isAcceptedStatus = status.contains('accept');

            return isMyOrder && isAcceptedStatus;
          }).map((e) => Map<String, dynamic>.from(e)).toList();

          // 4. ⚡ UPDATE CACHE WITH NEW DATA
          _cachedOrders = List.from(filteredOrders);

          if (mounted) {
            setState(() {
              _acceptedOrders = filteredOrders;
              _isLoading = false;
            });
          }
        } else {
          throw Exception("Invalid data format received from server.");
        }
      } else {
        throw Exception("Failed to load orders (Status: ${response.statusCode})");
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          // Only show error if we have no cached data to show
          if (_acceptedOrders.isEmpty) {
            _errorMessage = "Unable to fetch accepted orders.\n${e.toString().split(':').last.trim()}";
          }
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // HELPERS
  // ==========================================
  String _formatCurrency(dynamic amount) {
    if (amount == null) return '₹0.00';
    try {
      return '₹${double.parse(amount.toString()).toStringAsFixed(2)}';
    } catch (e) {
      return '₹${amount.toString()}';
    }
  }

  Color _getOrderStatusColor(String status) {
    if (status.toLowerCase().contains('accept')) {
      return Colors.blue;
    }
    return Colors.grey;
  }

  // ==========================================
  // ORDER DETAILS BOTTOM SHEET
  // ==========================================
  void _showOrderDetailsSheet(Map<String, dynamic> order) {
    final totalAmount = order['total_amount'] ?? 0;
    final status = (order['status'] ?? order['order_status'] ?? 'Unknown').toString();

    final dynamic rawItems = order['items'] ??
        order['order_items'] ??
        order['products'] ??
        order['cart_items'];
    final List<dynamic> items = rawItems is List ? rawItems : [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Order #${order['id'] ?? order['order_id'] ?? 'N/A'}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: _getOrderStatusColor(status),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          status.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    order['order_date'] != null ? order['order_date'].toString() : '',
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 20),
                  const Text('Customer Details', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange)),
                  const SizedBox(height: 8),
                  Text('Name: ${order['user_name'] ?? order['customer_name'] ?? 'N/A'}', style: const TextStyle(fontSize: 14)),
                  Text('Phone: ${order['user_phone'] ?? order['phone'] ?? 'N/A'}', style: const TextStyle(fontSize: 14)),
                  Text('Address: ${order['user_address'] ?? order['delivery_address'] ?? order['address'] ?? 'N/A'}', style: const TextStyle(fontSize: 14)),

                  const SizedBox(height: 16),
                  const Text('Payment Details', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange)),
                  const SizedBox(height: 8),
                  Text('Total Amount: ${_formatCurrency(totalAmount)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  Text('Payment Method: ${order['payment_method'] ?? 'N/A'}', style: const TextStyle(fontSize: 14)),

                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Items', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange)),
                    const SizedBox(height: 8),
                    ...items.map((item) {
                      final Map<String, dynamic> it = item is Map<String, dynamic> ? item : {};
                      final name = it['name'] ?? it['product_name'] ?? it['item_name'] ?? 'Item';
                      final qty = it['quantity'] ?? it['qty'] ?? 1;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text('$name  x$qty', style: const TextStyle(fontSize: 13)),
                      );
                    }),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: const BorderSide(color: Color(0xFFF95721)),
                          foregroundColor: const Color(0xFFF95721)
                      ),
                      child: const Text('Close Details'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // BUILD ORDER CARD
  // ==========================================
  Widget _buildOrderCard(Map<String, dynamic> order) {
    final totalAmount = order['total_amount'] ?? 0;
    final status = (order['status'] ?? order['order_status'] ?? 'Unknown').toString();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showOrderDetailsSheet(order),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Order #${order['id'] ?? order['order_id'] ?? 'N/A'}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getOrderStatusColor(status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _getOrderStatusColor(status).withOpacity(0.5)),
                    ),
                    child: Text(
                      status.toUpperCase(),
                      style: TextStyle(
                        color: _getOrderStatusColor(status),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order['user_name'] ?? order['customer_name'] ?? 'Customer',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[800],
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order['user_address'] ?? order['delivery_address'] ?? order['address'] ?? 'Address not available',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatCurrency(totalAmount),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Colors.green,
                      fontSize: 16,
                    ),
                  ),
                  Row(
                    children: [
                      Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                      const SizedBox(width: 6),
                      Text(
                        order['order_date'] != null
                            ? order['order_date'].toString().substring(0, 10)
                            : 'N/A',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MAIN BUILD
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        title: const Text('Accepted Orders', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFFF95721),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: RefreshIndicator(
        color: const Color(0xFFF95721),
        onRefresh: () => _fetchAcceptedOrders(isBackgroundRefresh: true),
        child: _isLoading
            ? const Center(
          child: CircularProgressIndicator(color: Color(0xFFF95721)),
        )
            : _errorMessage.isNotEmpty && _acceptedOrders.isEmpty
            ? SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 60, color: Colors.red[300]),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red[700], fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _fetchAcceptedOrders(),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF95721)),
                    child: const Text('Try Again', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        )
            : _acceptedOrders.isEmpty
            ? SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 80, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text(
                    'No Accepted Orders Yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Orders you accept will appear here.',
                    style: TextStyle(color: Colors.grey[500]),
                  ),
                ],
              ),
            ),
          ),
        )
            : ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _acceptedOrders.length,
          itemBuilder: (context, index) {
            return _buildOrderCard(_acceptedOrders[index]);
          },
        ),
      ),
    );
  }
}