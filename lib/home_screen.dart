// lib/home_screen.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/profile_screen.dart';
import 'package:tryeatdelivery/screens/accepted_orders_screen.dart';
import 'package:tryeatdelivery/screens/pickup_screen.dart';
import 'package:tryeatdelivery/screens/services/live_location_service.dart';
import 'package:tryeatdelivery/services_odrnotfiction/order_notification_service.dart';
import 'package:tryeatdelivery/widgets/new_order_alert.dart';
import 'auth_service.dart';
import 'earnings_screen_delivery_boy.dart';
import 'order_history_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> deliveryBoy;

  const HomeScreen({super.key, required this.deliveryBoy});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // ==========================================
  // YOUR EXACT ORIGINAL STATE & LOGIC
  // ==========================================
  Map<String, dynamic> _deliveryBoy = {};

  Map<String, dynamic>? _storeData;
  bool _isLoadingStore = false;
  List<Map<String, dynamic>> _orders = [];
  bool _isLoadingOrders = false;
  String _ordersError = '';

  Timer? _pollTimer;
  Timer? _statusCheckTimer;

  int _liveAcceptedCount = 0;
  static const String _countCacheKey = 'cached_accepted_count_key';

  // Earnings Data
  bool _isLoadingEarnings = false;
  double _todayEarnings = 0;
  int _todayDeliveries = 0;
  double _weeklyEarnings = 0;
  double _monthlyEarnings = 0;
  double _pendingAmount = 0;
  double _paidAmount = 0;

  // Breakdown Variables
  int _deliveryOrders = 0;
  double _deliveryAmount = 0;
  int _rtoOrders = 0;
  double _rtoAmount = 0;

  List<Map<String, dynamic>> _recentEarnings = [];

  static const Duration _pollInterval = Duration(seconds: 45);
  static const Duration _statusCheckInterval = Duration(seconds: 7);

  static final Map<dynamic, Map<String, dynamic>> _staticStoreCache = {};
  static final Map<dynamic, List<Map<String, dynamic>>> _staticOrdersCache = {};

  bool _isFetchingOrders = false;
  bool _isFetchingStore = false;
  bool _isCheckingStatus = false;

  // FIXED: Increased timeout from 10 seconds to 30 seconds
  static const Duration _requestTimeout = Duration(seconds: 30);

  late bool _isOnline;
  bool _isUpdatingStatus = false;
  bool _isInitialized = false;
  bool _isFirstLoad = true;

  int _previousStatus = -1;

  String get _storeCacheKey => 'cached_store_data_${_deliveryBoy['store_id']}';
  String get _ordersCacheKey => 'cached_orders_${_deliveryBoy['store_id']}';

  @override
  void initState() {
    super.initState();

    _deliveryBoy = Map<String, dynamic>.from(widget.deliveryBoy);

    if (_deliveryBoy.isEmpty || _deliveryBoy['id'] == null) {
      _loadDeliveryBoyFromCache();
    } else {
      _previousStatus = _deliveryBoy['is_active'] ?? 0;
      _refreshDeliveryBoyData();
      _isOnline = _deliveryBoy['is_available'] == 1 || _deliveryBoy['is_available'] == '1';
      _initializeScreen();

      if (_isOnline && isDeliveryBoyActive) {
        final boyId = int.tryParse(_deliveryBoy['id']?.toString() ?? '0');
        if (boyId != null && boyId > 0) {
          LiveLocationService().startTracking(boyId, _showGpsWarning);
        }
      }
    }

    _startStatusCheckTimer();
    _startOrderPolling();
  }

  void _showGpsWarning() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ GPS is OFF! Please enable location for live tracking.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _statusCheckTimer?.cancel();
    _stopOrderPolling();
    super.dispose();
  }

  int get acceptedOrdersCount {
    return _orders.where((order) {
      final status = (order['status'] ?? order['order_status'] ?? '').toString().toLowerCase();
      return status.contains('accept');
    }).length;
  }

  Future<void> _loadCachedAcceptedCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedCount = prefs.getInt(_countCacheKey);

      if (cachedCount != null && mounted) {
        setState(() {
          _liveAcceptedCount = cachedCount;
        });
      }
    } catch (e) {
      print("Error loading cached count: $e");
    }
  }

  void _startStatusCheckTimer() {
    _statusCheckTimer?.cancel();
    _statusCheckTimer = Timer.periodic(_statusCheckInterval, (_) {
      _checkStatusAndRefresh();
    });
  }

  Future<void> _checkStatusAndRefresh() async {
    if (_isCheckingStatus) return;
    _isCheckingStatus = true;

    try {
      final currentId = _deliveryBoy['id'];
      if (currentId == null || currentId == 0) {
        _isCheckingStatus = false;
        return;
      }

      final freshData = await AuthService.getDeliveryBoyById(currentId);

      if (freshData != null && freshData.isNotEmpty) {
        final oldStatus = _deliveryBoy['is_active'];
        final newStatus = freshData['is_active'];

        if (oldStatus != newStatus) {
          setState(() {
            _deliveryBoy = Map<String, dynamic>.from(freshData);
            widget.deliveryBoy.clear();
            widget.deliveryBoy.addAll(freshData);
            _isOnline = _deliveryBoy['is_available'] == 1 || _deliveryBoy['is_available'] == '1';
          });

          if (isDeliveryBoyActive) {
            _isInitialized = false;
            _initializeScreen();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ Account activated! Welcome onboard! 🎉'),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 3),
                ),
              );
            }
          }
        }
      }

      if (isDeliveryBoyActive && _deliveryBoy['store_id'] != null) {
        final storeId = _deliveryBoy['store_id'];
        final freshStore = await AuthService.getStoreById(storeId);

        if (freshStore != null && mounted) {
          final oldOpenTime = _storeData?['open_time'];
          final newOpenTime = freshStore['open_time'];
          final oldCloseTime = _storeData?['close_time'];
          final newCloseTime = freshStore['close_time'];

          if (oldOpenTime != newOpenTime || oldCloseTime != newCloseTime) {
            setState(() {
              _storeData = freshStore;
            });
            _cacheStoreData(freshStore);
          }
        }
      }

      if (isDeliveryBoyActive && _deliveryBoy['store_id'] != null) {
        await _fetchStoreOrders(silent: true);
      }
    } catch (e) {
      // Silent fail
    } finally {
      _isCheckingStatus = false;
    }
  }

  bool _isNewOrderAlertVisible = false;
  Map<String, dynamic>? _pendingOrder;

  void _startOrderPolling() {
    if (!isDeliveryBoyActive) return;

    final storeId = _deliveryBoy['store_id'];
    final deliveryBoyId = int.tryParse(_deliveryBoy['id']?.toString() ?? '0');

    if (storeId != null && deliveryBoyId != null && deliveryBoyId > 0) {
      OrderNotificationService.startPolling(
        storeId: storeId,
        deliveryBoyId: deliveryBoyId,
        onNewOrder: (order) {
          if (order['action'] == 'close_alert') {
            if (mounted && _isNewOrderAlertVisible) {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
              setState(() {
                _isNewOrderAlertVisible = false;
                _pendingOrder = null;
              });
            }
            return;
          }

          if (mounted && !_isNewOrderAlertVisible) {
            setState(() {
              _pendingOrder = order;
              _isNewOrderAlertVisible = true;
            });
            _showNewOrderAlert();
          }
        },
      );
    }
  }

  void _stopOrderPolling() {
    OrderNotificationService.stopPolling();
  }

  void _showNewOrderAlert() {
    if (_pendingOrder == null || _storeData == null) return;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return NewOrderAlert(
          orderData: _pendingOrder!,
          deliveryBoy: _deliveryBoy,
          storeData: _storeData!,
          onAccept: () {
            setState(() {
              _isNewOrderAlertVisible = false;
            });

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PickupScreen(
                  orderData: _pendingOrder!,
                  storeData: _storeData!,
                ),
              ),
            ).then((_) {
              _pendingOrder = null;
              _fetchStoreOrders();
            });
          },
          onReject: () {
            setState(() {
              _isNewOrderAlertVisible = false;
              _pendingOrder = null;
            });
            _showRejectedSnackbar();
          },
        );
      },
    );
  }

  void _showRejectedSnackbar() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('❌ Order rejected.'),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _refreshDeliveryBoyData() async {
    try {
      final id = _deliveryBoy['id'];
      if (id != null && id > 0) {
        final boyData = await AuthService.getDeliveryBoyById(id);
        if (boyData != null && boyData.isNotEmpty) {
          setState(() {
            _deliveryBoy = Map<String, dynamic>.from(boyData);
            widget.deliveryBoy.clear();
            widget.deliveryBoy.addAll(boyData);
            _isOnline = _deliveryBoy['is_available'] == 1 || _deliveryBoy['is_available'] == '1';
          });
        }
      }
    } catch (e) {
      print('Error refreshing: $e');
    }
  }

  Future<void> _loadDeliveryBoyFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      int? deliveryBoyId = prefs.getInt('delivery_boy_id');

      if (deliveryBoyId == null || deliveryBoyId == 0) {
        final boyDataJson = prefs.getString('delivery_boy_data');
        if (boyDataJson != null) {
          try {
            final boyData = json.decode(boyDataJson);
            if (boyData is Map<String, dynamic> && boyData['id'] != null) {
              deliveryBoyId = boyData['id'] as int?;
              _deliveryBoy = Map<String, dynamic>.from(boyData);
            }
          } catch (_) {}
        }
      }

      if (deliveryBoyId == null || deliveryBoyId == 0) {
        final phone = prefs.getString('reg_phone');
        if (phone != null && phone.isNotEmpty) {
          final boyData = await AuthService.getDeliveryBoyByPhone(phone);
          if (boyData != null) {
            deliveryBoyId = boyData['id'] as int?;
            if (deliveryBoyId != null) {
              await prefs.setInt('delivery_boy_id', deliveryBoyId);
              await prefs.setString('delivery_boy_data', json.encode(boyData));
              _deliveryBoy = Map<String, dynamic>.from(boyData);
            }
          }
        }
      }

      if (deliveryBoyId != null && deliveryBoyId > 0 && _deliveryBoy.isEmpty) {
        final boyData = await AuthService.getDeliveryBoyById(deliveryBoyId);
        if (boyData != null && boyData.isNotEmpty) {
          _deliveryBoy = Map<String, dynamic>.from(boyData);
          await prefs.setString('delivery_boy_data', json.encode(boyData));
        }
      }

      if (_deliveryBoy.isNotEmpty) {
        widget.deliveryBoy.clear();
        widget.deliveryBoy.addAll(_deliveryBoy);
      }

      if (mounted) {
        setState(() {
          _isOnline = _deliveryBoy['is_available'] == 1 || _deliveryBoy['is_available'] == '1';
        });
        _initializeScreen();
        return;
      }

      if (mounted) {
        setState(() {
          _ordersError = 'No delivery boy data found. Please login again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ordersError = 'Error loading profile: ${e.toString()}';
        });
      }
    }
  }

  bool get isDeliveryBoyActive {
    final active = _deliveryBoy['is_active'];
    return active == 1 || active == '1';
  }

  String get pendingStatusMessage {
    final joinedDate = _deliveryBoy['joined_date'] ?? '';
    return 'Your documents are under verification.\n'
        'This process takes 2-3 working days.\n\n'
        '📅 Joined: $joinedDate\n'
        '📋 Status: Pending Verification';
  }

  void _initializeScreen() {
    if (_isInitialized) return;
    _isInitialized = true;

    if (isDeliveryBoyActive) {
      final storeId = _deliveryBoy['store_id'];

      if (storeId != null) {
        if (_staticStoreCache.containsKey(storeId)) {
          _storeData = _staticStoreCache[storeId];
        }
        if (_staticOrdersCache.containsKey(storeId)) {
          _orders = _staticOrdersCache[storeId]!;
        }
      }

      _loadCachedData();
      _fetchStoreData();
      _fetchStoreOrders();
      _fetchLiveAcceptedCount();
      _fetchDeliveryBoyEarnings();

      _pollTimer = Timer.periodic(_pollInterval, (_) {
        if (mounted) setState(() {});
        _fetchStoreOrders(silent: true);
        _fetchLiveAcceptedCount();
        _fetchDeliveryBoyEarnings();
      });
    }
  }

  Future<void> _fetchDeliveryBoyEarnings() async {
    final String loggedInId = _deliveryBoy['id']?.toString() ?? '';
    if (loggedInId.isEmpty || loggedInId == '0' || loggedInId == 'null') return;

    setState(() => _isLoadingEarnings = true);

    try {
      // FIXED: Increased timeout from 15 to 30 seconds to prevent Future incomplete errors
      final response = await http.get(
          Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=delivery_boy_earnings')
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> allEarnings = data['data'];

          final List<Map<String, dynamic>> myEarnings = allEarnings
              .where((e) => e['delivery_boy_id'].toString() == loggedInId)
              .map((e) => Map<String, dynamic>.from(e))
              .toList();

          double tEarnings = 0, wEarnings = 0, mEarnings = 0, pAmount = 0, cAmount = 0;
          int tDeliveries = 0;

          int dOrders = 0, rOrders = 0;
          double dAmount = 0, rAmount = 0;

          final now = DateTime.now();
          final startOfWeek = now.subtract(Duration(days: now.weekday - 1));

          for (var record in myEarnings) {
            double amount = double.tryParse(record['amount']?.toString() ?? record['earning']?.toString() ?? '0') ?? 0;
            String dateStr = record['transaction_date']?.toString() ?? '';
            String paymentStatus = record['payment_status']?.toString().toLowerCase() ?? '';
            String earningType = record['earning_type']?.toString().toLowerCase() ?? '';

            DateTime? recordDate;
            try {
              if (dateStr.isNotEmpty) recordDate = DateTime.parse(dateStr);
            } catch (e) {
              recordDate = null;
            }

            if (recordDate != null) {
              if (recordDate.year == now.year && recordDate.month == now.month && recordDate.day == now.day) {
                tEarnings += amount;
                tDeliveries += 1;
              }
              if (recordDate.isAfter(startOfWeek.subtract(const Duration(days: 1))) ||
                  (recordDate.year == startOfWeek.year && recordDate.month == startOfWeek.month && recordDate.day == startOfWeek.day)) {
                wEarnings += amount;
              }
              if (recordDate.year == now.year && recordDate.month == now.month) {
                mEarnings += amount;
              }
            }

            if (paymentStatus == 'pending') {
              pAmount += amount;
            } else if (paymentStatus == 'paid') {
              cAmount += amount;
            }

            if (earningType == 'delivery') {
              dOrders += 1;
              dAmount += amount;
            } else if (earningType == 'rto') {
              rOrders += 1;
              rAmount += amount;
            }
          }

          myEarnings.sort((a, b) {
            String dateA = a['transaction_date']?.toString() ?? '';
            String dateB = b['transaction_date']?.toString() ?? '';
            return dateB.compareTo(dateA);
          });

          if (mounted) {
            setState(() {
              _todayEarnings = tEarnings;
              _todayDeliveries = tDeliveries;
              _weeklyEarnings = wEarnings;
              _monthlyEarnings = mEarnings;
              _pendingAmount = pAmount;
              _paidAmount = cAmount;
              _deliveryOrders = dOrders;
              _deliveryAmount = dAmount;
              _rtoOrders = rOrders;
              _rtoAmount = rAmount;
              _recentEarnings = myEarnings.take(5).toList();
            });
          }
        }
      }
    } catch (e) {
      print("Error fetching exclusive delivery boy earnings: $e");
    } finally {
      if (mounted) setState(() => _isLoadingEarnings = false);
    }
  }

  Future<void> _fetchLiveAcceptedCount() async {
    if (!isDeliveryBoyActive) return;

    try {
      final url = 'https://skyseaadmin.skynetitsolutions.com/get_data.php?table=skymart_order';
      // FIXED: Increased timeout from 10 to 30 seconds
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> allOrders = data['data'];

          final count = allOrders.where((order) {
            final String status = (order['status'] ?? order['order_status'] ?? '').toString().toLowerCase();
            final String orderBoyId = (order['delivery_boy_id'] ?? '').toString();
            final String myBoyId = _deliveryBoy['id'].toString();

            return (orderBoyId == myBoyId) && status.contains('accept');
          }).length;

          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt(_countCacheKey, count);

          if (mounted && _liveAcceptedCount != count) {
            setState(() {
              _liveAcceptedCount = count;
            });
          }
        }
      }
    } catch (e) {
      print("Error fetching accepted count: $e");
    }
  }

  String get deliveryBoyName => _deliveryBoy['full_name'] ?? 'Delivery Boy';
  String get deliveryBoyPhone => _deliveryBoy['mobile_number'] ?? '';
  String get deliveryBoyEmail => _deliveryBoy['email'] ?? '';
  String get deliveryBoyCity => _deliveryBoy['city'] ?? '';
  String get deliveryBoyVehicle => _deliveryBoy['vehicle_type'] ?? 'N/A';
  String get deliveryBoyVehicleNumber => _deliveryBoy['vehicle_number'] ?? '';
  String get deliveryBoyPanNumber => _deliveryBoy['pan_number'] ?? '';
  String get deliveryBoyId => _deliveryBoy['id']?.toString() ?? '';
  String get deliveryBoyStatus => isDeliveryBoyActive ? 'Active' : 'Pending Verification';
  String get totalDeliveries => (_deliveryBoy['total_deliveries'] ?? 0).toString();
  String get totalEarnings => '₹${_deliveryBoy['total_earnings'] ?? '0.00'}';
  String get rating => (_deliveryBoy['rating'] ?? '0.00').toString();
  int? get deliveryBoyIdInt => int.tryParse(_deliveryBoy['id']?.toString() ?? '');

  Future<void> _loadCachedData() async {
    final storeId = _deliveryBoy['store_id'];
    if (storeId == null) return;

    final prefs = await SharedPreferences.getInstance();
    final cachedStoreJson = prefs.getString(_storeCacheKey);
    final cachedOrdersJson = prefs.getString(_ordersCacheKey);

    if (!mounted) return;

    final Map<String, dynamic>? parsedStore = cachedStoreJson != null ? _tryDecodeStore(cachedStoreJson) : null;
    final List<Map<String, dynamic>>? parsedOrders = cachedOrdersJson != null ? _tryDecodeOrders(cachedOrdersJson) : null;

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
    if (!isDeliveryBoyActive) return;

    final storeId = _deliveryBoy['store_id'];
    if (storeId == null) return;

    if (_isFetchingStore) return;
    _isFetchingStore = true;

    try {
      final store = await AuthService.getStoreById(storeId).timeout(_requestTimeout);
      if (store == null) return;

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
    } finally {
      _isFetchingStore = false;
    }
  }

  Future<void> _fetchStoreOrders({bool silent = false}) async {
    if (!isDeliveryBoyActive) return;

    final storeId = _deliveryBoy['store_id'];

    if (storeId != null) {
      if (_isFetchingOrders) return;
      _isFetchingOrders = true;

      try {
        final orders = await AuthService.getOrdersByStoreId(
          storeId,
          deliveryBoyId: deliveryBoyIdInt,
        ).timeout(_requestTimeout); // Now uses the new 30s timeout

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
        if (mounted && _orders.isEmpty) {
          setState(() {
            // FIXED: Added friendly handler for TimeoutException
            if (e is TimeoutException) {
              _ordersError = 'Connection timed out due to slow network. Please try again.';
            } else {
              _ordersError = 'Error loading orders: ${e.toString()}';
            }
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

  Future<void> _toggleOnlineStatus() async {
    if (_isUpdatingStatus) return;
    if (!isDeliveryBoyActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account is not activated yet. Please wait for verification.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final int? deliveryBoyId = int.tryParse(_deliveryBoy['id']?.toString() ?? '');
    if (deliveryBoyId == null) return;

    final bool newStatus = !_isOnline;

    setState(() {
      _isUpdatingStatus = true;
    });

    final success = await AuthService.updateDeliveryBoyAvailability(deliveryBoyId, newStatus);

    if (!mounted) return;

    setState(() {
      _isUpdatingStatus = false;
      if (success) {
        _isOnline = newStatus;
        _deliveryBoy['is_available'] = newStatus ? 1 : 0;
        widget.deliveryBoy['is_available'] = newStatus ? 1 : 0;

        if (newStatus) {
          OrderNotificationService.clearLastOrderKey();
          LiveLocationService().startTracking(deliveryBoyId, _showGpsWarning);
        } else {
          OrderNotificationService.resetForOffline();
          LiveLocationService().stopTracking();
        }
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


  // ==========================================
  // BRAND NEW ZEPTO/BLINKIT UI BUILDERS
  // ==========================================

  Widget _buildOnlineToggle() {
    if (!isDeliveryBoyActive) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.amber.shade300),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.amber.shade800),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ACCOUNT PENDING',
                    style: TextStyle(
                      color: Colors.amber.shade900,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    'Checking status every 7 seconds...',
                    style: TextStyle(color: Colors.amber.shade800, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final bool isOnline = _isOnline;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (isOnline ? const Color(0xFF10B981) : Colors.grey.shade600).withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: isOnline ? const Color(0xFF0F172A) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _isUpdatingStatus ? null : _toggleOnlineStatus,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isOnline
                        ? const Color(0xFF10B981).withOpacity(0.2)
                        : Colors.red.shade500.withOpacity(0.2),
                    border: Border.all(
                      color: isOnline ? const Color(0xFF10B981) : Colors.red.shade400,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    isOnline ? Icons.power_settings_new_rounded : Icons.power_off_rounded,
                    color: isOnline ? const Color(0xFF10B981) : Colors.red.shade400,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            isOnline ? 'YOU ARE ONLINE' : 'YOU ARE OFFLINE',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isOnline)
                            Container(
                              width: 8, height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isOnline ? 'Ready to receive instant orders' : 'Tap to switch on duty',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isUpdatingStatus)
                  const SizedBox(
                    width: 22, height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                else
                  Switch.adaptive(
                    value: isOnline,
                    onChanged: (_) => _toggleOnlineStatus(),
                    activeColor: const Color(0xFF10B981),
                    activeTrackColor: const Color(0xFF10B981).withOpacity(0.4),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFFF95721),
            child: Text(
              deliveryBoyName.isNotEmpty ? deliveryBoyName.substring(0, 1).toUpperCase() : 'D',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      deliveryBoyName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (isDeliveryBoyActive)
                      const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 18),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  deliveryBoyPhone.isNotEmpty ? '📱 $deliveryBoyPhone' : 'No Phone Registered',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDeliveryBoyActive ? const Color(0xFF10B981).withOpacity(0.12) : Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isDeliveryBoyActive ? '✅ Active Partner' : '⏳ Verification Pending',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isDeliveryBoyActive ? const Color(0xFF10B981) : Colors.amber.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingVerificationWidget() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.hourglass_top_rounded, size: 60, color: Colors.amber.shade800),
          const SizedBox(height: 14),
          Text(
            'Account Under Verification',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
          ),
          const SizedBox(height: 10),
          Text(
            pendingStatusMessage,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.amber.shade900, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedStoreCard() {
    bool isActive = _storeData!['is_active'] == 1;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF95721).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.storefront_rounded, color: Color(0xFFF95721), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _storeData!['store_name'] ?? 'Assigned Store',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                              overflow: TextOverflow.ellipsis,
                            ),
                            _buildStoreStatusBadge(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isActive ? const Color(0xFF10B981).withOpacity(0.12) : Colors.red.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isActive ? 'STORE ACTIVE' : 'INACTIVE',
                    style: TextStyle(
                      color: isActive ? const Color(0xFF10B981) : Colors.red.shade800,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade100),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionTitle('Location & Contact'),
                _buildInfoRow('Code', _storeData!['store_code'] ?? 'N/A'),
                _buildInfoRow('Store Phone', _storeData!['store_phone'] ?? 'N/A'),
                _buildInfoRow('City', _storeData!['city'] ?? 'N/A'),
                const SizedBox(height: 8),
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
                _buildSectionTitle('Operations'),
                _buildInfoRow('Timings', '${_storeData!['open_time']} to ${_storeData!['close_time']}'),
                _buildInfoRow('Open Days', _parseOpenDays(_storeData!['open_days'])),
                const SizedBox(height: 16),
                _buildSectionTitle('Manager Details'),
                _buildInfoRow('Manager', _storeData!['store_manager_name'] ?? 'N/A'),
                _buildInfoRow('Contact', _storeData!['store_manager_phone'] ?? 'N/A'),
                _buildInfoRow('Email', _storeData!['store_manager_email'] ?? 'N/A'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoStoreAssignedCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.store, color: Colors.red.shade700, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No Store Assigned',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.red.shade900),
                ),
                Text(
                  'Please contact admin to get assigned to a store.',
                  style: TextStyle(fontSize: 12, color: Colors.red.shade800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStatBadge(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
            ),
            Text(
              title,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEarningsDashboard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF10B981), size: 18),
                ),
                const SizedBox(width: 8),
                const Text(
                  'My Earnings Overview',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            if (_isLoadingEarnings)
              const SizedBox(
                width: 16, height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF95721)),
              )
          ],
        ),
        const SizedBox(height: 14),

        // Hero Card wrapped with GestureDetector for navigation
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => EarningsScreen(deliveryBoy: _deliveryBoy)),
            );
          },
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withOpacity(0.2),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TODAY\'S EARNINGS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withOpacity(0.6),
                          letterSpacing: 1.1,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF10B981).withOpacity(0.5), width: 1),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.bolt, color: Color(0xFF10B981), size: 14),
                            const SizedBox(width: 2),
                            Text(
                              '$_todayDeliveries Deliveries',
                              style: const TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '₹${_todayEarnings.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Divider(color: Colors.white.withOpacity(0.1), height: 1),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildHeroSubDetail('Weekly', '₹${_weeklyEarnings.toStringAsFixed(2)}'),
                      Container(height: 20, width: 1, color: Colors.white.withOpacity(0.15)),
                      _buildHeroSubDetail('Monthly', '₹${_monthlyEarnings.toStringAsFixed(2)}'),
                      Container(height: 20, width: 1, color: Colors.white.withOpacity(0.15)),
                      _buildHeroSubDetail('Paid Out', '₹${_paidAmount.toStringAsFixed(2)}'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Settlements Grid
        Row(
          children: [
            Expanded(
              child: _buildModernMetricTile(
                title: 'Pending',
                value: '₹${_pendingAmount.toStringAsFixed(2)}',
                icon: Icons.pending_actions_rounded,
                accentColor: const Color(0xFFEF4444),
                bgColor: const Color(0xFFFEF2F2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildModernMetricTile(
                title: 'Settled',
                value: '₹${_paidAmount.toStringAsFixed(2)}',
                icon: Icons.check_circle_rounded,
                accentColor: const Color(0xFF10B981),
                bgColor: const Color(0xFFECFDF5),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),
        const Text('Earnings Breakdown', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: _buildBreakdownCard(
                title: 'Delivery',
                ordersCount: _deliveryOrders,
                amount: _deliveryAmount,
                icon: Icons.local_shipping_rounded,
                accentColor: const Color(0xFF3B82F6),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildBreakdownCard(
                title: 'RTO',
                ordersCount: _rtoOrders,
                amount: _rtoAmount,
                icon: Icons.assignment_return_rounded,
                accentColor: const Color(0xFF8B5CF6),
              ),
            ),
          ],
        ),

        if (_recentEarnings.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text('Recent Transactions (Latest 5)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _recentEarnings.length,
              separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey.shade100),
              itemBuilder: (context, index) {
                final item = _recentEarnings[index];
                final String date = item['transaction_date']?.toString() ?? 'N/A';
                final String type = item['earning_type']?.toString() ?? 'Delivery';
                final String status = item['payment_status']?.toString().toLowerCase() ?? 'pending';
                final double amount = double.tryParse(item['amount']?.toString() ?? item['earning']?.toString() ?? '0') ?? 0.0;
                final bool isPaid = status == 'paid';

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: type.toLowerCase() == 'rto' ? const Color(0xFF8B5CF6).withOpacity(0.1) : const Color(0xFF3B82F6).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          type.toLowerCase() == 'rto' ? Icons.assignment_return : Icons.directions_bike,
                          color: type.toLowerCase() == 'rto' ? const Color(0xFF8B5CF6) : const Color(0xFF3B82F6),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(type, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF0F172A))),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isPaid ? const Color(0xFF10B981).withOpacity(0.1) : Colors.amber.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isPaid ? 'PAID' : 'PENDING',
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isPaid ? const Color(0xFF10B981) : Colors.amber.shade900),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(date, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                          ],
                        ),
                      ),
                      Text('+₹${amount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
  Widget _buildHeroSubDetail(String title, String value) {
    return Column(
      children: [
        Text(title, style: TextStyle(fontSize: 10, color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildModernMetricTile({required String title, required String value, required IconData icon, required Color accentColor, required Color bgColor}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: accentColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownCard({required String title, required int ordersCount, required double amount, required IconData icon, required Color accentColor}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withOpacity(0.2)),
        boxShadow: [BoxShadow(color: accentColor.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade800), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('₹${amount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: accentColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
            child: Text('$ordersCount Orders', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accentColor)),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersSection() {
    if (!isDeliveryBoyActive) return const SizedBox.shrink();

    if (_storeData == null && !_isLoadingStore) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.storefront, size: 50, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text('No Store Assigned', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
              const SizedBox(height: 4),
              const Text('Please contact administrator to get store orders', style: TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Store Orders', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFF95721).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
              child: Text(
                _isLoadingOrders ? '...' : '${_orders.length} Active',
                style: const TextStyle(color: Color(0xFFF95721), fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingOrders)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_ordersError.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.error_outline, size: 50, color: Colors.red[400]),
                  const SizedBox(height: 8),
                  Text(_ordersError, style: TextStyle(color: Colors.red[600]), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  ElevatedButton(onPressed: _fetchStoreOrders, child: const Text('Retry')),
                ],
              ),
            ),
          )
        else if (_orders.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
              child: Column(
                children: [
                  Icon(Icons.inbox_rounded, size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 8),
                  Text('No assigned orders', style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold)),
                ],
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _orders.length,
              itemBuilder: (context, index) => _buildOrderCard(_orders[index]),
            ),
      ],
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final totalAmount = order['total_amount'] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Order #${order['id'] ?? order['order_id'] ?? 'N/A'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _getOrderStatusColor(order['status'] ?? order['order_status'] ?? ''),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                order['status'] ?? order['order_status'] ?? 'Unknown',
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(order['user_name'] ?? order['customer_name'] ?? 'Customer', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.phone_outlined, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(order['user_phone'] ?? order['phone'] ?? 'No phone', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_formatCurrency(totalAmount), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF10B981), fontSize: 14)),
                Row(
                  children: [
                    Icon(Icons.calendar_today, size: 12, color: Colors.grey[500]),
                    const SizedBox(width: 4),
                    Text(
                      order['order_date'] != null ? order['order_date'].toString().substring(0, 10) : 'N/A',
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ],
            )
          ],
        ),
        onTap: () => _showOrderDetailsSheet(order),
      ),
    );
  }

  void _showOrderDetailsSheet(Map<String, dynamic> order) {
    final totalAmount = order['total_amount'] ?? 0;
    final status = (order['status'] ?? order['order_status'] ?? 'Unknown').toString();
    final dynamic rawItems = order['items'] ?? order['order_items'] ?? order['products'] ?? order['cart_items'];
    final List<dynamic> items = rawItems is List ? rawItems : [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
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
                      width: 40, height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text('Order #${order['id'] ?? order['order_id'] ?? 'N/A'}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(color: _getOrderStatusColor(status), borderRadius: BorderRadius.circular(14)),
                        child: Text(status, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(order['order_date'] != null ? order['order_date'].toString() : '', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                  const SizedBox(height: 20),
                  _buildSectionTitle('Customer'),
                  _buildInfoRow('Name', (order['user_name'] ?? order['customer_name'] ?? 'N/A').toString()),
                  _buildInfoRow('Phone', (order['user_phone'] ?? order['phone'] ?? 'N/A').toString()),
                  _buildInfoRow('Address', (order['user_address'] ?? order['delivery_address'] ?? order['address'] ?? 'N/A').toString()),
                  if (order['delivery_notes'] != null || order['notes'] != null)
                    _buildInfoRow('Notes', (order['delivery_notes'] ?? order['notes']).toString()),
                  const SizedBox(height: 16),
                  _buildSectionTitle('Payment'),
                  _buildInfoRow('Total Amount', _formatCurrency(totalAmount)),
                  if (order['payment_method'] != null) _buildInfoRow('Payment Method', order['payment_method'].toString()),
                  if (order['payment_status'] != null) _buildInfoRow('Payment Status', order['payment_status'].toString()),
                  if (order['delivery_fee'] != null) _buildInfoRow('Delivery Fee', _formatCurrency(order['delivery_fee'])),
                  if (order['discount'] != null) _buildInfoRow('Discount', _formatCurrency(order['discount'])),
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildSectionTitle('Items'),
                    ...items.map((item) {
                      final Map<String, dynamic> it = item is Map<String, dynamic> ? item : {};
                      final name = it['name'] ?? it['product_name'] ?? it['item_name'] ?? 'Item';
                      final qty = it['quantity'] ?? it['qty'] ?? 1;
                      final price = it['price'] ?? it['unit_price'] ?? it['amount'];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text('$name  x$qty', style: const TextStyle(fontSize: 13))),
                            if (price != null) Text(_formatCurrency(price), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      );
                    }),
                  ],
                  if (order['delivery_boy_notes'] != null) ...[
                    const SizedBox(height: 16),
                    _buildSectionTitle('Delivery Notes'),
                    Text(order['delivery_boy_notes'].toString(), style: TextStyle(fontSize: 13, color: Colors.grey[700])),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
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

  Widget _buildMyInformationSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('My Information', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          _buildInfoRow('ID', deliveryBoyId),
          _buildInfoRow('Name', deliveryBoyName),
          _buildInfoRow('Phone', deliveryBoyPhone),
          _buildInfoRow('Email', deliveryBoyEmail),
          _buildInfoRow('City', deliveryBoyCity),
          _buildInfoRow('Vehicle', deliveryBoyVehicle),
          _buildInfoRow('Vehicle Number', deliveryBoyVehicleNumber),
          _buildInfoRow('PAN Number', deliveryBoyPanNumber),
          _buildInfoRow('Status', deliveryBoyStatus),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey.shade800)),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value.isNotEmpty ? value : 'N/A', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          ),
        ],
      ),
    );
  }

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

  Color _getOrderStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending': return Colors.orange;
      case 'confirmed': return Colors.blue;
      case 'preparing': return Colors.purple;
      case 'ready': return Colors.teal;
      case 'ontheway': return Colors.indigo;
      case 'delivered': return Colors.green;
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _formatCurrency(dynamic amount) {
    if (amount == null) return '₹0.00';
    try {
      return '₹${double.parse(amount.toString()).toStringAsFixed(2)}';
    } catch (e) {
      return '₹${amount.toString()}';
    }
  }

  Widget _buildStoreStatusBadge() {
    if (_storeData == null) return const SizedBox.shrink();
    try {
      final now = DateTime.now();
      final todayWeekday = now.weekday;
      const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      final todayStr = weekdays[todayWeekday - 1];

      final openDaysStr = _storeData!['open_days']?.toString() ?? '';
      final isOpenToday = openDaysStr.contains(todayStr);

      if (!isOpenToday) return _statusBadgeUI("CLOSED", Colors.red[700]!);

      final openTimeStr = _storeData!['open_time']?.toString() ?? '00:00:00';
      final closeTimeStr = _storeData!['close_time']?.toString() ?? '00:00:00';

      final openParts = openTimeStr.split(':');
      final closeParts = closeTimeStr.split(':');

      DateTime openDateTime = DateTime(now.year, now.month, now.day, int.parse(openParts[0]), int.parse(openParts[1]), int.parse(openParts[2]));
      DateTime closeDateTime = DateTime(now.year, now.month, now.day, int.parse(closeParts[0]), int.parse(closeParts[1]), int.parse(closeParts[2]));

      if (closeDateTime.isBefore(openDateTime)) {
        if (now.isBefore(closeDateTime)) {
          openDateTime = openDateTime.subtract(const Duration(days: 1));
        } else {
          closeDateTime = closeDateTime.add(const Duration(days: 1));
        }
      }

      if (now.isAfter(openDateTime) && now.isBefore(closeDateTime)) {
        final diff = closeDateTime.difference(now);
        final hours = diff.inHours;
        final minutes = diff.inMinutes % 60;

        String timeRemaining = hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m';
        return _statusBadgeUI("Store OPEN • Closes in $timeRemaining", const Color(0xFF10B981));
      } else {
        return _statusBadgeUI("CLOSED", Colors.red[700]!);
      }
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  Widget _statusBadgeUI(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.access_time, size: 12, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF0F172A),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: const Color(0xFFF95721), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.flash_on_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Text('Partner Portal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
          ],
        ),
        actions: [

          IconButton(
            icon: const Icon(Icons.person_rounded, color: Colors.white),
            tooltip: 'Profile',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => ProfileScreen(deliveryBoy: _deliveryBoy)),
              );
            },
          ),

          IconButton(
            icon: const Icon(Icons.history_rounded, color: Colors.white),
            tooltip: 'Order History',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => OrderHistoryScreen(deliveryBoy: _deliveryBoy),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: () async {
              await _refreshDeliveryBoyData();
              if (mounted) setState(() {});
              if (isDeliveryBoyActive) {
                await Future.wait([_fetchStoreData(), _fetchStoreOrders(), _fetchDeliveryBoyEarnings()]);
              }
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('Data refreshed!'),
                  backgroundColor: const Color(0xFF10B981),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  duration: const Duration(seconds: 1),
                ));
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
            onPressed: () async {
              LiveLocationService().stopTracking();
              await AuthService.logout();
              _statusCheckTimer?.cancel();
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFFF95721),
        onRefresh: () async {
          await _refreshDeliveryBoyData();
          if (isDeliveryBoyActive) {
            await Future.wait([_fetchStoreData(), _fetchStoreOrders(), _fetchLiveAcceptedCount(), _fetchDeliveryBoyEarnings()]);
          }
          if (mounted) setState(() {});
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOnlineToggle(),
                _buildProfileHeaderCard(),
                const SizedBox(height: 20),

                if (!isDeliveryBoyActive) ...[
                  _buildPendingVerificationWidget(),
                ] else ...[
                  if (_isLoadingStore)
                    const Center(child: CircularProgressIndicator(color: Color(0xFFF95721)))
                  else if (_storeData != null)
                    _buildDetailedStoreCard()
                  else
                    _buildNoStoreAssignedCard(),

                  const SizedBox(height: 24),

                  Row(
                    children: [
                      AcceptedOrdersCard(
                        deliveryBoyId: int.tryParse(_deliveryBoy['id']?.toString() ?? '0') ?? 0,
                        orderCount: _liveAcceptedCount,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => AcceptedOrdersScreen(deliveryBoyId: int.tryParse(_deliveryBoy['id']?.toString() ?? '0') ?? 0)),
                          ).then((_) => _fetchLiveAcceptedCount());
                        },
                      ),
                      const SizedBox(width: 12),
                      _buildQuickStatBadge('Rating', rating, Icons.star_rounded, Colors.amber.shade700),
                      const SizedBox(width: 12),
                      _buildQuickStatBadge('Vehicle', deliveryBoyVehicle, Icons.two_wheeler_rounded, const Color(0xFF8B5CF6)),
                    ],
                  ),

                  const SizedBox(height: 24),

                  _buildEarningsDashboard(),

                  const SizedBox(height: 24),

                  _buildOrdersSection(),

                  const SizedBox(height: 24),

                  // _buildMyInformationSection(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}