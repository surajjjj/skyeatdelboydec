import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> deliveryBoy;

  const HomeScreen({super.key, required this.deliveryBoy});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _storeData;
  // Never block the screen behind a spinner — we always have either cached
  // data or an empty-state to show instantly.
  bool _isLoadingStore = false;

  // New state variables for orders
  List<Map<String, dynamic>> _orders = [];
  bool _isLoadingOrders = false;
  String _ordersError = '';

  // --- Caching / live-refresh additions ---
  Timer? _pollTimer;
  // NOTE: getOrdersByStoreId currently fetches the ENTIRE orders table and
  // filters client-side (see auth_service.dart) — that's expensive, so we
  // poll infrequently until that's fixed server-side/query-side. Once
  // getOrdersByStoreId only fetches this store's rows, this can safely be
  // lowered back down to a few seconds.
  static const Duration _pollInterval = Duration(seconds: 45);

  // In-memory cache that survives for the lifetime of the app process.
  // This makes revisiting/rebuilding this screen (e.g. coming back from
  // background) instant — no disk read, no network wait, just paint.
  static final Map<dynamic, Map<String, dynamic>> _staticStoreCache = {};
  static final Map<dynamic, List<Map<String, dynamic>>> _staticOrdersCache = {};

  // --- Single-flight guards ---
  // The orders endpoint currently returns the ENTIRE table (9000+ rows) and
  // is slow. If a second fetch fires while one is still in flight (poll
  // timer, hot reload, pull-to-refresh, retry button all spamming at once)
  // the two requests fight over the same connection and the whole app can
  // freeze or the socket gets torn down ("Write failed", "Connection closed
  // while receiving data", "Failed host lookup"). These flags make sure only
  // one request of each kind is ever in flight at a time.
  bool _isFetchingOrders = false;
  bool _isFetchingStore = false;
  static const Duration _requestTimeout = Duration(seconds: 20);

  // --- GO ONLINE / GO OFFLINE toggle ---
  late bool _isOnline;
  bool _isUpdatingStatus = false;

  String get _storeCacheKey =>
      'cached_store_data_${widget.deliveryBoy['store_id']}';
  String get _ordersCacheKey =>
      'cached_orders_${widget.deliveryBoy['store_id']}';

  @override
  void initState() {
    super.initState();

    _isOnline = widget.deliveryBoy['is_active'] == 1 ||
        widget.deliveryBoy['is_active'] == '1';

    final storeId = widget.deliveryBoy['store_id'];

    // 0. Synchronous, zero-latency paint from the in-memory cache if we
    //    already fetched this store's data earlier in this app session.
    if (storeId != null) {
      if (_staticStoreCache.containsKey(storeId)) {
        _storeData = _staticStoreCache[storeId];
      }
      if (_staticOrdersCache.containsKey(storeId)) {
        _orders = _staticOrdersCache[storeId]!;
      }
    }

    // 1. Show data saved on disk from a previous app run — still practically
    //    instant, resolves in a couple of milliseconds, no spinner shown.
    _loadCachedData();

    // 2. Kick off fresh network fetches in the background to update the UI
    //    the moment new data arrives. These never toggle a loading spinner —
    //    they just swap the content in as soon as it's ready.
    _fetchStoreData();
    _fetchStoreOrders();

    // 3. Keep polling quietly in the background so any change on the server
    //    (new order, status update, etc.) reflects instantly without the
    //    user needing to pull-to-refresh or restart the app.
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      // Small trick to rebuild UI so the "Store OPEN • Closes in..." updates time
      if (mounted) setState(() {});
      _fetchStoreOrders(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  // Load whatever we saved last time from disk so the screen paints with
  // real data on the very first frame after an app restart.
  Future<void> _loadCachedData() async {
    final storeId = widget.deliveryBoy['store_id'];
    if (storeId == null) return;

    final prefs = await SharedPreferences.getInstance();

    final cachedStoreJson = prefs.getString(_storeCacheKey);
    final cachedOrdersJson = prefs.getString(_ordersCacheKey);

    if (!mounted) return;

    // Only overwrite what's already on screen if disk actually had something
    // newer/different — never introduce a loading flicker either way.
    final Map<String, dynamic>? parsedStore = cachedStoreJson != null
        ? _tryDecodeStore(cachedStoreJson)
        : null;
    final List<Map<String, dynamic>>? parsedOrders = cachedOrdersJson != null
        ? _tryDecodeOrders(cachedOrdersJson)
        : null;

    if (parsedStore != null || parsedOrders != null) {
      setState(() {
        if (parsedStore != null) _storeData = parsedStore;
        if (parsedOrders != null) _orders = parsedOrders;
      });
    }
  }

  Map<String, dynamic>? _tryDecodeStore(String jsonStr) {
    try {
      return Map<String, dynamic>.from(json.decode(jsonStr));
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>>? _tryDecodeOrders(String jsonStr) {
    try {
      final List<dynamic> decoded = json.decode(jsonStr);
      return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _fetchStoreData() async {
    // Extract store_id from the delivery boy profile
    final storeId = widget.deliveryBoy['store_id'];
    if (storeId == null) return;

    // Skip entirely if a store fetch is already in flight — never stack
    // requests on top of each other.
    if (_isFetchingStore) return;
    _isFetchingStore = true;

    try {
      final store = await AuthService.getStoreById(storeId).timeout(_requestTimeout);
      if (store == null) return;

      // Skip the rebuild entirely if nothing actually changed.
      final bool hasChanged = json.encode(store) != json.encode(_storeData);
      if (hasChanged) {
        _staticStoreCache[storeId] = store;
        if (mounted) {
          setState(() {
            _storeData = store;
          });
        }
        _cacheStoreData(store);
      }
    } catch (_) {
      // Silently ignore — cached/last-known store data stays on screen and
      // we'll try again on the next fetch trigger.
    } finally {
      _isFetchingStore = false;
    }
  }

  // Fetches store orders. `silent` = true means this is a background/poll
  // refresh. Either way there is never a loading spinner — whatever is
  // currently on screen (cached or previous fetch) stays visible and is
  // swapped instantly the moment fresh data differs from it.
  Future<void> _fetchStoreOrders({bool silent = false}) async {
    final storeId = widget.deliveryBoy['store_id'];

    if (storeId != null) {
      // Skip entirely if an orders fetch is already in flight. This is the
      // key fix: the orders endpoint currently returns the whole table and
      // is slow, so letting a second call start before the first finishes
      // is what was freezing the app / killing the socket.
      if (_isFetchingOrders) return;
      _isFetchingOrders = true;

      try {
        final orders =
        await AuthService.getOrdersByStoreId(storeId).timeout(_requestTimeout);

        // Avoid pointless rebuilds if nothing actually changed.
        final bool hasChanged = json.encode(orders) != json.encode(_orders);

        if (hasChanged) {
          _staticOrdersCache[storeId] = orders;
          if (mounted) {
            setState(() {
              _orders = orders;
              _ordersError = '';
            });
          }
          _cacheOrders(orders);
        } else if (_ordersError.isNotEmpty && mounted) {
          setState(() {
            _ordersError = '';
          });
        }
      } catch (e) {
        // Don't blow away already-visible (cached) data on a poll failure —
        // just leave it on screen and try again next cycle. Only surface an
        // error when we truly have nothing to show at all.
        if (mounted && _orders.isEmpty) {
          setState(() {
            _ordersError = 'Error loading orders: ${e.toString()}';
          });
        }
      } finally {
        _isFetchingOrders = false;
      }
    } else {
      if (mounted && _orders.isEmpty) {
        setState(() {
          _ordersError = 'No store assigned';
        });
      }
    }
  }

  Future<void> _cacheStoreData(Map<String, dynamic> store) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storeCacheKey, json.encode(store));
  }

  Future<void> _cacheOrders(List<Map<String, dynamic>> orders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ordersCacheKey, json.encode(orders));
  }

  // --- GO ONLINE / GO OFFLINE ---
  Future<void> _toggleOnlineStatus() async {
    if (_isUpdatingStatus) return;

    final int? deliveryBoyId =
    int.tryParse(widget.deliveryBoy['id']?.toString() ?? '');
    if (deliveryBoyId == null) return;

    final bool newStatus = !_isOnline;

    setState(() {
      _isUpdatingStatus = true;
    });

    final success =
    await AuthService.updateDeliveryBoyStatus(deliveryBoyId, newStatus);

    if (!mounted) return;

    setState(() {
      _isUpdatingStatus = false;
      if (success) {
        _isOnline = newStatus;
        widget.deliveryBoy['is_active'] = newStatus ? 1 : 0;
      }
    });

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update status. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- LARGE GO ONLINE / GO OFFLINE TOGGLE ---
  Widget _buildOnlineToggle() {
    final Color activeColor = Colors.green[600]!;
    final Color inactiveColor = Colors.grey[500]!;
    final Color currentColor = _isOnline ? activeColor : inactiveColor;

    return GestureDetector(
      onTap: _isUpdatingStatus ? null : _toggleOnlineStatus,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        height: 72,
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: currentColor,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: currentColor.withOpacity(0.4),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Center(
          child: _isUpdatingStatus
              ? const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2.5,
            ),
          )
              : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _isOnline ? Icons.wifi_tethering : Icons.wifi_off,
                color: Colors.white,
                size: 28,
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isOnline ? 'YOU\'RE ONLINE' : 'YOU\'RE OFFLINE',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    _isOnline ? 'Tap to go offline' : 'Tap to go online',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper function to safely parse the JSON array string of open_days
  String _parseOpenDays(dynamic daysData) {
    if (daysData == null || daysData.toString().isEmpty) return 'N/A';
    try {
      if (daysData is String) {
        String cleaned = daysData.replaceAll('""', '"');
        List<dynamic> parsedList = json.decode(cleaned);
        return parsedList.join(', ');
      } else if (daysData is List) {
        return daysData.join(', ');
      }
    } catch (e) {
      return daysData.toString().replaceAll(RegExp(r'[\[\]\\"]'), '');
    }
    return 'N/A';
  }

  // Helper method to format order status with color
  Color _getOrderStatusColor(String status) {
    switch (status?.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'preparing':
        return Colors.purple;
      case 'ready':
        return Colors.teal;
      case 'ontheway':
        return Colors.indigo;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // Helper method to format currency - ONLY uses total_amount
  String _formatCurrency(dynamic amount) {
    if (amount == null) return '₹0.00';
    try {
      // Just format the number as is, no calculations
      return '₹${double.parse(amount.toString()).toStringAsFixed(2)}';
    } catch (e) {
      return '₹${amount.toString()}';
    }
  }

  // --- NEW: DYNAMIC STORE STATUS BADGE LOGIC ---
  Widget _buildStoreStatusBadge() {
    if (_storeData == null) return const SizedBox.shrink();

    try {
      final now = DateTime.now();
      final todayWeekday = now.weekday; // 1 = Monday, ..., 7 = Sunday
      const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      final todayStr = weekdays[todayWeekday - 1];

      // 1. Check if store is open today
      final openDaysStr = _storeData!['open_days']?.toString() ?? '';
      final isOpenToday = openDaysStr.contains(todayStr);

      if (!isOpenToday) {
        return _statusBadgeUI("CLOSED", Colors.red[700]!);
      }

      // 2. Parse times
      final openTimeStr = _storeData!['open_time']?.toString() ?? '00:00:00';
      final closeTimeStr = _storeData!['close_time']?.toString() ?? '00:00:00';

      final openParts = openTimeStr.split(':');
      final closeParts = closeTimeStr.split(':');

      DateTime openDateTime = DateTime(now.year, now.month, now.day, int.parse(openParts[0]), int.parse(openParts[1]), int.parse(openParts[2]));
      DateTime closeDateTime = DateTime(now.year, now.month, now.day, int.parse(closeParts[0]), int.parse(closeParts[1]), int.parse(closeParts[2]));

      // Handle edge case where store closes past midnight
      if (closeDateTime.isBefore(openDateTime)) {
        if (now.isBefore(closeDateTime)) {
          openDateTime = openDateTime.subtract(const Duration(days: 1));
        } else {
          closeDateTime = closeDateTime.add(const Duration(days: 1));
        }
      }

      // 3. Determine if current time falls within open/close window
      if (now.isAfter(openDateTime) && now.isBefore(closeDateTime)) {
        final diff = closeDateTime.difference(now);
        final hours = diff.inHours;
        final minutes = diff.inMinutes % 60;

        String timeRemaining = '';
        if (hours > 0) {
          timeRemaining = '${hours}h ${minutes}m';
        } else {
          timeRemaining = '${minutes}m';
        }

        return _statusBadgeUI("Store OPEN • Closes in $timeRemaining", Colors.green[700]!);
      } else {
        return _statusBadgeUI("CLOSED", Colors.red[700]!);
      }
    } catch (e) {
      return const SizedBox.shrink(); // Hide if parse fails
    }
  }

  Widget _statusBadgeUI(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.access_time, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: const Color(0xFFF95721),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService.logout();
              Navigator.pushReplacementNamed(context, '/login');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFFF95721),
        onRefresh: () async {
          await Future.wait([
            _fetchStoreData(),
            _fetchStoreOrders(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // GO ONLINE / GO OFFLINE — large toggle, top of dashboard
                _buildOnlineToggle(),

                // Welcome Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF95721), Color(0xFFFF6B35)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: Colors.white,
                            child: Text(
                              widget.deliveryBoy['full_name']?.substring(0, 1) ?? 'D',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFF95721),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome back,',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  widget.deliveryBoy['full_name'] ?? 'Delivery Boy',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // --- ASSIGNED STORE CARD ---
                if (_isLoadingStore)
                  const Center(child: CircularProgressIndicator(color: Color(0xFFF95721)))
                else if (_storeData != null)
                  _buildDetailedStoreCard()
                else
                  _buildNoStoreAssignedCard(),

                const SizedBox(height: 24),

                // Stats Cards
                Row(
                  children: [
                    _buildStatCard(
                      'Total Deliveries',
                      (widget.deliveryBoy['total_deliveries'] ?? 0).toString(),
                      Icons.delivery_dining,
                      Colors.blue,
                    ),
                    const SizedBox(width: 12),
                    _buildStatCard(
                      'Total Earnings',
                      '₹${widget.deliveryBoy['total_earnings'] ?? '0.00'}',
                      Icons.attach_money,
                      Colors.green,
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    _buildStatCard(
                      'Rating',
                      widget.deliveryBoy['rating']?.toString() ?? '0.00',
                      Icons.star,
                      Colors.amber,
                    ),
                    const SizedBox(width: 12),
                    _buildStatCard(
                      'Vehicle',
                      widget.deliveryBoy['vehicle_type'] ?? 'N/A',
                      Icons.car_rental,
                      Colors.purple,
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // --- ORDERS SECTION ---
                _buildOrdersSection(),

                const SizedBox(height: 24),

                // Driver Info
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'My Information',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow('Phone', widget.deliveryBoy['mobile_number'] ?? ''),
                      _buildInfoRow('Email', widget.deliveryBoy['email'] ?? ''),
                      _buildInfoRow('City', widget.deliveryBoy['city'] ?? ''),
                      _buildInfoRow('Vehicle', widget.deliveryBoy['vehicle_model'] ?? ''),
                      _buildInfoRow('Number', widget.deliveryBoy['vehicle_number'] ?? ''),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- ORDERS SECTION ---
  Widget _buildOrdersSection() {
    // Show message when no store is assigned
    if (_storeData == null && !_isLoadingStore) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.storefront, size: 50, color: Colors.grey[400]),
              const SizedBox(height: 12),
              Text(
                'No Store Assigned',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Please contact administrator to get store orders',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.shopping_bag, color: Colors.orange[800]),
                    const SizedBox(width: 8),
                    const Text(
                      'Store Orders',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _isLoadingOrders ? '...' : '${_orders.length} orders',
                    style: TextStyle(
                      color: Colors.orange[800],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),

          // Show ALL orders
          if (_isLoadingOrders)
            const Padding(
              padding: EdgeInsets.all(20.0),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFFF95721)),
              ),
            )
          else if (_ordersError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.error_outline, size: 50, color: Colors.red[400]),
                    const SizedBox(height: 8),
                    Text(
                      _ordersError,
                      style: TextStyle(color: Colors.red[600]),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: _fetchStoreOrders,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF95721),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else if (_orders.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.inbox, size: 50, color: Colors.grey[400]),
                      const SizedBox(height: 8),
                      Text(
                        'No orders found for this store',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _orders.length,
                itemBuilder: (context, index) {
                  final order = _orders[index];
                  return _buildOrderCard(order);
                },
              ),
        ],
      ),
    );
  }
  // --- INDIVIDUAL ORDER CARD ---
  Widget _buildOrderCard(Map<String, dynamic> order) {
    // Get the total_amount directly from API - no calculations
    final totalAmount = order['total_amount'] ?? 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _showOrderDetailsSheet(order),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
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
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _getOrderStatusColor(order['status'] ?? order['order_status'] ?? ''),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      order['status'] ?? order['order_status'] ?? 'Unknown',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      order['user_name'] ?? order['customer_name'] ?? 'Customer',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      order['user_phone'] ?? order['phone'] ?? 'No phone',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      order['user_address'] ?? order['delivery_address'] ?? order['address'] ?? 'Address not available',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // ONLY use total_amount - no calculations
                  Text(
                    _formatCurrency(totalAmount),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                      fontSize: 13,
                    ),
                  ),
                  Row(
                    children: [
                      Icon(Icons.calendar_today, size: 12, color: Colors.grey[500]),
                      const SizedBox(width: 4),
                      Text(
                        order['order_date'] != null
                            ? order['order_date'].toString().substring(0, 10)
                            : 'N/A',
                        style: TextStyle(
                          fontSize: 11,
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

  // --- ORDER DETAILS BOTTOM SHEET ---
  void _showOrderDetailsSheet(Map<String, dynamic> order) {
    final totalAmount = order['total_amount'] ?? 0;
    final status = (order['status'] ?? order['order_status'] ?? 'Unknown').toString();

    // Some backends return the order's line items under different keys —
    // handle whichever is present without assuming a fixed shape.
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
                  // Drag handle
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

                  // Header: order id + status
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
                          status,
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
                    order['order_date'] != null
                        ? order['order_date'].toString()
                        : '',
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),

                  const SizedBox(height: 20),
                  _buildSectionTitle('Customer'),
                  _buildInfoRow('Name', (order['user_name'] ?? order['customer_name'] ?? 'N/A').toString()),
                  _buildInfoRow('Phone', (order['user_phone'] ?? order['phone'] ?? 'N/A').toString()),
                  _buildInfoRow(
                    'Address',
                    (order['user_address'] ?? order['delivery_address'] ?? order['address'] ?? 'N/A').toString(),
                  ),
                  if (order['delivery_notes'] != null || order['notes'] != null)
                    _buildInfoRow('Notes', (order['delivery_notes'] ?? order['notes']).toString()),

                  const SizedBox(height: 16),
                  _buildSectionTitle('Payment'),
                  _buildInfoRow('Total Amount', _formatCurrency(totalAmount)),
                  if (order['payment_method'] != null)
                    _buildInfoRow('Payment Method', order['payment_method'].toString()),
                  if (order['payment_status'] != null)
                    _buildInfoRow('Payment Status', order['payment_status'].toString()),
                  if (order['delivery_fee'] != null)
                    _buildInfoRow('Delivery Fee', _formatCurrency(order['delivery_fee'])),
                  if (order['discount'] != null)
                    _buildInfoRow('Discount', _formatCurrency(order['discount'])),

                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildSectionTitle('Items'),
                    ...items.map((item) {
                      final Map<String, dynamic> it =
                      item is Map<String, dynamic> ? item : {};
                      final name = it['name'] ?? it['product_name'] ?? it['item_name'] ?? 'Item';
                      final qty = it['quantity'] ?? it['qty'] ?? 1;
                      final price = it['price'] ?? it['unit_price'] ?? it['amount'];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$name  x$qty',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            if (price != null)
                              Text(
                                _formatCurrency(price),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],

                  if (order['delivery_boy_notes'] != null) ...[
                    const SizedBox(height: 16),
                    _buildSectionTitle('Delivery Notes'),
                    Text(
                      order['delivery_boy_notes'].toString(),
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                  ],

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Close'),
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

  Widget _buildNoStoreAssignedCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[300]!),
      ),
      child: Row(
        children: [
          Icon(Icons.store, color: Colors.orange[700], size: 30),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No Store Assigned',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'You are not assigned to any store. Please get in touch with the administrator.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.orange[700],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- DETAILED STORE CARD WIDGET ---
  Widget _buildDetailedStoreCard() {
    bool isActive = _storeData!['is_active'] == 1;

    return Container(
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Status Badge
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.storefront, color: Colors.orange[800], size: 24),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _storeData!['store_name'] ?? 'Unknown Store',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFF95721),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      // ADDED NEW DYNAMIC STORE STATUS HERE
                      _buildStoreStatusBadge(),
                    ],
                  ),
                ),
                // Active/Inactive Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isActive ? Colors.green[100] : Colors.red[100],
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: isActive ? Colors.green[400]! : Colors.red[400]!),
                  ),
                  child: Text(
                    isActive ? 'Active' : 'Inactive',
                    style: TextStyle(
                      color: isActive ? Colors.green[800] : Colors.red[800],
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 1),

          // Detailed Sections
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Basic Info
                _buildSectionTitle('Location & Contact'),
                _buildInfoRow('Code', _storeData!['store_code'] ?? 'N/A'),
                _buildInfoRow('Store Phone', _storeData!['store_phone'] ?? 'N/A'),
                _buildInfoRow('City', _storeData!['city'] ?? 'N/A'),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _storeData!['full_address'] ?? 'No address provided',
                        style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2. Operations & Timings
                _buildSectionTitle('Operations'),
                _buildInfoRow('Timings', '${_storeData!['open_time']} to ${_storeData!['close_time']}'),
                _buildInfoRow('Open Days', _parseOpenDays(_storeData!['open_days'])),

                const SizedBox(height: 16),


                // 4. Management
                _buildSectionTitle('Manager Details'),
                _buildInfoRow('Manager', _storeData!['store_manager_name'] ?? 'N/A'),
                _buildInfoRow('Manager Contact', _storeData!['store_manager_phone'] ?? 'N/A'),
                _buildInfoRow('Email', _storeData!['store_manager_email'] ?? 'N/A'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Colors.orange[900],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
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
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}