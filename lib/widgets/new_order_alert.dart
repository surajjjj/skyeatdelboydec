import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http; // Added http import
import '../services_odrnotfiction/order_notification_service.dart';
import '../whatsapp_status_service.dart';

class NewOrderAlert extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final Map<String, dynamic> deliveryBoy;
  final Map<String, dynamic> storeData;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const NewOrderAlert({
    super.key,
    required this.orderData,
    required this.deliveryBoy,
    required this.storeData,
    required this.onAccept,
    required this.onReject,
  });

  @override
  State<NewOrderAlert> createState() => _NewOrderAlertState();
}

class _NewOrderAlertState extends State<NewOrderAlert> {
  Timer? _countdownTimer;
  int _remainingSeconds = 120;
  bool _isAccepting = false;
  String? _selectedRejectReason;
  bool _showReasonDropdown = false;

  final List<String> _rejectReasons = [
    'Too far away',
    'Already have orders',
    'Vehicle issue',
    'Not feeling well',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _startCountdown();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    OrderNotificationService.clearCurrentOrder();

    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _remainingSeconds--;
        if (_remainingSeconds <= 0) {
          timer.cancel();
          _handleAutoTimeout();
        }
      });
    });
  }

  // ==========================================
  // HANDLE ACCEPT
  // ==========================================
  Future<void> _handleAccept() async {
    if (_isAccepting) return;
    _countdownTimer?.cancel();

    if (mounted) setState(() => _isAccepting = true);

    final deliveryBoyId = int.tryParse(widget.deliveryBoy['id']?.toString() ?? '0');
    final deliveryBoyName = widget.deliveryBoy['full_name'] ?? 'Delivery Boy';

    if (deliveryBoyId == null || deliveryBoyId == 0) {
      if (mounted) setState(() => _isAccepting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid delivery boy ID'), backgroundColor: Colors.red),
      );
      return;
    }

    try {
      final result = await OrderNotificationService.acceptOrder(
        orderId: widget.orderData['id'],
        deliveryBoyId: deliveryBoyId,
        deliveryBoyName: deliveryBoyName,
      );

      if (!mounted) return;

      if (result['success']) {


        // ---> FIX: ADD THIS FOR ACCEPTED <---
        widget.orderData['status'] = 'Accepted';
        await WhatsAppStatusService.checkAndSendStatusWhatsApp(widget.orderData, storeData: widget.storeData, forceSend: true);
        // ------------------------------------

        // ==========================================
        // ==========================================
        // UPDATE DELIVERY BOY AVAILABILITY TO 0
        // ==========================================
        try {
          final apiUrl = Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boys');
          await http.post(
            apiUrl,
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'id': deliveryBoyId,
              'is_available': 0,
            }),
          );
        } catch (e) {
          debugPrint('Failed to update availability: $e');
        }
        // ==========================================

        OrderNotificationService.stopAlarm();
        OrderNotificationService.clearCurrentOrder();

        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.of(context, rootNavigator: true).pop();
        }

        widget.onAccept();

      } else {
        setState(() => _isAccepting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['error'] ?? 'Failed to accept order'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAccepting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
      );
    }
  }

  // ==========================================
  // HANDLE MANUAL REJECT
  // ==========================================
  Future<void> _handleReject() async {
    if (_selectedRejectReason == null) return;
    _countdownTimer?.cancel();

    OrderNotificationService.stopAlarm();
    OrderNotificationService.clearCurrentOrder();

    if (mounted) setState(() => _isAccepting = true);

    final storeId = int.tryParse(widget.storeData['id']?.toString() ?? '0') ?? 0;
    final currentBoyId = int.tryParse(widget.deliveryBoy['id']?.toString() ?? '0') ?? 0;
    final currentBoyName = widget.deliveryBoy['full_name'] ?? 'Delivery Boy';

    final result = await OrderNotificationService.rejectOrder(
      orderId: widget.orderData['id'],
      reason: _selectedRejectReason!,
      storeId: storeId,
      currentBoyId: currentBoyId,
      currentBoyName: currentBoyName,
    );

    if (mounted) setState(() => _isAccepting = false);

    if (result['success'] == true && result['forced_self'] == true) {
      if (mounted) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.grey[900],
            title: const Text('🚨 No Delivery Boy Available', style: TextStyle(color: Colors.white)),
            content: const Text(
              'Currently, no other delivery boy is available for this store.\n\nThe system has automatically assigned this order to you. If you cancel again, it will keep assigning to you until someone else becomes available.',
              style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK, I UNDERSTAND', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Order passed to next available delivery boy'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }

    widget.onReject();
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  // ==========================================
  // AUTO-TIMEOUT
  // ==========================================
  void _handleAutoTimeout() async {
    _countdownTimer?.cancel();

    OrderNotificationService.stopAlarm();
    OrderNotificationService.clearCurrentOrder();
    await OrderNotificationService.clearLastOrderKey(); // Explicitly clear so next interval will trigger popup again

    widget.onReject();
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('⏰ Missed order! Waiting for next alert...'),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 2),
      ),
    );
  }

  String get _timeRemaining {
    final minutes = _remainingSeconds ~/ 60;
    final seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatCurrency(dynamic amount) {
    if (amount == null) return '₹0.00';
    if (amount is String) {
      final parsed = double.tryParse(amount);
      return parsed != null ? '₹${parsed.toStringAsFixed(2)}' : '₹$amount';
    } else if (amount is num) {
      return '₹${amount.toStringAsFixed(2)}';
    }
    return '₹$amount';
  }

  String _formatAmount(dynamic amount) {
    if (amount == null) return '0.00';
    if (amount is String) {
      final parsed = double.tryParse(amount);
      return parsed != null ? parsed.toStringAsFixed(2) : amount;
    } else if (amount is num) {
      return amount.toStringAsFixed(2);
    }
    return amount.toString();
  }

  List<Map<String, dynamic>> _parseOrderItems() {
    final order = widget.orderData;
    List<Map<String, dynamic>> items = [];

    try {
      final rawItems = order['items'] ?? order['order_items'] ?? order['products'] ?? order['cart_items'];

      if (rawItems is List && rawItems.isNotEmpty) {
        for (var item in rawItems) {
          if (item is Map<String, dynamic>) {
            items.add(item);
          } else if (item is String) {
            try {
              final decoded = json.decode(item);
              if (decoded is Map<String, dynamic>) items.add(decoded);
              else items.add({'name': item, 'quantity': 1, 'price': 0});
            } catch (_) {
              items.add({'name': item, 'quantity': 1, 'price': 0});
            }
          } else {
            items.add({'name': 'Item', 'quantity': 1, 'price': 0});
          }
        }
      }
    } catch (_) {}

    if (items.isEmpty) {
      final productName = order['product_name'] ?? order['item_name'] ?? 'Order Item';
      items.add({
        'name': productName,
        'quantity': int.tryParse(order['quantity']?.toString() ?? '1') ?? 1,
        'price': double.tryParse(order['price']?.toString() ?? '0') ?? 0,
        'image': order['product_image'] ?? order['item_image'] ?? '',
      });
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.orderData;
    final store = widget.storeData;

    final orderId = order['id']?.toString() ?? order['order_id']?.toString() ?? 'N/A';
    final storeName = store['store_name'] ?? 'Unknown Store';
    final customerName = order['user_name'] ?? order['customer_name'] ?? 'Guest';
    final customerPhone = order['user_phone'] ?? order['phone'] ?? '';
    final customerAddress = order['user_address'] ?? order['delivery_address'] ?? order['address'] ?? 'No address';
    final orderDate = order['order_date'] ?? order['created_at'] ?? '';

    final grandTotal = _formatAmount(order['total_amount'] ?? order['grand_total_cut_del_charge']);
    final paymentMethod = order['payment_method'] ?? 'COD';
    final isCOD = paymentMethod.toString().toUpperCase() == 'COD';

    final items = _parseOrderItems();
    final itemCount = items.length;
    double subtotal = 0;
    for (var item in items) {
      final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0;
      final qty = int.tryParse(item['quantity']?.toString() ?? '1') ?? 1;
      subtotal += price * qty;
    }

    final deliveryFee = _formatAmount(order['total_collect_delivery_charge'] ?? order['delivery_fee'] ?? 0);
    final discount = _formatAmount(order['coupon_discount_amount'] ?? order['discount'] ?? 0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('🔴 NEW ORDER', style: TextStyle(color: Colors.red, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 1)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: _remainingSeconds < 30 ? Colors.red : Colors.green,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('⏱️ $_timeRemaining', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.receipt_long, color: Colors.orange, size: 20),
                                const SizedBox(width: 8),
                                Text('Order #$orderId', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: isCOD ? Colors.orange[900] : Colors.green[900], borderRadius: BorderRadius.circular(12)),
                                  child: Text(isCOD ? 'COD' : 'PREPAID', style: TextStyle(color: isCOD ? Colors.orange[300] : Colors.green[300], fontSize: 11, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.storefront, color: Colors.grey, size: 16),
                                const SizedBox(width: 6),
                                Text(storeName, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                              ],
                            ),
                            if (orderDate.isNotEmpty)
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today, color: Colors.grey, size: 14),
                                  const SizedBox(width: 6),
                                  Text(orderDate.toString().substring(0, 10), style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                ],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('👤 Customer Details', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            _buildInfoRow('Name', customerName),
                            _buildInfoRow('Phone', customerPhone),
                            _buildInfoRow('Address', customerAddress),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text('🛍️ Order Items', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.orange[900], borderRadius: BorderRadius.circular(12)),
                                  child: Text('$itemCount items', style: TextStyle(color: Colors.orange[300], fontSize: 11, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (items.isEmpty)
                              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No items available', style: TextStyle(color: Colors.grey)))
                            else
                              ...items.map((item) => _buildItemRow(item)),
                            Divider(color: Colors.grey[800]),
                            _buildTotalRow('Subtotal', _formatCurrency(subtotal)),
                            if (double.tryParse(discount.replaceAll('₹', '')) != null && double.parse(discount.replaceAll('₹', '')) > 0)
                              _buildTotalRow('Discount', '-$_formatCurrency(discount)', isDiscount: true),
                            if (double.tryParse(deliveryFee.replaceAll('₹', '')) != null && double.parse(deliveryFee.replaceAll('₹', '')) > 0)
                              _buildTotalRow('Delivery Fee', _formatCurrency(deliveryFee)),
                            Divider(color: Colors.grey[800]),
                            _buildTotalRow('Grand Total', _formatCurrency(grandTotal), isGrand: true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isAccepting ? null : _handleAccept,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700], shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), elevation: 0),
                  child: _isAccepting
                      ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                      : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.check_circle, color: Colors.white, size: 24),
                    SizedBox(width: 10),
                    Text('ACCEPT ORDER', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              if (!_showReasonDropdown)
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: OutlinedButton(
                    onPressed: _isAccepting ? null : () { if (mounted) setState(() { _showReasonDropdown = true; }); },
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                    child: const Text('REJECT ORDER', style: TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                ),
              if (_showReasonDropdown) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(8)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedRejectReason,
                      hint: const Text('Select reason to reject', style: TextStyle(color: Colors.grey)),
                      isExpanded: true,
                      dropdownColor: Colors.grey[900],
                      style: const TextStyle(color: Colors.white),
                      items: _rejectReasons.map((reason) { return DropdownMenuItem(value: reason, child: Text(reason)); }).toList(),
                      onChanged: (value) { if (mounted) setState(() { _selectedRejectReason = value; }); },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () { if (mounted) setState(() { _showReasonDropdown = false; _selectedRejectReason = null; }); },
                        style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.grey), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(vertical: 10)),
                        child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _selectedRejectReason == null ? null : _handleReject,
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(vertical: 10)),
                        child: const Text('Confirm Reject', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              if (_remainingSeconds < 30)
                Text('⏰ Auto-reject in $_timeRemaining', style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 60, child: Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12))),
          const SizedBox(width: 8),
          Expanded(child: Text(value.isNotEmpty ? value : 'N/A', style: const TextStyle(color: Colors.white, fontSize: 12), overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _buildItemRow(Map<String, dynamic> item) {
    final name = item['name'] ?? item['product_name'] ?? item['item_name'] ?? 'Item';
    final quantity = int.tryParse(item['quantity']?.toString() ?? '1') ?? 1;
    final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0;
    final total = price * quantity;
    final image = item['image'] ?? item['product_image'] ?? item['item_image'] ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(6)),
            child: image.isNotEmpty
                ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported, color: Colors.grey, size: 20)))
                : const Icon(Icons.shopping_bag, color: Colors.grey, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis, maxLines: 1),
                Text('Qty: $quantity × ₹${price.toStringAsFixed(2)}', style: TextStyle(color: Colors.grey[400], fontSize: 11)),
              ],
            ),
          ),
          Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildTotalRow(String label, String value, {bool isDiscount = false, bool isGrand = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: isGrand ? Colors.white : Colors.grey, fontSize: isGrand ? 15 : 13, fontWeight: isGrand ? FontWeight.bold : FontWeight.normal)),
          Text(value, style: TextStyle(color: isDiscount ? Colors.green : (isGrand ? Colors.orange : Colors.white), fontSize: isGrand ? 16 : 13, fontWeight: isGrand ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}