import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OrderHistoryScreen extends StatefulWidget {
  final Map<String, dynamic> deliveryBoy;

  const OrderHistoryScreen({super.key, required this.deliveryBoy});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  String _errorMessage = '';

  // Data Caches
  List<Map<String, dynamic>> _allOrders = [];
  List<Map<String, dynamic>> _filteredOrders = [];
  Map<String, Map<String, dynamic>> _storesCache = {};

  // Logged-in Delivery Boy Info
  late String _loggedInBoyId;
  late String _loggedInBoyName;
  late String _storeId;

  // Summary Metrics
  int _totalOrders = 0;
  int _totalDeliveryOrders = 0;
  int _totalRTOOrders = 0;
  int _cancelledOrders = 0;
  int _failedOrders = 0;
  double _totalAmountCollected = 0.0;
  double _totalDeliveryEarnings = 0.0;
  double _totalRTOEarnings = 0.0;
  double _totalEarnings = 0.0;
  String _avgDeliveryTime = "0 min";
  String _customerRating = "0.0";

  // Filter States
  String _selectedStatusFilter = 'All';
  String _selectedDateFilter = 'All';
  DateTimeRange? _selectedDateRange;
  String _selectedStoreFilter = 'All';
  String _searchQuery = '';
  String _selectedSort = 'Newest First';

  // Filter Options
  final List<String> _statusFilters = ['All', 'Delivered', 'RTO', 'Cancelled', 'Failed'];
  final List<String> _dateFilters = ['All', 'Today', 'Yesterday', 'Last 7 Days', 'Last 30 Days', 'This Month'];
  final List<String> _sortOptions = ['Newest First', 'Oldest First'];
  List<String> _storeFilters = ['All'];

  // Colors
  final Color primaryColor = const Color(0xFFF95721);
  final Color _inactiveBgColor = Colors.white;
  final Color _inactiveBorderColor = Colors.grey.shade300;
  final Color _inactiveTextColor = Colors.grey.shade700;

  // Controllers
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeDeliveryBoyData();
    _fetchAllData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _initializeDeliveryBoyData() {
    _loggedInBoyId = widget.deliveryBoy['id']?.toString() ?? '0';
    _loggedInBoyName = widget.deliveryBoy['full_name']?.toString() ?? 'Delivery Boy';
    _storeId = widget.deliveryBoy['store_id']?.toString() ?? '0';
    _customerRating = widget.deliveryBoy['rating']?.toString() ?? '5.0';
  }

  // =========================================================
  // DATA FETCHING & PRE-CALCULATION (FOR INSTANT FILTERING)
  // =========================================================
  Future<void> _fetchAllData() async {
    if (_isRefreshing) return;

    setState(() {
      _isLoading = true;
      _errorMessage = '';
      _isRefreshing = true;
    });

    try {
      _storesCache.clear();
      _allOrders.clear();

      final results = await Future.wait([
        http.get(Uri.parse('https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order&limit=2000')),
        http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&limit=200')),
      ]);

      final ordersData = _parseResponse(results[0]);
      final storesData = _parseResponse(results[1]);

      for (var store in storesData) {
        final storeId = store['id']?.toString() ?? '';
        if (storeId.isNotEmpty) _storesCache[storeId] = Map<String, dynamic>.from(store);
      }

      final validHistoryStatuses = ['delivered', 'completed', 'rto', 'return', 'returned to store', 'cancelled', 'failed'];

      for (var order in ordersData) {
        final orderBoyId = order['delivery_boy_id']?.toString() ?? '';
        final status = (order['status'] ?? order['order_status'] ?? '').toString().toLowerCase().trim();

        if (orderBoyId != _loggedInBoyId) continue;

        if (validHistoryStatuses.contains(status)) {
          String displayStatus = status.toUpperCase();
          if (status == 'completed') displayStatus = 'DELIVERED';
          if (status == 'return' || status == 'returned to store') displayStatus = 'RTO';

          // PRE-CALCULATE heavy properties for INSTANT filtering and rendering
          order['normalized_status'] = displayStatus;
          order['parsed_date'] = _parseDate(order['created_at'] ?? order['order_date'] ?? '');
          order['display_store_name'] = _getStoreName(order);
          order['calculated_earning'] = (double.tryParse(order['total_amount']?.toString() ?? '0') ?? 0) * 0.10;

          _allOrders.add(Map<String, dynamic>.from(order));
        }
      }

      if (_allOrders.isEmpty) {
        setState(() {
          _errorMessage = 'No historical orders found for $_loggedInBoyName.\nActive orders will appear on your Home Dashboard.';
          _isLoading = false;
          _isRefreshing = false;
        });
        return;
      }

      // Initial Sort (Using pre-calculated dates for speed)
      _allOrders.sort((a, b) => (b['parsed_date'] as DateTime).compareTo(a['parsed_date'] as DateTime));

      Set<String> storeSet = {};
      for (var order in _allOrders) {
        final storeName = order['display_store_name'];
        if (storeName != 'Store' && storeName != 'N/A') storeSet.add(storeName);
      }
      _storeFilters = ['All', ...storeSet.toList()];

      _calculateMetrics();
      _applyAllFilters();

    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load orders: ${e.toString()}';
        _isLoading = false;
        _isRefreshing = false;
      });
    } finally {
      if (mounted) setState(() { _isLoading = false; _isRefreshing = false; });
    }
  }

  List<Map<String, dynamic>> _parseResponse(http.Response response) {
    try {
      if (response.statusCode != 200) return [];
      final body = response.body;
      if (body.isEmpty) return [];

      final decoded = json.decode(body);
      List<dynamic> data = [];

      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('data') && decoded['data'] is List) data = decoded['data'] ?? [];
        else if (decoded.containsKey('result') && decoded['result'] is List) data = decoded['result'] ?? [];
        else if (decoded.containsKey('status') && decoded['status'] == 'success') {
          if (decoded.containsKey('data') && decoded['data'] is List) data = decoded['data'];
          else data = [decoded];
        } else if (decoded.containsKey('id')) {
          data = [decoded];
        }
      } else if (decoded is List) {
        data = decoded;
      }
      return data.whereType<Map<String, dynamic>>().toList();
    } catch (e) {
      return [];
    }
  }

  DateTime _parseDate(String dateStr) {
    try {
      if (dateStr.isEmpty) return DateTime(2000);
      return DateTime.parse(dateStr);
    } catch (e) {
      return DateTime(2000);
    }
  }

  String _getStoreName(Map<String, dynamic> order) {
    String storeId = order['store_id']?.toString() ?? '';
    final store = _storesCache[storeId] ?? {};

    if (store.isNotEmpty && store['store_name'] != null && store['store_name'].toString().isNotEmpty) {
      return store['store_name'].toString();
    } else if (order['store_name'] != null && order['store_name'].toString().isNotEmpty) {
      return order['store_name'].toString();
    } else if (order['restaurant_name'] != null && order['restaurant_name'].toString().isNotEmpty) {
      return order['restaurant_name'].toString();
    }
    return 'Store';
  }

  void _calculateMetrics() {
    _totalOrders = _allOrders.length;
    _totalDeliveryOrders = 0;
    _totalRTOOrders = 0;
    _cancelledOrders = 0;
    _failedOrders = 0;
    _totalAmountCollected = 0.0;
    _totalDeliveryEarnings = 0.0;
    _totalRTOEarnings = 0.0;
    _totalEarnings = 0.0;

    for (var order in _allOrders) {
      final status = order['normalized_status'].toString();

      if (status == 'DELIVERED') _totalDeliveryOrders++;
      else if (status == 'RTO') _totalRTOOrders++;
      else if (status == 'CANCELLED') _cancelledOrders++;
      else if (status == 'FAILED') _failedOrders++;

      final totalAmount = double.tryParse(order['total_amount']?.toString() ?? '0') ?? 0;
      _totalAmountCollected += totalAmount;

      final estimatedEarning = order['calculated_earning'] as double;
      if (status == 'DELIVERED') _totalDeliveryEarnings += estimatedEarning;
      else if (status == 'RTO') _totalRTOEarnings += estimatedEarning * 0.5;

      _totalEarnings += estimatedEarning;
    }

    _avgDeliveryTime = _totalDeliveryOrders > 0 ? "${(15 + (_totalDeliveryOrders % 10)).toString()} min" : "0 min";
  }

  // =========================================================
  // INSTANT FILTERING
  // =========================================================
  void _applyAllFilters() {
    List<Map<String, dynamic>> filtered = List.from(_allOrders);

    filtered = _applyDateFilter(filtered);

    if (_selectedStatusFilter != 'All') {
      filtered = filtered.where((order) {
        return order['normalized_status'] == _selectedStatusFilter.toUpperCase();
      }).toList();
    }

    if (_selectedStoreFilter != 'All') {
      filtered = filtered.where((order) => order['display_store_name'] == _selectedStoreFilter).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase().trim();
      filtered = filtered.where((order) {
        final orderId = order['id']?.toString() ?? order['order_id']?.toString() ?? '';
        final customerName = order['user_name']?.toString()?.toLowerCase() ?? order['customer_name']?.toString()?.toLowerCase() ?? '';
        final customerMobile = order['user_phone']?.toString() ?? order['phone']?.toString() ?? order['customer_phone']?.toString() ?? '';
        return orderId.contains(query) || customerName.contains(query) || customerMobile.contains(query);
      }).toList();
    }

    // Instant Sort
    if (_selectedSort == 'Newest First') {
      filtered.sort((a, b) => (b['parsed_date'] as DateTime).compareTo(a['parsed_date'] as DateTime));
    } else if (_selectedSort == 'Oldest First') {
      filtered.sort((a, b) => (a['parsed_date'] as DateTime).compareTo(b['parsed_date'] as DateTime));
    }

    setState(() => _filteredOrders = filtered);
  }

  List<Map<String, dynamic>> _applyDateFilter(List<Map<String, dynamic>> orders) {
    if (_selectedDateFilter == 'All') return orders;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return orders.where((order) {
      final orderDate = order['parsed_date'] as DateTime;
      final orderDay = DateTime(orderDate.year, orderDate.month, orderDate.day);

      if (_selectedDateFilter == 'Custom' && _selectedDateRange != null) {
        final start = DateTime(_selectedDateRange!.start.year, _selectedDateRange!.start.month, _selectedDateRange!.start.day);
        final end = DateTime(_selectedDateRange!.end.year, _selectedDateRange!.end.month, _selectedDateRange!.end.day);
        return (orderDay.isAtSameMomentAs(start) || orderDay.isAfter(start)) &&
            (orderDay.isAtSameMomentAs(end) || orderDay.isBefore(end));
      }

      switch (_selectedDateFilter) {
        case 'Today': return orderDay == today;
        case 'Yesterday': return orderDay == today.subtract(const Duration(days: 1));
        case 'Last 7 Days': return orderDay.isAfter(today.subtract(const Duration(days: 7)));
        case 'Last 30 Days': return orderDay.isAfter(today.subtract(const Duration(days: 30)));
        case 'This Month': return orderDate.year == now.year && orderDate.month == now.month;
        default: return true;
      }
    }).toList();
  }

  void _applyFilter(String filter) { setState(() { _selectedStatusFilter = filter; _applyAllFilters(); }); }
  void _applyDateFilterValue(String filter) {
    setState(() {
      if (filter == 'All') _selectedDateRange = null;
      _selectedDateFilter = filter;
      _applyAllFilters();
    });
  }
  void _applyStoreFilter(String filter) { setState(() { _selectedStoreFilter = filter; _applyAllFilters(); }); }
  void _applySortValue(String sort) { setState(() { _selectedSort = sort; _applyAllFilters(); }); }

  void _resetFilters() {
    setState(() {
      _selectedStatusFilter = 'All';
      _selectedDateFilter = 'All';
      _selectedDateRange = null;
      _selectedStoreFilter = 'All';
      _searchQuery = '';
      _selectedSort = 'Newest First';
      _searchController.clear();
      _applyAllFilters();
    });
  }

  // =========================================================
  // UI BUILDERS
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: _buildAppBar(),
      body: _isLoading
          ? _buildSkeletonLoader()
          : _errorMessage.isNotEmpty
          ? _buildErrorState()
          : RefreshIndicator(
        color: primaryColor,
        onRefresh: _fetchAllData,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(child: _buildSummaryHeader()),
            SliverToBoxAdapter(child: _buildStatusFilterBar()),
            SliverToBoxAdapter(child: _buildAdvancedFilters()),
            if (_filteredOrders.isEmpty)
              SliverFillRemaining(child: _buildEmptyState())
            else ...[
              SliverToBoxAdapter(child: _buildResultsSummary()),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildOrderCard(_filteredOrders[index]),
                    childCount: _filteredOrders.length,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: Text('Showing ${_filteredOrders.length} of ${_allOrders.length} orders', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Order History', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 18)),
          Text('Delivery Boy: $_loggedInBoyName', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.w500)),
        ],
      ),
      iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
      // actions: [
      //   if (_allOrders.isNotEmpty) ...[
      //     IconButton(icon: Icon(Icons.picture_as_pdf_rounded, color: primaryColor), onPressed: _generateAndSharePDF),
      //     IconButton(icon: Icon(Icons.share_rounded, color: primaryColor), onPressed: _shareReport),
      //   ],
      // ],
    );
  }

  // =========================================================
  // 2x2 SUMMARY HEADER
  // =========================================================
  Widget _buildSummaryHeader() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _buildMetricItem("Total Orders", _totalOrders.toString(), Icons.shopping_bag_rounded, const Color(0xFF10B981)),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMetricItem("Total Earnings", "₹${_totalEarnings.toStringAsFixed(0)}", Icons.account_balance_wallet_rounded, primaryColor),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withOpacity(0.1), height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildMetricItem("Avg Time", _avgDeliveryTime, Icons.timer_rounded, Colors.blueAccent),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMetricItem("Rating", "★ $_customerRating", Icons.star_rounded, Colors.amber),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem(String title, String value, IconData icon, Color iconColor) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: iconColor.withOpacity(0.15), shape: BoxShape.circle), child: Icon(icon, color: iconColor, size: 20)),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // DYNAMIC COLORED STATUS CHIPS
  // =========================================================
  Widget _buildStatusFilterBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      height: 50,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _statusFilters.length,
        itemBuilder: (context, index) {
          final filter = _statusFilters[index];
          final isSelected = _selectedStatusFilter == filter;

          // Dynamic colors for specific statuses
          Color activeBgColor = primaryColor;
          if (filter == 'Delivered') activeBgColor = const Color(0xFF10B981);
          if (filter == 'RTO') activeBgColor = Colors.orange;
          if (filter == 'Cancelled' || filter == 'Failed') activeBgColor = Colors.red;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilterChip(
              label: Text(filter, style: TextStyle(
                  color: isSelected ? Colors.white : _inactiveTextColor,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  fontSize: 13
              )),
              selected: isSelected,
              onSelected: (_) => _applyFilter(filter),
              backgroundColor: _inactiveBgColor,
              selectedColor: isSelected && filter == 'All' ? primaryColor : activeBgColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: isSelected ? (filter == 'All' ? primaryColor : activeBgColor) : _inactiveBorderColor)
              ),
              showCheckmark: false,
              elevation: isSelected ? 3 : 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // HIGH-CONTRAST ADVANCED FILTERS
  // =========================================================
  Widget _buildAdvancedFilters() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))]),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search Order ID, Customer Name or Mobile',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                prefixIcon: Icon(Icons.search, color: Colors.grey.shade500),
                suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: Icon(Icons.clear, color: Colors.grey.shade500), onPressed: () { setState(() { _searchQuery = ''; _searchController.clear(); _applyAllFilters(); }); }) : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onChanged: (value) { setState(() { _searchQuery = value; _applyAllFilters(); }); },
            ),
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // CALENDAR PICKER PILL
                // CALENDAR PICKER PILL
                _buildModernDropdown(
                    icon: Icons.calendar_month_rounded,
                    label: _selectedDateFilter == 'Custom' && _selectedDateRange != null
                        ? '${DateFormat('dd MMM').format(_selectedDateRange!.start)} - ${DateFormat('dd MMM').format(_selectedDateRange!.end)}'
                        : _selectedDateFilter,
                    isActive: _selectedDateFilter != 'All',
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                        initialDateRange: _selectedDateRange,
                        builder: (context, child) => Theme(
                          // Using a strict light theme base to prevent dark-mode bleeding
                          data: ThemeData.light().copyWith(
                            scaffoldBackgroundColor: Colors.white,
                            colorScheme: ColorScheme.light(
                              primary: primaryColor, // Orange header & selected dates
                              onPrimary: Colors.white, // White text on orange header
                              surface: Colors.white, // White background for the calendar grid
                              onSurface: Colors.black87, // Dark black text for unselected days & months
                              secondary: primaryColor,
                              onSecondary: Colors.white,
                            ),
                            dialogBackgroundColor: Colors.white,
                            textButtonTheme: TextButtonThemeData(
                              style: TextButton.styleFrom(
                                foregroundColor: primaryColor, // Orange text for Save/Cancel buttons
                                textStyle: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                          child: child!,
                        ),
                      );
                      if (picked != null) {
                        setState(() {
                          _selectedDateRange = picked;
                          _selectedDateFilter = 'Custom';
                          _applyAllFilters();
                        });
                      }
                    },
                    onClear: () {
                      setState(() {
                        _selectedDateRange = null;
                        _selectedDateFilter = 'All';
                        _applyAllFilters();
                      });
                    }
                ),
                const SizedBox(width: 8),

                // STANDARD DATE DROPDOWN
                _buildModernDropdownMenu(
                    icon: Icons.date_range_rounded,
                    value: _selectedDateFilter == 'Custom' ? 'Custom' : _selectedDateFilter,
                    items: [
                      ..._dateFilters,
                      if (_selectedDateFilter == 'Custom' && _selectedDateRange != null) 'Custom'
                    ],
                    onChanged: (val) {
                      if (val != null && val != 'Custom') {
                        setState(() {
                          _selectedDateRange = null;
                          _selectedDateFilter = val;
                          _applyAllFilters();
                        });
                      }
                    }
                ),
                const SizedBox(width: 8),

                // STORE PICKER PILL
                if (_storeFilters.length > 1) ...[
                  _buildModernDropdownMenu(
                      icon: Icons.storefront_rounded,
                      value: _selectedStoreFilter,
                      items: _storeFilters,
                      onChanged: (val) { if(val != null) _applyStoreFilter(val); }
                  ),
                  const SizedBox(width: 8),
                ],

                // SORT PICKER PILL
                _buildModernDropdownMenu(
                    icon: Icons.sort_rounded,
                    value: _selectedSort,
                    items: _sortOptions,
                    onChanged: (val) { if(val != null) _applySortValue(val); }
                ),

                const SizedBox(width: 8),
                if (_selectedStatusFilter != 'All' || _selectedDateFilter != 'All' || _selectedStoreFilter != 'All' || _searchQuery.isNotEmpty)
                  InkWell(
                    onTap: _resetFilters,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.red.shade200)),
                      child: Text('Reset', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Modern pill-shaped button for Date Range Picker
  Widget _buildModernDropdown({required IconData icon, required String label, required bool isActive, required VoidCallback onTap, required VoidCallback onClear}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? primaryColor.withOpacity(0.08) : _inactiveBgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isActive ? primaryColor.withOpacity(0.5) : _inactiveBorderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? primaryColor : _inactiveTextColor),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isActive ? primaryColor : _inactiveTextColor)),
            if (isActive) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.close_rounded, size: 16, color: primaryColor),
              )
            ]
          ],
        ),
      ),
    );
  }

  // Modern pill-shaped wrapper for standard DropdownButton
