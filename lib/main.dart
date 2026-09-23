// lib/main.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/pan_scanner/pan_scanner_screen.dart';
import 'package:tryeatdelivery/pan_verify_details_screen.dart';
import 'package:tryeatdelivery/selfie/screens/selfie_camera_screen.dart';
import 'package:tryeatdelivery/store_selection_screen.dart';
import 'auth_service.dart';
import 'language_selection_screen.dart';
import 'login_screen.dart';
import 'home_screen.dart';
import 'modelightanddark/theme_config.dart';
import 'modelightanddark/theme_manager.dart';

// Define constants for SharedPreferences keys to avoid inconsistencies
class PrefKeys {
  static const String selectedLanguage = 'selected_language';
  static const String translations = 'translations';
  static const String regScreen = 'reg_screen';
  static const String regPhone = 'reg_phone';
  static const String regVehicle = 'reg_vehicle';
  static const String regCity = 'reg_city';
  static const String regStoreData = 'reg_storeData';
  static const String isLoggedIn = 'is_logged_in';
  static const String deliveryBoyData = 'delivery_boy_data';
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final themeManager = ThemeManager();
  themeManager.listenToSystemThemeChanges();

  runApp(DeliveryApp(themeManager: themeManager));
}

class DeliveryApp extends StatelessWidget {
  final ThemeManager themeManager;

