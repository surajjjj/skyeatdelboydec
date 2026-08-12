import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EarningsScreen extends StatefulWidget {
  final Map<String, dynamic> deliveryBoy;

  const EarningsScreen({super.key, required this.deliveryBoy});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  String _errorMessage = '';

  late String _loggedInBoyId;
  late String _loggedInBoyName;

  // Raw Data
  List<Map<String, dynamic>> _allTransactions = [];
  List<Map<String, dynamic>> _filteredTransactions = [];
  Map<String, String> _storesCache = {};

  // Aggregates
  double _todayEarnings = 0.0;
  int _todayDeliveries = 0;
  double _weekEarnings = 0.0;
  int _weekDeliveries = 0;
  double _monthEarnings = 0.0;
  int _monthDeliveries = 0;

  // Breakdowns
  double _deliveryTotal = 0.0;
  double _bonusTotal = 0.0;
  double _rtoTotal = 0.0;
  double _penaltyTotal = 0.0;
  double _grossEarnings = 0.0;

  // Payouts
  double _pendingAmount = 0.0;
  double _paidAmount = 0.0;
  Map<String, dynamic>? _lastPayout;

  // Store Breakdown
  Map<String, Map<String, dynamic>> _storeAggregates = {};

  // Filters
  String _selectedDateFilter = 'All';
  DateTimeRange? _selectedDateRange;
  String _selectedStoreFilter = 'All';
  String _selectedTypeFilter = 'All';
  String _searchQuery = '';

  final List<String> _dateFilters = ['All', 'Today', 'Yesterday', 'Last 7 Days', 'This Month'];
  final List<String> _typeFilters = ['All', 'Delivery', 'Bonus', 'RTO', 'Attempt', 'Penalty'];
  List<String> _storeFilters = ['All'];

  final TextEditingController _searchController = TextEditingController();

  final Color primaryColor = const Color(0xFFF95721);

  @override
  void initState() {
    super.initState();
    _loggedInBoyId = widget.deliveryBoy['id']?.toString() ?? '0';
    _loggedInBoyName = widget.deliveryBoy['full_name']?.toString() ?? 'Delivery Boy';
    _fetchData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =========================================================
  // DATA FETCHING & STRICT FILTERING
  // =========================================================

  Future<void> _fetchData() async {
    if (_isRefreshing) return;
    setState(() {
      _isLoading = true;
      _errorMessage = '';
      _isRefreshing = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final secureBoyId = widget.deliveryBoy['id']?.toString() ?? prefs.getString('delivery_boy_id') ?? '';

      if (secureBoyId.isEmpty || secureBoyId == '0') {
        setState(() => _errorMessage = 'Session expired. Please log in again.');
        return;
      }

      final results = await Future.wait([
        http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boy_earnings&limit=5000')),
        http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores&limit=200')),
      ]);

      final earningsData = _parseResponse(results[0]);
      final storesData = _parseResponse(results[1]);

      _storesCache.clear();
      for (var s in storesData) {
        final sid = s['id']?.toString() ?? '';
        if (sid.isNotEmpty) _storesCache[sid] = s['store_name']?.toString() ?? 'Unknown Store';
      }

      _allTransactions.clear();

      for (var earn in earningsData) {
        // =========================================================
        // STRICT FILTER: NEVER SHOW OTHER DELIVERY BOY'S EARNINGS
        // =========================================================
        final earnBoyId = earn['delivery_boy_id']?.toString() ?? '';
        if (earnBoyId != secureBoyId) continue;

        // Enrich with Store Name
        final sid = earn['store_id']?.toString() ?? '';
        earn['store_name'] = _storesCache[sid] ?? 'N/A';

        _allTransactions.add(Map<String, dynamic>.from(earn));
      }

      _allTransactions.sort((a, b) {
        final dA = _parseDate(a['transaction_date']?.toString() ?? a['created_at']?.toString() ?? '');
        final dB = _parseDate(b['transaction_date']?.toString() ?? b['created_at']?.toString() ?? '');
        return dB.compareTo(dA); // Newest First
      });

      _buildFilters();
      _calculateAggregates();
      _applyFilters();

    } catch (e) {
      setState(() => _errorMessage = 'Failed to load earnings: $e');
    } finally {
      if (mounted) setState(() { _isLoading = false; _isRefreshing = false; });
    }
  }

  List<Map<String, dynamic>> _parseResponse(http.Response response) {
    if (response.statusCode != 200) return [];
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic> && decoded['data'] is List) {
        return List<Map<String, dynamic>>.from(decoded['data']);
      } else if (decoded is List) {
        return List<Map<String, dynamic>>.from(decoded);
      }
    } catch (_) {}
    return [];
  }

  DateTime _parseDate(String dateStr) {
    try {
      return dateStr.isNotEmpty ? DateTime.parse(dateStr) : DateTime(2000);
    } catch (_) {
      return DateTime(2000);
    }
  }

  void _buildFilters() {
    Set<String> sNames = {};
    for (var t in _allTransactions) {
      if (t['store_name'] != 'N/A') sNames.add(t['store_name']);
    }
    _storeFilters = ['All', ...sNames.toList()];
  }

  // =========================================================
  // METRICS & AGGREGATIONS
  // =========================================================

  void _calculateAggregates() {
    _todayEarnings = 0; _todayDeliveries = 0;
    _weekEarnings = 0; _weekDeliveries = 0;
    _monthEarnings = 0; _monthDeliveries = 0;

    _deliveryTotal = 0; _bonusTotal = 0; _rtoTotal = 0; _penaltyTotal = 0; _grossEarnings = 0;
    _pendingAmount = 0; _paidAmount = 0;
    _lastPayout = null;
    _storeAggregates.clear();

    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    DateTime? latestPaidDate;

    for (var t in _allTransactions) {
      final amt = double.tryParse(t['amount']?.toString() ?? t['earning']?.toString() ?? '0') ?? 0.0;
      final type = t['earning_type']?.toString().toLowerCase() ?? 'delivery';
      final status = t['payment_status']?.toString().toLowerCase() ?? 'pending';
      final storeName = t['store_name']?.toString() ?? 'N/A';
      final date = _parseDate(t['transaction_date']?.toString() ?? t['created_at']?.toString() ?? '');

      bool isDelivery = type.contains('delivery');

      // Gross breakdown
      if (type.contains('penalty')) _penaltyTotal += amt;
      else if (type.contains('bonus')) _bonusTotal += amt;
      else if (type.contains('rto') || type.contains('attempt')) _rtoTotal += amt;
      else _deliveryTotal += amt;

      if (!type.contains('penalty')) _grossEarnings += amt; else _grossEarnings -= amt;

      // Payouts
      if (status == 'pending') _pendingAmount += amt;
      if (status == 'paid' || status == 'success') {
        _paidAmount += amt;
        if (latestPaidDate == null || date.isAfter(latestPaidDate)) {
          latestPaidDate = date;
          _lastPayout = t;
        }
      }

      // Time aggregates
      if (date.year == now.year && date.month == now.month && date.day == now.day) {
        _todayEarnings += (type.contains('penalty') ? -amt : amt);
        if (isDelivery) _todayDeliveries++;
      }
      if (date.isAfter(startOfWeek.subtract(const Duration(days: 1)))) {
        _weekEarnings += (type.contains('penalty') ? -amt : amt);
        if (isDelivery) _weekDeliveries++;
      }
      if (date.year == now.year && date.month == now.month) {
        _monthEarnings += (type.contains('penalty') ? -amt : amt);
        if (isDelivery) _monthDeliveries++;
      }

      // Store Breakdown
      if (!_storeAggregates.containsKey(storeName)) {
        _storeAggregates[storeName] = {'earnings': 0.0, 'deliveries': 0};
      }
      _storeAggregates[storeName]!['earnings'] += (type.contains('penalty') ? -amt : amt);
      if (isDelivery) _storeAggregates[storeName]!['deliveries'] += 1;
    }
  }

  void _applyFilters() {
    List<Map<String, dynamic>> filtered = List.from(_allTransactions);

    // 1. Search Filter
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where((t) =>
      (t['order_id']?.toString().toLowerCase().contains(q) ?? false) ||
          (t['store_name']?.toString().toLowerCase().contains(q) ?? false)
      ).toList();
    }

    // 2. Type Filter
    if (_selectedTypeFilter != 'All') {
      filtered = filtered.where((t) => (t['earning_type']?.toString().toLowerCase() ?? '') == _selectedTypeFilter.toLowerCase()).toList();
    }

    // 3. Store Filter
    if (_selectedStoreFilter != 'All') {
      filtered = filtered.where((t) => t['store_name'] == _selectedStoreFilter).toList();
    }

    // 4. Date Filter
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    filtered = filtered.where((t) {
      final date = _parseDate(t['transaction_date']?.toString() ?? t['created_at']?.toString() ?? '');
      final day = DateTime(date.year, date.month, date.day);

      if (_selectedDateFilter == 'Custom' && _selectedDateRange != null) {
        final start = DateTime(_selectedDateRange!.start.year, _selectedDateRange!.start.month, _selectedDateRange!.start.day);
        final end = DateTime(_selectedDateRange!.end.year, _selectedDateRange!.end.month, _selectedDateRange!.end.day);
        return (day.isAtSameMomentAs(start) || day.isAfter(start)) && (day.isAtSameMomentAs(end) || day.isBefore(end));
      }

      switch (_selectedDateFilter) {
        case 'Today': return day == today;
        case 'Yesterday': return day == today.subtract(const Duration(days: 1));
        case 'Last 7 Days': return day.isAfter(today.subtract(const Duration(days: 7)));
        case 'This Month': return day.year == now.year && day.month == now.month;
        default: return true;
      }
    }).toList();

    setState(() => _filteredTransactions = filtered);
  }

  void _resetFilters() {
    setState(() {
      _selectedDateFilter = 'All';
      _selectedDateRange = null;
      _selectedStoreFilter = 'All';
      _selectedTypeFilter = 'All';
      _searchQuery = '';
      _searchController.clear();
      _applyFilters();
    });
  }

  // =========================================================
  // UI BUILDERS
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9), // Light modern slate
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0.5,
        title: const Text('Earnings & Payouts', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 18)),
        iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
        actions: [
          if (_allTransactions.isNotEmpty)
            IconButton(icon: Icon(Icons.picture_as_pdf_rounded, color: primaryColor), onPressed: _downloadPDF),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFF95721)))
          : _errorMessage.isNotEmpty
          ? _buildEmptyState(_errorMessage)
          : _allTransactions.isEmpty
          ? _buildEmptyState('No Earnings Yet.\nComplete your first delivery to start earning.')
          : RefreshIndicator(
        color: primaryColor,
        onRefresh: _fetchData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTopCards(),
              const SizedBox(height: 24),
              _buildPayoutCard(),
              const SizedBox(height: 24),
              _buildBreakdownSection(),
              const SizedBox(height: 24),
              _buildStoreBreakdown(),
              const SizedBox(height: 24),
              _buildDetailedLogSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopCards() {
    return SizedBox(
      height: 140,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildSummaryCard("TODAY'S EARNINGS", _todayEarnings, _todayDeliveries, const [Color(0xFF0F172A), Color(0xFF1E293B)]),
          const SizedBox(width: 12),
          _buildSummaryCard("THIS WEEK", _weekEarnings, _weekDeliveries, const [Color(0xFF1D4ED8), Color(0xFF3B82F6)]),
          const SizedBox(width: 12),
          _buildSummaryCard("THIS MONTH", _monthEarnings, _monthDeliveries, const [Color(0xFF047857), Color(0xFF10B981)]),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(String title, double amount, int deliveries, List<Color> gradient) {
    return Container(
      width: 260,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: gradient.last.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
          const SizedBox(height: 8),
          Text('₹${amount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(20)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.delivery_dining_rounded, color: Colors.white, size: 14),
                const SizedBox(width: 6),
                Text('$deliveries Deliveries', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPayoutCard() {
    String lpDate = 'N/A';
    String lpBank = 'Bank Transfer';
    if (_lastPayout != null) {
      try {
        lpDate = DateFormat('dd MMM yyyy').format(DateTime.parse(_lastPayout!['transaction_date'] ?? ''));
      } catch (_) {}
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade200)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Payout Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 24),
                        const SizedBox(height: 8),
                        Text('₹${_paidAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                        const Text('Paid Amount', style: TextStyle(fontSize: 12, color: Color(0xFF047857), fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.pending_actions_rounded, color: Color(0xFFF59E0B), size: 24),
                        const SizedBox(height: 8),
                        Text('₹${_pendingAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFF59E0B))),
                        const Text('Pending Amount', style: TextStyle(fontSize: 12, color: Color(0xFFB45309), fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: Colors.grey.shade100),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Last Payout', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                    Text(lpDate, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Next Settlement', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                    const Text('Every Monday', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                  ],
                )
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade200)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Earning Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
            const SizedBox(height: 16),
            _buildBreakdownRow('Base Earnings', _deliveryTotal, isPositive: true),
            _buildBreakdownRow('Fast Delivery / Other Bonus', _bonusTotal, isPositive: true),
            _buildBreakdownRow('Attempted Delivery (RTO)', _rtoTotal, isPositive: true),
            _buildBreakdownRow('Penalty / Deduction', _penaltyTotal, isPositive: false),
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Gross Earnings', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                Text('₹${_grossEarnings.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(String label, double amt, {required bool isPositive}) {
    if (amt == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
          Text('${isPositive ? '+' : '-'} ₹${amt.toStringAsFixed(2)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isPositive ? Colors.green.shade700 : Colors.red.shade700)),
        ],
      ),
    );
  }

  Widget _buildStoreBreakdown() {
    if (_storeAggregates.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Per Store Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          ..._storeAggregates.entries.map((entry) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
              child: Row(
                children: [
                  Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: Icon(Icons.storefront, color: primaryColor, size: 20)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                        Text('${entry.value['deliveries']} Deliveries', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                      ],
                    ),
                  ),
                  Text('₹${entry.value['earnings'].toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF10B981))),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildDetailedLogSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Detailed Log', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          _buildFilterBar(),
          const SizedBox(height: 16),
          if (_filteredTransactions.isEmpty)
            Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('No transactions found', style: TextStyle(color: Colors.grey.shade500))))
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _filteredTransactions.length,
              itemBuilder: (context, index) {
                final t = _filteredTransactions[index];
                final amt = double.tryParse(t['amount']?.toString() ?? t['earning']?.toString() ?? '0') ?? 0.0;
                final type = t['earning_type']?.toString() ?? 'Delivery';
                final status = t['payment_status']?.toString().toUpperCase() ?? 'PENDING';
                final isPaid = status == 'PAID' || status == 'SUCCESS';
                final date = _formatDate(t['transaction_date']?.toString() ?? t['created_at']?.toString() ?? '');

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFF0F172A).withOpacity(0.05), shape: BoxShape.circle),
                        child: Icon(type.toLowerCase().contains('bonus') ? Icons.stars_rounded : Icons.receipt_long_rounded, color: const Color(0xFF0F172A), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t['order_id'] != null ? 'Order #${t['order_id']}' : type, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(t['store_name'] ?? 'N/A', style: TextStyle(fontSize: 11, color: Colors.grey.shade600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 4),
                            Text(date, style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('₹${amt.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF0F172A))),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: isPaid ? const Color(0xFF10B981).withOpacity(0.1) : Colors.amber.shade100, borderRadius: BorderRadius.circular(6)),
                            child: Text(status, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isPaid ? const Color(0xFF10B981) : Colors.amber.shade900)),
                          )
                        ],
                      )
                    ],
                  ),
                );
              },
            )
        ],
      ),
    );
  }

  // Modern Filter Bar directly borrowed from your robust implementation
  Widget _buildFilterBar() {
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search Order ID or Store',
              prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
              suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: Icon(Icons.clear, color: Colors.grey.shade400), onPressed: () { setState(() { _searchQuery = ''; _searchController.clear(); _applyFilters(); }); }) : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onChanged: (val) { setState(() { _searchQuery = val; _applyFilters(); }); },
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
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
                        data: ThemeData.light().copyWith(
                          colorScheme: ColorScheme.light(primary: primaryColor, onPrimary: Colors.white, surface: Colors.white, onSurface: Colors.black87),
                          textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: primaryColor)),
                        ),
                        child: child!,
                      ),
                    );
                    if (picked != null) {
                      setState(() { _selectedDateRange = picked; _selectedDateFilter = 'Custom'; _applyFilters(); });
                    }
                  },
                  onClear: () { setState(() { _selectedDateRange = null; _selectedDateFilter = 'All'; _applyFilters(); }); }
              ),
              const SizedBox(width: 8),
              _buildModernDropdownMenu(icon: Icons.date_range_rounded, value: _selectedDateFilter == 'Custom' ? 'Custom' : _selectedDateFilter, items: [..._dateFilters, if (_selectedDateFilter == 'Custom') 'Custom'], onChanged: (val) { if (val != null && val != 'Custom') { setState(() { _selectedDateRange = null; _selectedDateFilter = val; _applyFilters(); }); }}),
              const SizedBox(width: 8),
              _buildModernDropdownMenu(icon: Icons.filter_alt_rounded, value: _selectedTypeFilter, items: _typeFilters, onChanged: (val) { if(val != null) { setState(() { _selectedTypeFilter = val; _applyFilters(); }); } }),
              const SizedBox(width: 8),
              if (_storeFilters.length > 1) _buildModernDropdownMenu(icon: Icons.storefront_rounded, value: _selectedStoreFilter, items: _storeFilters, onChanged: (val) { if(val != null) { setState(() { _selectedStoreFilter = val; _applyFilters(); }); } }),
              if (_selectedDateFilter != 'All' || _selectedTypeFilter != 'All' || _selectedStoreFilter != 'All' || _searchQuery.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: InkWell(onTap: _resetFilters, borderRadius: BorderRadius.circular(20), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.red.shade200)), child: Text('Reset', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold, fontSize: 13)))),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModernDropdown({required IconData icon, required String label, required bool isActive, required VoidCallback onTap, required VoidCallback onClear}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: isActive ? primaryColor.withOpacity(0.1) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: isActive ? primaryColor : Colors.grey.shade300)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? primaryColor : Colors.grey.shade600),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isActive ? primaryColor : Colors.grey.shade700)),
            if (isActive) ...[const SizedBox(width: 4), GestureDetector(onTap: onClear, child: Icon(Icons.close_rounded, size: 16, color: primaryColor))]
          ],
        ),
      ),
    );
  }

  Widget _buildModernDropdownMenu({required IconData icon, required String value, required List<String> items, required ValueChanged<String?> onChanged}) {
    bool isActive = value != 'All';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: isActive ? primaryColor.withOpacity(0.1) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: isActive ? primaryColor : Colors.grey.shade300)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: isActive ? primaryColor : Colors.grey.shade600),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isDense: true,
              icon: const SizedBox.shrink(),
              dropdownColor: Colors.white,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isActive ? primaryColor : Colors.grey.shade700),
              items: items.map((i) => DropdownMenuItem(value: i, child: Text(i.length > 15 ? '${i.substring(0, 15)}...' : i, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600)))).toList(),
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: isActive ? primaryColor : Colors.grey.shade500)
        ],
      ),
    );
  }

  Widget _buildEmptyState(String msg) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.account_balance_wallet_outlined, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(msg, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _fetchData,
            style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
            icon: const Icon(Icons.refresh), label: const Text('Refresh'),
          )
        ],
      ),
    );
  }

  // =========================================================
  // PDF GENERATION
  // =========================================================

  String _formatDate(String dateStr) {
    try {
      if (dateStr.isEmpty) return 'N/A';
      return DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(dateStr));
    } catch (e) { return 'N/A'; }
  }

  Future<void> _downloadPDF() async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              pw.Header(level: 0, child: pw.Text('Earnings Report', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
              pw.Text('Partner: $_loggedInBoyName (ID: $_loggedInBoyId)'),
              pw.Text('Generated: ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())}'),
              pw.SizedBox(height: 20),

              pw.Header(level: 1, child: pw.Text('Summary')),
              pw.Text('Gross Earnings: Rs. ${_grossEarnings.toStringAsFixed(2)}'),
              pw.Text('Pending Payout: Rs. ${_pendingAmount.toStringAsFixed(2)}'),
              pw.Text('Settled Payout: Rs. ${_paidAmount.toStringAsFixed(2)}'),
              pw.SizedBox(height: 20),

              pw.Header(level: 1, child: pw.Text('Transaction Log')),
              pw.Table.fromTextArray(
                headers: ['Date', 'Order ID', 'Store', 'Type', 'Status', 'Amount'],
                data: _filteredTransactions.map((t) {
                  final amt = double.tryParse(t['amount']?.toString() ?? t['earning']?.toString() ?? '0') ?? 0.0;
                  return [
                    _formatDate(t['transaction_date']?.toString() ?? t['created_at']?.toString() ?? ''),
                    t['order_id']?.toString() ?? 'N/A',
                    t['store_name']?.toString() ?? 'N/A',
                    t['earning_type']?.toString() ?? 'Delivery',
                    t['payment_status']?.toString().toUpperCase() ?? 'PENDING',
                    'Rs. ${amt.toStringAsFixed(2)}'
                  ];
                }).toList(),
              ),
            ];
          },
        ),
      );

      final output = await getTemporaryDirectory();
      final file = File('${output.path}/Earnings_Report_$_loggedInBoyId.pdf');
      await file.writeAsBytes(await pdf.save());
      await Share.shareXFiles([XFile(file.path)], text: 'Earnings Report for $_loggedInBoyName');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to generate PDF: $e')));
    }
  }
}