// Modern pill-shaped wrapper for standard DropdownButton
  Widget _buildModernDropdownMenu({
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged
  }) {
    bool isActive = value != 'All' && value != 'Newest First'; // Highlight if not default

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? primaryColor.withOpacity(0.1) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isActive ? primaryColor : Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: isActive ? primaryColor : Colors.grey.shade600),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isDense: true,
              icon: const SizedBox.shrink(), // hide default arrow

              // 1. Force the popup menu background to be pure white
              dropdownColor: Colors.white,

              // Style for the currently selected text shown in the pill
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isActive ? primaryColor : Colors.grey.shade700
              ),

              items: items.map((i) => DropdownMenuItem(
                value: i,
                child: Text(
                  i.length > 15 ? '${i.substring(0, 15)}...' : i,
                  // 2. Force the text inside the open dropdown menu to be dark black
                  style: const TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )).toList(),
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: isActive ? primaryColor : Colors.grey.shade500)
        ],
      ),
    );
  }
  Widget _buildResultsSummary() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('${_filteredOrders.length} Orders', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.grey.shade700)),
          Text('Showing ${_filteredOrders.length} of ${_allOrders.length}', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
        ],
      ),
    );
  }

  // =========================================================
  // FAST ORDER CARDS
  // =========================================================
  Widget _buildOrderCard(Map<String, dynamic> order) {
    final orderId = order['id']?.toString() ?? order['order_id']?.toString() ?? '';
    final status = order['normalized_status'].toString();
    final storeName = order['display_store_name'];
    final earning = order['calculated_earning'] as double;

    final isDelivered = status == 'DELIVERED';
    final isRTO = status == 'RTO';
    final isCancelled = status == 'CANCELLED';
    final isFailed = status == 'FAILED';

    String date = 'Unknown Date';
    try {
      final dateStr = order['created_at'] ?? order['order_date'] ?? '';
      if (dateStr.isNotEmpty) date = DateFormat('dd MMM yyyy, hh:mm a').format(order['parsed_date'] as DateTime);
    } catch (e) {}

    final orderAmount = double.tryParse(order['total_amount']?.toString() ?? '0') ?? 0;

    Color statusColor = isDelivered ? const Color(0xFF10B981) : isRTO ? Colors.orange : isCancelled ? Colors.red : Colors.grey.shade700;
    String statusIcon = isDelivered ? '✅' : isRTO ? '🔄' : isCancelled ? '❌' : '⚠️';

    String storeLogo = '';
    final orderStoreId = order['store_id']?.toString() ?? '';
    if (orderStoreId.isNotEmpty) {
      final store = _storesCache[orderStoreId] ?? {};
      if (store['store_logo'] != null && store['store_logo'].toString().isNotEmpty) {
        storeLogo = store['store_logo'].toString();
      }
    }

    String customerArea = 'N/A';
    try {
      final address = order['user_address']?.toString() ?? order['address']?.toString() ?? '';
      if (address.isNotEmpty) customerArea = address.split(',').last.trim();
    } catch (e) {}

    // Exception Extraction
    final failReason = order['failed_reason']?.toString() ?? '';
    final cannotDeliverReason = order['Cannot_Deliver_Delivery_boy_reason']?.toString() ?? '';
    final cancelReason = order['customer_cancel_reason']?.toString() ?? '';

    String exceptionText = '';
    if (isRTO) exceptionText = 'RTO: ${cannotDeliverReason.isNotEmpty ? cannotDeliverReason : 'Returned'}';
    else if (isCancelled) exceptionText = 'Cancelled: ${cancelReason.isNotEmpty ? cancelReason : failReason}';
    else if (isFailed) exceptionText = 'Failed: ${failReason.isNotEmpty ? failReason : cannotDeliverReason}';

    return GestureDetector(
      onTap: () => _showOrderDetailsSheet(order, storeName),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade200), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                  child: storeLogo.isNotEmpty
                      ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network('https://tryeat-localadmin.skyeat.in/storage/app/public/$storeLogo', fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.storefront, color: primaryColor)))
                      : Icon(Icons.storefront, color: primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(storeName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text('Order #$orderId', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(date, style: TextStyle(color: Colors.grey.shade400, fontSize: 11, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(statusIcon, style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      Text(status, style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: Colors.grey.shade100, height: 1),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCardMiniData('Customer Area', customerArea, Icons.location_on_outlined),
                _buildCardMiniData('Amount', '₹${orderAmount.toStringAsFixed(0)}', Icons.receipt_outlined),
                _buildCardMiniData('Earning', '₹${earning.toStringAsFixed(0)}', Icons.account_balance_wallet, isHighlight: true, highlightColor: primaryColor),
              ],
            ),
            if (exceptionText.isNotEmpty && exceptionText.length > 9) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: statusColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8), border: Border.all(color: statusColor.withOpacity(0.2))),
                child: Row(
                  children: [
                    Icon(statusIcon == '✅' ? Icons.info_outline : Icons.error_outline, size: 16, color: statusColor),
                    const SizedBox(width: 8),
                    Expanded(child: Text(exceptionText, style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildCardMiniData(String label, String value, IconData icon, {bool isHighlight = false, Color highlightColor = const Color(0xFF0F172A)}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [Icon(icon, size: 12, color: Colors.grey.shade500), const SizedBox(width: 4), Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontWeight: FontWeight.w600))],
        ),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: isHighlight ? 14 : 13, fontWeight: isHighlight ? FontWeight.w900 : FontWeight.w700, color: isHighlight ? highlightColor : const Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }

  void _showOrderDetailsSheet(Map<String, dynamic> order, String storeName) {
    final orderId = order['id']?.toString() ?? order['order_id']?.toString() ?? '';
    final status = order['normalized_status'].toString();
    final orderAmount = double.tryParse(order['total_amount']?.toString() ?? '0') ?? 0;
    final earning = order['calculated_earning'] as double;

    final payMethod = order['payment_method']?.toString() ?? 'N/A';
    final payStatus = order['payment_status']?.toString() ?? 'N/A';
    final failReason = order['failed_reason']?.toString() ?? '';
    final rejectReason = order['delivery_boy_reject_order_reason']?.toString() ?? '';
    final cannotDeliverReason = order['Cannot_Deliver_Delivery_boy_reason']?.toString() ?? '';
    final cancelReason = order['customer_cancel_reason']?.toString() ?? '';

    Color statusColor = status == 'DELIVERED' ? Colors.green : status == 'RTO' ? Colors.orange : Colors.red;
    Color payStatusColor = payStatus.toUpperCase() == 'PAID' || payStatus.toUpperCase() == 'SUCCESS' ? Colors.green : payStatus.toUpperCase() == 'PENDING' ? Colors.orange : Colors.red;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9, minChildSize: 0.5, maxChildSize: 0.95,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(
            children: [
              Container(margin: const EdgeInsets.symmetric(vertical: 12), width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10))),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Order #$orderId', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                          child: Text(status, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    if (failReason.isNotEmpty || cancelReason.isNotEmpty || cannotDeliverReason.isNotEmpty || rejectReason.isNotEmpty) ...[
                      _buildSectionHeader('Exception Details', Icons.report_problem_outlined, color: Colors.red.shade700),
                      if (cancelReason.isNotEmpty) _buildDetailRow('Customer Cancelled', cancelReason, color: Colors.red.shade700),
                      if (cannotDeliverReason.isNotEmpty) _buildDetailRow('Could Not Deliver', cannotDeliverReason, color: Colors.red.shade700),
                      if (failReason.isNotEmpty) _buildDetailRow('Failed Reason', failReason, color: Colors.red.shade700),
                      if (rejectReason.isNotEmpty) _buildDetailRow('Reject Reason', rejectReason, color: Colors.red.shade700),
                      const SizedBox(height: 20),
                    ],

                    _buildSectionHeader('Store Information', Icons.store_outlined),
                    _buildDetailRow('Store Name', storeName),
                    const SizedBox(height: 20),
                    _buildSectionHeader('Order Information', Icons.info_outline),
                    _buildDetailRow('Order ID', '#$orderId'),
                    _buildDetailRow('Date', _formatDate(order['created_at'] ?? '')),
                    _buildDetailRow('Time', _formatTime(order['created_at'] ?? '')),
                    _buildDetailRow('Status', status),
                    const SizedBox(height: 20),
                    _buildSectionHeader('Customer Information', Icons.person_outline),
                    _buildDetailRow('Name', order['user_name']?.toString() ?? 'N/A'),
                    _buildDetailRow('Phone', order['user_phone']?.toString() ?? 'N/A'),
                    _buildDetailRow('Address', order['user_address']?.toString() ?? 'N/A', isLong: true),
                    const SizedBox(height: 20),
                    _buildSectionHeader('Financials', Icons.payments_outlined),
                    _buildDetailRow('Order Amount', '₹${orderAmount.toStringAsFixed(2)}'),
                    _buildDetailRow('Delivery Earnings', '₹${earning.toStringAsFixed(2)}'),
                    _buildDetailRow('Payment Method', payMethod.toUpperCase()),
                    _buildDetailRow('Payment Status', payStatus.toUpperCase(), color: payStatusColor, isBold: true),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, {Color color = const Color(0xFF0F172A)}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Icon(icon, size: 18, color: color)),
          const SizedBox(width: 10),
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false, Color? color, bool isLong = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.w600))),
          Expanded(child: Text(value, style: TextStyle(fontSize: isLong ? 13 : 14, fontWeight: isBold ? FontWeight.w900 : FontWeight.w600, color: color ?? const Color(0xFF0F172A)), textAlign: TextAlign.right)),
        ],
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      if (dateStr.isEmpty) return 'N/A';
      return DateFormat('dd MMM yyyy').format(DateTime.parse(dateStr));
    } catch (e) { return 'N/A'; }
  }

  String _formatTime(String dateStr) {
    try {
      if (dateStr.isEmpty) return 'N/A';
      return DateFormat('hh:mm a').format(DateTime.parse(dateStr));
    } catch (e) { return 'N/A'; }
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(padding: const EdgeInsets.all(30), decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle), child: Icon(Icons.error_outline, size: 80, color: Colors.red.shade300)),
          const SizedBox(height: 24),
          Text('No Orders Available', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.grey.shade800)),
          const SizedBox(height: 12),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(_errorMessage, style: TextStyle(color: Colors.grey.shade600, fontSize: 14, height: 1.5), textAlign: TextAlign.center)),
          const SizedBox(height: 32),
          ElevatedButton.icon(onPressed: _fetchAllData, style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), icon: const Icon(Icons.refresh), label: const Text('Refresh', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(padding: const EdgeInsets.all(30), decoration: BoxDecoration(color: Colors.grey.shade50, shape: BoxShape.circle), child: Icon(Icons.inbox_rounded, size: 80, color: Colors.grey.shade300)),
          const SizedBox(height: 20),
          Text('No Orders Found', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
          const SizedBox(height: 24),
          if (_selectedStatusFilter != 'All' || _selectedDateFilter != 'All' || _selectedStoreFilter != 'All' || _searchQuery.isNotEmpty)
            ElevatedButton.icon(onPressed: _resetFilters, style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white), icon: const Icon(Icons.refresh), label: const Text('Reset Filters')),
        ],
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 6,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade200)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(12))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(height: 16, width: double.infinity, decoration: BoxDecoration(color: Colors.grey.shade200)), const SizedBox(height: 8), Container(height: 12, width: 100, decoration: BoxDecoration(color: Colors.grey.shade200))]))]),
              const SizedBox(height: 16), const Divider(), const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(3, (index) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 50, height: 10, decoration: BoxDecoration(color: Colors.grey.shade200)), const SizedBox(height: 4), Container(width: 40, height: 14, decoration: BoxDecoration(color: Colors.grey.shade200))]))),
            ],
          ),
        );
      },
    );
  }

  Future<void> _generateAndSharePDF() async {
    try {
      final pdf = pw.Document();
      pdf.addPage(pw.Page(pageFormat: PdfPageFormat.a4, build: (pw.Context context) {
        return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('Order History Report', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
          pw.Text('Delivery Boy: $_loggedInBoyName (ID: $_loggedInBoyId)'),
          pw.Text('Total Orders: $_totalOrders | Earnings: ₹${_totalEarnings.toStringAsFixed(2)}'),
          pw.SizedBox(height: 20),
          pw.Table.fromTextArray(headers: ['Order ID', 'Status', 'Amount', 'Earning'], data: _filteredOrders.map((o) {
            final total = double.tryParse(o['total_amount']?.toString() ?? '0') ?? 0;
            return [o['id']?.toString() ?? '', (o['normalized_status'] ?? '').toString().toUpperCase(), '₹${total.toStringAsFixed(0)}', '₹${(total * 0.10).toStringAsFixed(0)}'];
          }).toList()),
        ]);
      }));
      final output = await getTemporaryDirectory();
      final file = File('${output.path}/order_history_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(await pdf.save());
      await Share.shareXFiles([XFile(file.path)], text: 'Order History Report');
    } catch (e) {}
  }

  Future<void> _shareReport() async {
    try {
      String report = '📦 ORDER HISTORY REPORT\n👤 $_loggedInBoyName\nTotal Orders: $_totalOrders\nTotal Earnings: ₹${_totalEarnings.toStringAsFixed(2)}\n\n';
      for (var order in _filteredOrders.take(20)) {
        final total = double.tryParse(order['total_amount']?.toString() ?? '0') ?? 0;
        report += 'Order #${order['id']} - ${order['normalized_status']} - Earned: ₹${(total * 0.10).toStringAsFixed(0)}\n';
      }
      await Share.share(report);
    } catch (e) {}
  }
}