  const DeliveryApp({
    super.key,
    required this.themeManager,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeManager,
      builder: (context, child) {
        return MaterialApp(
          title: 'TryEat Delivery',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.getTheme(themeManager.currentBrightness),
          home: const SplashScreen(),
          routes: {
            '/login': (context) => const LoginScreen(),
          },
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isLocationChecked = false;

  @override
  void initState() {
    super.initState();
    _enforceLocationThenLogin();
  }

  Future<void> _enforceLocationThenLogin() async {
    await Future.delayed(const Duration(seconds: 2));

    if (_isLocationChecked) return;
    _isLocationChecked = true;

    bool isLocationReady = await _checkLocationServicesAndPermissions();

    if (isLocationReady) {
      _checkLoginAndNavigate();
    }
  }

  Future<void> _checkLoginAndNavigate() async {
    bool isLoggedIn = await AuthService.isLoggedIn();
    final prefs = await SharedPreferences.getInstance();

    // Use constants for keys
    String? regScreen = prefs.getString(PrefKeys.regScreen);
    String? regPhone = prefs.getString(PrefKeys.regPhone);

    if (!mounted) return;

    if (isLoggedIn) {
      final dboy = await AuthService.getSavedDeliveryBoyData() ?? {};
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => HomeScreen(deliveryBoy: dboy)),
      );
    } else if (regScreen != null && regPhone != null) {
      // User is in the middle of registration
      Widget targetScreen;
      switch (regScreen) {
        case 'vehicle':
          targetScreen = VehicleSelectionScreen(phoneNumber: regPhone);
          break;
        case 'DeliveryBoyRegistrationFormScreen':
          targetScreen = DeliveryBoyRegistrationFormScreen(
            phoneNumber: regPhone,
            vehicle: prefs.getString(PrefKeys.regVehicle) ?? '', // FIXED: Use stored vehicle
          );
          break;
        case 'city':
          targetScreen = CitySelectionScreen(
              phoneNumber: regPhone,
              vehicle: prefs.getString(PrefKeys.regVehicle) ?? 'motorcycle'
          );
          break;
        case 'store':
          targetScreen = StoreSelectionScreen(city: prefs.getString(PrefKeys.regCity) ?? '');
          break;
        case 'aadhaar':
          Map<String, dynamic> storeData = {};
          try {
            storeData = json.decode(prefs.getString(PrefKeys.regStoreData) ?? '{}');
          } catch (_) {}
          targetScreen = SubmitAadhaarScreen(storeData: storeData);
          break;
        case 'pan':
        case 'personal_details':
          targetScreen = const PanScannerScreen();
          break;
        case 'address':
          targetScreen = const SubmitAddressDocumentsScreen();
          break;
        case 'selfie':
          targetScreen = const TakeSelfieScreen();
          break;
        case 'payment':
          targetScreen = const PaymentScreen();
          break;
        default:
          targetScreen = const LanguageSelectionScreen();
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => targetScreen),
      );
    } else {
      // Not logged in and no registration in progress
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LanguageSelectionScreen()),
      );
    }
  }

  Future<bool> _checkLocationServicesAndPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showGpsOffDialog();
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      _showBlinkitStylePermissionDialog();
      return false;
    }

    return true;
  }

  void _showBlinkitStylePermissionDialog() {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          actionsPadding: EdgeInsets.zero,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[800]
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.location_on,
                      color: AppTheme.primaryColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Onboarding',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white70
                            : Colors.black54,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Allow TryEat Delivery Partner to access this device\'s location?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildRadioOption(
                title: 'Precise',
                isSelected: true,
                onTap: () {},
              ),
              _buildRadioOption(
                title: 'Approximate',
                isSelected: false,
                onTap: () {},
              ),
              const Divider(height: 8),
              _buildActionOption(
                title: 'While using the app',
                icon: Icons.app_settings_alt,
                onTap: () async {
                  Navigator.pop(context);
                  await _requestLocationPermission();
                  _checkLoginAndNavigate();
                },
              ),
              _buildActionOption(
                title: 'Only this time',
                icon: Icons.timer,
                onTap: () async {
                  Navigator.pop(context);
                  await _requestLocationPermissionOnce();
                  _checkLoginAndNavigate();
                },
              ),
              _buildActionOption(
                title: 'Don\'t allow',
                icon: Icons.close,
                isDestructive: true,
                onTap: () {
                  Navigator.pop(context);
                  _showLocationRequiredDialog();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRadioOption({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
        child: Row(
          children: [
            Radio(
              value: title,
              groupValue: isSelected ? title : null,
              onChanged: (_) => onTap(),
              activeColor: AppTheme.primaryColor,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionOption({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive ? Colors.red :
              Theme.of(context).brightness == Brightness.dark
                  ? Colors.white70
                  : Colors.black54,
              size: 22,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: isDestructive ? Colors.red :
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestLocationPermission() async {
    PermissionStatus status = await Permission.locationWhenInUse.request();
    if (!status.isGranted) {
      _showLocationRequiredDialog();
    }
  }

  Future<void> _requestLocationPermissionOnce() async {
    PermissionStatus status = await Permission.locationWhenInUse.request();
    if (!status.isGranted) {
      _showLocationRequiredDialog();
    }
  }

  void _showGpsOffDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Text(
            'Turn on Location',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : Colors.black87,
            ),
          ),
          content: Text(
            'Location is turned off.\n\nPlease enable GPS to receive delivery orders.',
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white70
                  : Colors.black54,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _isLocationChecked = false;
                _enforceLocationThenLogin();
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                await Geolocator.openLocationSettings();
                Navigator.pop(context);
                _isLocationChecked = false;
                _enforceLocationThenLogin();
              },
              child: const Text(
                'Open Settings',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showLocationRequiredDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Text(
            'Location Required',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryColor,
            ),
          ),
          content: Text(
            'Location access is required to receive delivery orders.\n\nPlease allow location access to continue.',
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white70
                  : Colors.black54,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'Don\'t Allow',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.pop(context);
                _isLocationChecked = false;
                _showBlinkitStylePermissionDialog();
              },
              child: const Text(
                'Try Again',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFEF6E4),
              Color(0xFFFDD734)
            ],
          ),
        ),
        child: Image.asset(
          'assets/images/splash.png',
          fit: BoxFit.fitWidth,
          alignment: Alignment.center,
        ),
      ),
    );
  }
}

