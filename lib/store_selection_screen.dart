import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:geolocator/geolocator.dart'; // Import geolocator to read GPS coordinates
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/pan_scanner/pan_scanner_screen.dart';
import 'dart:convert';

import 'package:url_launcher/url_launcher.dart';

import 'constants/pref_keys.dart';
import 'modelightanddark/theme_helper.dart';
import 'more_options_sheet.dar.dart';

const Color brandGreen = Color(0xFF00C853);
const Color darkBg = Color(0xFF121212);
const Color cardBg = Color(0xFF1E1E1E);


// Assuming you have these colors defined somewhere, if not, here they are:
const Color darkCardBg = Color(0xFF2C2C2C); // Unselected background
const Color selectedCardBg = Color(0xFF1C3A27); // Selected dark green background



// PrefKeys for SharedPreferences
// class PrefKeys {
//   static const String selectedLanguage = 'selected_language';
//   static const String translations = 'translations';
//   static const String regScreen = 'reg_screen';
//   static const String regPhone = 'reg_phone';
//   static const String regVehicle = 'reg_vehicle';
//   static const String regCity = 'reg_city';
//   static const String regStoreData = 'reg_storeData';
//   static const String isLoggedIn = 'is_logged_in';
//   static const String deliveryBoyData = 'delivery_boy_data';
// }

class VehicleSelectionScreen extends StatefulWidget {
  final String phoneNumber;
  const VehicleSelectionScreen({super.key, required this.phoneNumber});

  @override
  State<VehicleSelectionScreen> createState() => _VehicleSelectionScreenState();
}

class _VehicleSelectionScreenState extends State<VehicleSelectionScreen> {
  String? selectedVehicle = 'motorcycle';

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  final List<Map<String, dynamic>> vehicles = [
    {
      'id': 'motorcycle',
      'title': 'Motorcycle',
      'image': 'assets/images/Firstimage.png'
    },
    {
      'id': 'bicycle',
      'title': 'Bicycle',
      'image': 'assets/images/secondtryeat.png'
    },
    {
      'id': 'electric_scooter',
      'title': 'Electric scooter',
      'image': 'assets/images/thirdtyreat.png'
    },
    {
      'id': 'none',
      'title': 'I don\'t have a vehicle',
      'subtitle': 'No vehicle? We\'ll help!',
      'image': 'assets/images/fourthimage.png'
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    print('🔍 VehicleScreen - Loading translations');
    print('🔍 Raw data: $savedTranslations');

    if (savedTranslations != null) {
      try {
        final decoded = json.decode(savedTranslations);
        setState(() {
          _translatedTexts = Map<String, String>.from(decoded);
          _isLanguageLoaded = true;
        });
        print('✅ VehicleScreen - Translations loaded!');
        print('📝 select_vehicle: ${_translatedTexts?['select_vehicle']}');
      } catch (e) {
        print('❌ VehicleScreen - Error: $e');
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      print('⚠️ VehicleScreen - No translations found');
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF121212) : Colors.white;
    final appBarColor = isDark ? const Color(0xFF121212) : Colors.black;
    final cardBg = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final selectedBg = isDark ? const Color(0xFF1C3A27) : const Color(0xFFE8F5E9);
    final textColor = isDark ? Colors.white : Colors.black87;
    final subtitleColor = isDark ? Colors.grey[400] : Colors.grey[600];
    final imageBgColor = isDark ? Colors.grey[900] : Colors.white;
    final disabledBtnBg = isDark ? Colors.grey[700] : Colors.grey[400];
    final btnTextColor = isDark ? Colors.white : Colors.black;

    // Get translated texts
    final selectVehicle = _getTranslatedText('select_vehicle', 'Select vehicle');
    final next = _getTranslatedText('next', 'Next');
    final motorcycle = _getTranslatedText('motorcycle', 'Motorcycle');
    final bicycle = _getTranslatedText('bicycle', 'Bicycle');
    final electricScooter = _getTranslatedText('electric_scooter', 'Electric scooter');
    final noVehicle = _getTranslatedText('no_vehicle', 'I don\'t have a vehicle');
    final noVehicleSubtitle = _getTranslatedText('no_vehicle_subtitle', 'No vehicle? We\'ll help!');

    print('📝 VehicleScreen - selectVehicle: $selectVehicle');
    print('📝 VehicleScreen - motorcycle: $motorcycle');

    // Update vehicle titles with translations
    final translatedVehicles = vehicles.map((vehicle) {
      String title = vehicle['title'];
      if (vehicle['id'] == 'motorcycle') title = motorcycle;
      else if (vehicle['id'] == 'bicycle') title = bicycle;
      else if (vehicle['id'] == 'electric_scooter') title = electricScooter;
      else if (vehicle['id'] == 'none') title = noVehicle;

      return {
        ...vehicle,
        'title': title,
        'subtitle': vehicle['id'] == 'none' ? noVehicleSubtitle : vehicle['subtitle'],
      };
    }).toList();

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: appBarColor,
        title: Text(
          selectVehicle,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Color(0xFF7B51D3),
              shape: BoxShape.circle,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              MoreOptionsSheet.show(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: translatedVehicles.length,
              itemBuilder: (context, index) {
                final vehicle = translatedVehicles[index];
                final isSelected = selectedVehicle == vehicle['id'];

                return GestureDetector(
                  onTap: () => setState(() => selectedVehicle = vehicle['id']),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: isSelected ? selectedBg : cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? brandGreen : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          height: 110,
                          width: double.infinity,
                          color: imageBgColor,
                          child: Center(
                            child: Image.asset(
                              vehicle['image'],
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) => Center(
                                child: Text(
                                  'Image Missing',
                                  style: TextStyle(
                                    color: isDark ? Colors.white54 : Colors.red,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 18.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    vehicle['title'],
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (vehicle['subtitle'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4.0),
                                      child: Text(
                                        vehicle['subtitle'],
                                        style: TextStyle(
                                          color: subtitleColor,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Icon(
                                isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                color: brandGreen,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: selectedVehicle == null
                    ? null
                    : () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString(PrefKeys.regScreen, 'city');
                  await prefs.setString(PrefKeys.regVehicle, selectedVehicle!);
                  await prefs.setString(PrefKeys.regPhone, widget.phoneNumber);

                  if (mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CitySelectionScreen(
                          phoneNumber: widget.phoneNumber,
                          vehicle: selectedVehicle!,
                        ),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandGreen,
                  disabledBackgroundColor: disabledBtnBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  next,
                  style: TextStyle(
                    color: btnTextColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// ==========================================
// 2. CITY SELECTION SCREEN (100% DYNAMIC LOCATION)
// ==========================================
// lib/city_selection_screen.dart

class City {
  final int id;
  final String cityName;
  final int status;
  final String createdAt;
  final String updatedAt;

  City({
    required this.id,
    required this.cityName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory City.fromJson(Map<String, dynamic> json) {
    return City(
      id: json['id'] ?? 0,
      cityName: json['city_name'] ?? '',
      status: json['status'] ?? 0,
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
    );
  }
}

class CitySelectionScreen extends StatefulWidget {
  final String phoneNumber;
  final String vehicle;

  const CitySelectionScreen({
    super.key,
    required this.phoneNumber,
    required this.vehicle,
  });

  @override
  State<CitySelectionScreen> createState() => _CitySelectionScreenState();
}

class _CitySelectionScreenState extends State<CitySelectionScreen> {
  List<City> allCities = [];
  List<City> filteredCities = [];
  City? detectedCurrentCity;
  bool isLoading = true;
  bool isDetectingLocation = true;
  City? selectedCity;
  String? errorMessage;
  TextEditingController searchController = TextEditingController();

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _initLocationAndCities();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  Future<void> _initLocationAndCities() async {
    await fetchCities();
    await _detectCurrentLocationCity();
  }

  Future<void> _detectCurrentLocationCity() async {
    try {
      if (mounted) {
        setState(() => isDetectingLocation = true);
      }

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("Location services are disabled.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print("Location permissions are denied.");
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        print("Location permissions are permanently denied.");
        return;
      }

      Position? position;
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {}

      position ??= await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final response = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}',
        ),
        headers: {
          'User-Agent': 'TryEatDeliveryApp/1.0',
          'Accept-Language': 'en',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data["address"] as Map<String, dynamic>?;

        if (address != null) {
          print("Full Detected Address: $address");
          bool matchFound = false;

          for (final city in allCities) {
            String apiCityName = city.cityName.toLowerCase().trim();

            for (final geoValueRaw in address.values) {
              String geoValue = geoValueRaw.toString().toLowerCase().trim();

              if (geoValue == apiCityName ||
                  geoValue.contains(apiCityName) ||
                  apiCityName.contains(geoValue)) {

                if (mounted) {
                  setState(() {
                    detectedCurrentCity = city;
                    selectedCity = city;
                    searchController.text = city.cityName;
                  });
                }

                matchFound = true;
                print("✅ Successfully matched API City: ${city.cityName} with Geo Value: $geoValue");
                break;
              }
            }
            if (matchFound) break;
          }

          if (!matchFound) {
            print("❌ Location found, but no matching city in API database.");
          }
        }
      } else {
        print("Nominatim API failed with status: ${response.statusCode}");
      }
    } catch (e) {
      print("Error detecting location: $e");
    } finally {
      if (mounted) {
        setState(() => isDetectingLocation = false);
      }
    }
  }

  Future<void> fetchCities() async {
    try {
      final response = await http.get(
        Uri.parse('https://tryeat-localadmin.skyeat.in/city_api.php'),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        if (data['success'] == true) {
          List<City> cities = (data['data'] as List)
              .map((item) => City.fromJson(item))
              .where((city) => city.status == 1)
              .toList();

          setState(() {
            allCities = cities;
            filteredCities = cities;
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = 'Failed to load cities';
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Failed to connect to server';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  void filterCities(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredCities = allCities;
      } else {
        filteredCities = allCities
            .where((city) => city.cityName
            .toLowerCase()
            .contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = ThemeHelper.getBackgroundColor(context);
    final cardBg = ThemeHelper.getCardColor(context);
    final textColor = ThemeHelper.getTextColor(context);
    final secondaryTextColor = ThemeHelper.getSecondaryTextColor(context);
    final hintColor = ThemeHelper.getHintTextColor(context);
    final borderColor = ThemeHelper.getBorderColor(context);

    // Get translated texts
    final selectCity = _getTranslatedText('select_city', 'Select city');
    final searchCity = _getTranslatedText('search_city', 'Search your work city');
    final currentLocation = _getTranslatedText('current_location', 'CURRENT LOCATION');
    final detectingLocation = _getTranslatedText('detecting_location', 'Detecting your location...');
    final locationOutside = _getTranslatedText('location_outside', 'Location detected outside service areas');
    final pleaseSelectCity = _getTranslatedText('please_select_city', 'Please select a city manually from the list below');
    final allCities = _getTranslatedText('all_cities', 'ALL CITIES');
    final noCitiesFound = _getTranslatedText('no_cities_found', 'No cities found');
    final next = _getTranslatedText('next', 'Next');
    final retry = _getTranslatedText('retry', 'Retry');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: ThemeHelper.getAppBarColor(context),
        title: Text(selectCity, style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(PrefKeys.regScreen, 'vehicle');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final phone = prefs.getString(PrefKeys.regPhone) ?? '';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => VehicleSelectionScreen(phoneNumber: phone)),
              );
            }
          },
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: searchController,
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                hintText: searchCity,
                hintStyle: TextStyle(color: hintColor),
                prefixIcon: const Icon(Icons.search, color: brandGreen),
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: filterCities,
            ),
          ),

          if (isLoading)
            Expanded(
              child: Center(
                child: CircularProgressIndicator(
                  color: brandGreen,
                ),
              ),
            ),

          if (errorMessage != null && !isLoading)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red[400], size: 48),
                    const SizedBox(height: 16),
                    Text(
                      errorMessage!,
                      style: TextStyle(color: textColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          isLoading = true;
                          errorMessage = null;
                        });
                        _initLocationAndCities();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandGreen,
                      ),
                      child: Text(retry),
                    ),
                  ],
                ),
              ),
            ),

          if (!isLoading && errorMessage == null)
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      currentLocation,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),

                  if (detectedCurrentCity != null)
                    ListTile(
                      leading: const Icon(Icons.my_location, color: brandGreen),
                      title: Text(
                        detectedCurrentCity!.cityName,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      trailing: const Icon(Icons.check, color: brandGreen),
                      tileColor: brandGreen.withOpacity(0.1),
                      onTap: () {
                        setState(() {
                          selectedCity = detectedCurrentCity;
                        });
                      },
                    )
                  else if (isDetectingLocation)
                    ListTile(
                      leading: const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: brandGreen),
                      ),
                      title: Text(
                        detectingLocation,
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    )
                  else
                    ListTile(
                      leading: Icon(Icons.location_off, color: isDark ? Colors.white54 : Colors.grey),
                      title: Text(
                        locationOutside,
                        style: TextStyle(color: isDark ? Colors.white54 : Colors.grey, fontSize: 14),
                      ),
                      subtitle: Text(
                        pleaseSelectCity,
                        style: TextStyle(color: isDark ? Colors.white24 : Colors.grey[400], fontSize: 11),
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Text(
                      allCities,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),

                  if (filteredCities.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          noCitiesFound,
                          style: TextStyle(color: secondaryTextColor),
                        ),
                      ),
                    ),

                  if (filteredCities.isNotEmpty)
                    Expanded(
                      child: ListView.separated(
                        itemCount: filteredCities.length,
                        separatorBuilder: (context, index) =>
                            Divider(color: borderColor, height: 1),
                        itemBuilder: (context, index) {
                          final city = filteredCities[index];

                          if (detectedCurrentCity != null && city.id == detectedCurrentCity!.id) {
                            return const SizedBox.shrink();
                          }

                          return ListTile(
                            title: Text(
                              city.cityName,
                              style: TextStyle(color: textColor),
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => StoreSelectionScreen(
                                    city: city.cityName,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: brandGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: selectedCity == null
                            ? null
                            : () {
                          final prefs = SharedPreferences.getInstance();
                          prefs.then((value) {
                            value.setString(PrefKeys.regCity, selectedCity!.cityName);
                          });

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StoreSelectionScreen(
                                city: selectedCity!.cityName,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          next,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.white,
                          ),
                        ),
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
}

// ==========================================
// 3. STORE SELECTION SCREEN
// ==========================================



const Color badgeTeal = Color(0xFF14857E);

class StoreSelectionScreen extends StatefulWidget {
  final String city;
  const StoreSelectionScreen({super.key, required this.city});

  @override
  State<StoreSelectionScreen> createState() => _StoreSelectionScreenState();
}

class _StoreSelectionScreenState extends State<StoreSelectionScreen> {
  List<dynamic> stores = [];
  bool isLoading = true;
  int? selectedStoreId;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _fetchStores();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  Future<void> _fetchStores() async {
    try {
      final response = await http.get(Uri.parse('https://tryeat-localadmin.skyeat.in/Store_API.php?table=stores'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            stores = (data['data'] as List).where((store) {
              final storeCity = (store['city'] ?? '').toString().toLowerCase();
              return storeCity.contains(widget.city.toLowerCase());
            }).toList();
            isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  void _showHelpBottomSheet(BuildContext context) {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final outlinedButtonBorderColor = isDark ? Colors.white54 : Colors.black54;
    final outlinedButtonTextColor = isDark ? Colors.white : Colors.black87;
    final yesButtonBgColor = isDark ? Colors.white : const Color(0xFF00C853);
    final yesButtonTextColor = isDark ? Colors.black : Colors.white;

    final needHelp = _getTranslatedText('need_help', 'Need help?');
    final noDontCall = _getTranslatedText('no_dont_call', "No, don't call");
    final yesCallSupport = _getTranslatedText('yes_call_support', 'Yes, call support');
    final wantToCallSupport = _getTranslatedText('want_to_call_support', 'Want to call Tryeat support?');

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(16),
        ),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    needHelp,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: textColor,
                    ),
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                    },
                  )
                ],
              ),
              const SizedBox(height: 25),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE0E0E0),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.phone_in_talk_outlined,
                  color: textColor,
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                wantToCallSupport,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 30),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: outlinedButtonBorderColor,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      child: Text(
                        noDontCall,
                        style: TextStyle(
                          color: outlinedButtonTextColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: yesButtonBgColor,
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      onPressed: () async {
                        Navigator.pop(bottomSheetContext);
                        const String supportNumber = "8767070841";
                        final Uri phoneUri = Uri(scheme: 'tel', path: supportNumber);

                        try {
                          if (await canLaunchUrl(phoneUri)) {
                            await launchUrl(phoneUri);
                          } else {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Unable to open dialer."),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        } catch (e) {
                          debugPrint("Call Error : $e");
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text("Error: $e"),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      child: Text(
                        yesCallSupport,
                        style: TextStyle(
                          color: yesButtonTextColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = ThemeHelper.getBackgroundColor(context);
    final cardBg = ThemeHelper.getCardColor(context);
    final textColor = ThemeHelper.getTextColor(context);
    final secondaryTextColor = ThemeHelper.getSecondaryTextColor(context);
    final hintColor = ThemeHelper.getHintTextColor(context);

    // Get translated texts
    final selectStore = _getTranslatedText('select_store', 'Select store');
    final searchStore = _getTranslatedText('search_store', 'Search stores in your city');
    final howToSelectStore = _getTranslatedText('how_to_select_store', 'How to Select\nStore?');
    final nearbyStores = _getTranslatedText('nearby_stores', 'NEARBY STORES IN');
    final recommended = _getTranslatedText('recommended', 'Recommended');
    final next = _getTranslatedText('next', 'Next');
    final help = _getTranslatedText('help', 'Help');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: ThemeHelper.getAppBarColor(context),
        title: Text(selectStore, style: const TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(PrefKeys.regScreen, 'city');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final phone = prefs.getString(PrefKeys.regPhone) ?? '';
              final vehicle = prefs.getString(PrefKeys.regVehicle) ?? 'motorcycle';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => CitySelectionScreen(phoneNumber: phone, vehicle: vehicle)),
              );
            }
          },
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: Color(0xFF5E4B8A),
              shape: BoxShape.circle,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              MoreOptionsSheet.show(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showHelpBottomSheet(context),
        backgroundColor: brandGreen,
        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
        label: Text(help, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: isLoading
          ? Center(child: CircularProgressIndicator(color: brandGreen))
          : Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        hintText: searchStore,
                        hintStyle: TextStyle(color: hintColor),
                        prefixIcon: const Icon(Icons.search, color: brandGreen),
                        filled: true,
                        fillColor: cardBg,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDE59),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  howToSelectStore,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2C3240),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    "1m 5s",
                                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.play_circle_fill, size: 50, color: Colors.black38),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 1,
                            child: Container(
                              height: 80,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Center(
                                child: Text(
                                  "Tryeat",
                                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0),
                          child: Text(
                            '$nearbyStores ${widget.city.toUpperCase()}',
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      itemCount: stores.length,
                      itemBuilder: (context, index) {
                        final store = stores[index];
                        final isSelected = selectedStoreId == store['id'];

                        return GestureDetector(
                          onTap: () => setState(() => selectedStoreId = store['id']),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? brandGreen : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: badgeTeal,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.stars, color: Colors.white, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        recommended,
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),

                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        store['store_name'] ?? 'Unknown Store',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Icon(
                                      isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                      color: isSelected ? brandGreen : (isDark ? Colors.grey[600] : Colors.grey),
                                    )
                                  ],
                                ),
                                const SizedBox(height: 8),

                                Text(
                                  store['full_address'] ?? 'Address not available',
                                  style: TextStyle(
                                    color: secondaryTextColor,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
          ),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16.0),
            color: backgroundColor,
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: selectedStoreId == null
                    ? null
                    : () async {
                  final selectedStore = stores.firstWhere((s) => s['id'] == selectedStoreId);

                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString(PrefKeys.regScreen, 'aadhaar');
                  await prefs.setString(PrefKeys.regStoreData, json.encode(selectedStore));

                  if (!mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SubmitAadhaarScreen(storeData: selectedStore),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandGreen,
                  disabledBackgroundColor: isDark ? Colors.grey[700] : Colors.grey[400],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  next,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// ==========================================
// 4. SUBMIT AADHAAR SCREEN
// ==========================================



// lib/submit_aadhaar_screen.dart

class SubmitAadhaarScreen extends StatefulWidget {
  final Map<String, dynamic> storeData;

  const SubmitAadhaarScreen({super.key, required this.storeData});

  @override
  State<SubmitAadhaarScreen> createState() => _SubmitAadhaarScreenState();
}

class _SubmitAadhaarScreenState extends State<SubmitAadhaarScreen> {
  bool showFailureBanner = true;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  void _showFailureDialog() {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final buttonTextColor = isDark ? Colors.white : Colors.white;

    final aadhaarNotVerified = _getTranslatedText('aadhaar_not_verified', 'Aadhaar not verified, please\ntry again');
    final okay = _getTranslatedText('okay', 'Okay');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 65,
                  height: 65,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF4B4B),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      "!",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  aadhaarNotVerified,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      okay,
                      style: TextStyle(
                        color: buttonTextColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showStoreHelpBottomSheet(BuildContext context) {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final secondaryTextColor = isDark ? Colors.white70 : Colors.black54;
    final dividerColor = isDark ? Colors.white24 : Colors.grey[300]!;
    final cardBgColor = isDark ? const Color(0xFF454545) : const Color(0xFFE0E0E0);
    final buttonTextColor = isDark ? Colors.white : Colors.black;

    final needHelp = _getTranslatedText('need_help', 'Need help?');
    final storeContactInfo = _getTranslatedText('store_contact_info', 'STORE CONTACT INFORMATION');
    final storeManager = _getTranslatedText('store_manager', 'Store Manager:');
    final storeSupportDesk = _getTranslatedText('store_support_desk', 'Store Support Desk');
    final goToStore = _getTranslatedText('go_to_store', 'Go to Store');

    String storeName = widget.storeData['store_name'] ?? 'Tryeat Store';
    String fullAddress = widget.storeData['full_address'] ?? 'Address not available';
    String managerName = widget.storeData['store_manager_name'] ?? 'Store Manager';
    String managerPhone = widget.storeData['store_manager_phone'] ?? '';
    String alternatePhone = widget.storeData['store_phone'] ?? '';

    double storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? '0') ?? 18.59648303;
    double storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? '0') ?? 73.71798623;

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      needHelp,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        color: textColor,
                      ),
                      onPressed: () => Navigator.pop(bottomSheetContext),
                    )
                  ],
                ),
              ),
              Divider(
                color: dividerColor,
                thickness: 1,
                height: 1,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      storeName,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      fullAddress,
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      storeContactInfo,
                      style: TextStyle(
                        color: isDark ? Colors.white54 : Colors.grey[600],
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (managerPhone.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                            color: cardBgColor,
                            borderRadius: BorderRadius.circular(8)
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                "$storeManager $managerName",
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.phone_in_talk, color: brandGreen),
                              onPressed: () => _openDialer(bottomSheetContext, managerPhone),
                            ),
                          ],
                        ),
                      ),
                    if (alternatePhone.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                            color: cardBgColor,
                            borderRadius: BorderRadius.circular(8)
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                storeSupportDesk,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.phone_in_talk, color: brandGreen),
                              onPressed: () => _openDialer(bottomSheetContext, alternatePhone),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Divider(
                color: dividerColor,
                thickness: 1,
                height: 1,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                      _openStoreMap(storeLat, storeLng, storeName);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      goToStore,
                      style: TextStyle(
                        color: buttonTextColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _openStoreMap(double lat, double lng, String storeName) async {
    String encodedStoreName = Uri.encodeComponent(storeName);
    final String url =
        'https://www.google.com/maps/dir/?api=1'
        '&destination=$lat,$lng'
        '&destination_place_id='
        '&travelmode=driving'
        '&destination_name=$encodedStoreName';

    final Uri uri = Uri.parse(url);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open maps: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _openDialer(BuildContext context, String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Unable to open dialer."),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Call Error : $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSkipWarningBottomSheet() {
    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F5F5);
    final textColor = isDark ? Colors.white : Colors.black87;
    final subtextColor = isDark ? Colors.white70 : Colors.black54;
    final iconColor = isDark ? const Color(0xFFF48FB1) : const Color(0xFFE91E63);
    final outlineButtonTextColor = isDark ? brandGreen : brandGreen;
    final skipButtonTextColor = isDark ? Colors.black : Colors.white;

    final skipAadhaar = _getTranslatedText('skip_aadhaar', 'Skip Aadhaar verification');
    final noExtraBenefits = _getTranslatedText('no_extra_benefits', 'You will no longer get extra benefits');
    final areYouSure = _getTranslatedText('are_you_sure', 'Are you sure you want to skip?');
    final verifyAadhaar = _getTranslatedText('verify_aadhaar', 'Verify Aadhaar');
    final skip = _getTranslatedText('skip', 'Skip');

    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    skipAadhaar,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: textColor,
                    ),
                    onPressed: () => Navigator.pop(bottomSheetContext),
                  )
                ],
              ),
              const SizedBox(height: 16),
              Icon(
                Icons.warning_amber_rounded,
                color: iconColor,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                noExtraBenefits,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                areYouSure,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: subtextColor,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isDark ? brandGreen : brandGreen,
                          width: 1.5,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        verifyAadhaar,
                        style: TextStyle(
                          color: outlineButtonTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(bottomSheetContext);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString(PrefKeys.regScreen, 'pan');
                        if (!context.mounted) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PanScannerScreen(
                              onSuccess: (panData) { print('PAN Data: ${panData.toString()}'); },
                              onCancel: () { Navigator.pop(context); },
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandGreen,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        skip,
                        style: TextStyle(
                          color: skipButtonTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(
            color: brandGreen,
          ),
        ),
      );
    }

    final isDark = ThemeHelper.isDarkMode(context);
    final backgroundColor = ThemeHelper.getBackgroundColor(context);
    final cardBg = ThemeHelper.getCardColor(context);
    final textColor = ThemeHelper.getTextColor(context);
    final secondaryTextColor = ThemeHelper.getSecondaryTextColor(context);

    // Get translated texts
    final submitAadhaar = _getTranslatedText('submit_aadhaar', 'Submit Aadhaar');
    final howToVerifyAadhaar = _getTranslatedText('how_to_verify_aadhaar', 'How to Verify\nAadhaar Card?');
    final benefitsOfAadhaar = _getTranslatedText('benefits_of_aadhaar', 'BENEFITS OF AADHAAR');
    final idVerificationTime = _getTranslatedText('id_verification_time', 'ID verification time');
    final withoutAadhaar = _getTranslatedText('without_aadhaar', 'Without Aadhaar');
    final minutes = _getTranslatedText('minutes', 'Minutes');
    final days = _getTranslatedText('days', 'days');
    final verifyYourAadhaar = _getTranslatedText('verify_your_aadhaar', 'Verify your Aadhaar');
    final skipAadhaarVerification = _getTranslatedText('skip_aadhaar_verification', 'Skip Aadhaar verification');
    final help = _getTranslatedText('help', 'Help');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: ThemeHelper.getAppBarColor(context),
        title: Text(
          submitAadhaar,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(PrefKeys.regScreen, 'store');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final city = prefs.getString(PrefKeys.regCity) ?? '';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => StoreSelectionScreen(city: city)),
              );
            }
          },
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: Color(0xFF5E4B8A), shape: BoxShape.circle),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              MoreOptionsSheet.show(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStoreHelpBottomSheet(context),
        backgroundColor: brandGreen,
        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
        label: Text(help, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDE59),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  howToVerifyAadhaar,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2C3240),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    "1m 5s",
                                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.play_circle_fill, size: 50, color: Colors.black38),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: Container(
                              height: 80,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.grey[800] : const Color(0xFFE3F2FD),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Center(
                                child: Icon(Icons.account_box, size: 45, color: Colors.blueGrey),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0),
                          child: Text(
                            benefitsOfAadhaar,
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: isDark ? Colors.white24 : Colors.grey[300]!)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? Colors.white12 : Colors.grey[300]!,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outlined, color: brandGreen, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  idVerificationTime,
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  withoutAadhaar,
                                  style: TextStyle(
                                    color: secondaryTextColor,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "5 $minutes",
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "2-3 $days",
                                style: TextStyle(
                                  color: secondaryTextColor,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            color: backgroundColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AadhaarVerificationScreen(),
                        ),
                      );
                      if (mounted) {
                        _showFailureDialog();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      verifyYourAadhaar,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () {
                    _showSkipWarningBottomSheet();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      skipAadhaarVerification,
                      style: const TextStyle(
                          color: brandGreen,
                          fontSize: 15,
                          fontWeight: FontWeight.bold
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}



// Update the AadhaarVerificationScreen with language support

class AadhaarVerificationScreen extends StatefulWidget {
  const AadhaarVerificationScreen({super.key});

  @override
  State<AadhaarVerificationScreen> createState() => _AadhaarVerificationScreenState();
}

class _AadhaarVerificationScreenState extends State<AadhaarVerificationScreen> {
  final TextEditingController _aadhaarController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  bool _isAadhaarValid = false;
  bool _isOtpSent = false;
  bool _isOtpValid = false;

  int _timerSeconds = 299;
  Timer? _timer;

  // Language related variables
  Map<String, String>? _translatedTexts;
  bool _isLanguageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  @override
  void dispose() {
    _aadhaarController.dispose();
    _otpController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  // Load saved language translations
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTranslations = prefs.getString(PrefKeys.translations);

    if (savedTranslations != null) {
      try {
        setState(() {
          _translatedTexts = Map<String, String>.from(json.decode(savedTranslations));
          _isLanguageLoaded = true;
        });
      } catch (_) {
        setState(() {
          _isLanguageLoaded = true;
        });
      }
    } else {
      setState(() {
        _isLanguageLoaded = true;
      });
    }
  }

  // Helper method to get translated text or fallback to English
  String _getTranslatedText(String key, String fallback) {
    if (_translatedTexts != null && _translatedTexts!.containsKey(key)) {
      return _translatedTexts![key]!;
    }
    return fallback;
  }

  void _startTimer() {
    _timerSeconds = 299;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timerSeconds > 0) {
        setState(() {
          _timerSeconds--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _handleSendOtp() {
    FocusScope.of(context).unfocus();
    setState(() {
      _isOtpSent = true;
    });
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    // Check if language is loaded
    if (!_isLanguageLoaded) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF00C853),
          ),
        ),
      );
    }

    const Color activeBlue = Color(0xFF3354F4);
    const Color disabledGrey = Color(0xFFBDBDBD);
    const Color textGrey = Color(0xFF757575);

    // Get translated texts
    final aadhaarVerification = _getTranslatedText('aadhaar_verification', 'Aadhaar verification');
    final enterAadhaarDetails = _getTranslatedText('enter_aadhaar_details', 'Enter Aadhaar details for verification');
    final aadhaarNumber = _getTranslatedText('aadhaar_number', 'Aadhaar number');
    final enterAadhaarHint = _getTranslatedText('enter_aadhaar_hint', 'Enter your 12-digit Aadhaar number');
    final aadhaarLinkedMobile = _getTranslatedText('aadhaar_linked_mobile', 'Aadhaar ID should be linked to your mobile number.');
    final sendOtp = _getTranslatedText('send_otp', 'Send OTP');
    final otp = _getTranslatedText('otp', 'OTP');
    final enterOtp = _getTranslatedText('enter_otp_hint', 'Enter OTP');
    final otpSentToAadhaar = _getTranslatedText('otp_sent_to_aadhaar', 'OTP sent to Aadhaar-linked mobile number.\n3 attempts left.');
    final completeVerification = _getTranslatedText('complete_verification', 'Complete Aadhaar OTP Verification');
    final seconds = _getTranslatedText('seconds', 's');

    // Bottom disclaimer
    final disclaimer1 = _getTranslatedText('disclaimer1', 'Tryeat does not collect or store any Aadhaar information. We assure Real-time ID verification & 100% security with 256 bit encryption. By clicking on Send OTP, you consent to sharing your Aadhaar details with ');
    final surepass = _getTranslatedText('surepass', 'Surepass');
    final disclaimer2 = _getTranslatedText('disclaimer2', ' for offline verification purposes and agree to the\n\n');
    final termsConditions = _getTranslatedText('terms_conditions_link', '"terms and conditions"');

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          aadhaarVerification,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final prefs = await SharedPreferences.getInstance();
              Map<String, dynamic> storeData = {};
              try { storeData = json.decode(prefs.getString(PrefKeys.regStoreData) ?? '{}'); } catch (_) {}

              if (!context.mounted) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => SubmitAadhaarScreen(storeData: storeData)),
              );
            }
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),

                  Center(
                    child: SizedBox(
                      height: 140,
                      child: Image.asset(
                        'assets/images/aadhaar.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => const Center(
                          child: Text(
                            'Image Missing: Check pubspec.yaml',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  Center(
                    child: Text(
                      enterAadhaarDetails,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(height: 30),

                  Text(aadhaarNumber, style: const TextStyle(fontSize: 14, color: textGrey)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _aadhaarController,
                    keyboardType: TextInputType.number,
                    enabled: !_isOtpSent,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                      _AadhaarNumberFormatter(),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _isAadhaarValid = value.length == 14;
                      });
                    },
                    style: const TextStyle(fontSize: 16, letterSpacing: 1.5),
                    decoration: InputDecoration(
                      hintText: enterAadhaarHint,
                      hintStyle: const TextStyle(letterSpacing: 0, color: Colors.grey),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.black12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.black26),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    aadhaarLinkedMobile,
                    style: const TextStyle(fontSize: 12, color: textGrey),
                  ),
                  const SizedBox(height: 24),

                  if (!_isOtpSent)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isAadhaarValid ? _handleSendOtp : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: activeBlue,
                          disabledBackgroundColor: disabledGrey,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: Text(
                          sendOtp,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),

                  if (_isOtpSent) ...[
                    Text(otp, style: const TextStyle(fontSize: 14, color: textGrey)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _isOtpValid = value.length == 6;
                        });
                      },
                      style: const TextStyle(fontSize: 16, letterSpacing: 2.0),
                      decoration: InputDecoration(
                        hintText: enterOtp,
                        hintStyle: const TextStyle(letterSpacing: 0, color: Colors.grey),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black26),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            otpSentToAadhaar,
                            style: const TextStyle(fontSize: 12, color: textGrey, height: 1.4),
                          ),
                        ),
                        Text(
                          "$_timerSeconds$seconds",
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isOtpValid ? () async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString(PrefKeys.regScreen, 'pan');
                        } : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: activeBlue,
                          disabledBackgroundColor: disabledGrey,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: Text(
                          completeVerification,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20.0),
            child: RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: const TextStyle(color: Colors.black54, fontSize: 11, height: 1.5),
                children: [
                  TextSpan(text: disclaimer1),
                  TextSpan(text: surepass, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
                  TextSpan(text: disclaimer2),
                  TextSpan(text: termsConditions, style: TextStyle(color: activeBlue, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}

// Custom Formatter to add a space after every 4 digits automatically
class _AadhaarNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    String text = newValue.text.replaceAll(' ', '');
    if (text.isEmpty) return newValue;

    StringBuffer buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      buffer.write(text[i]);
      int nonZeroIndex = i + 1;
      if (nonZeroIndex % 4 == 0 && nonZeroIndex != text.length) {
        buffer.write(' ');
      }
    }

    String formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}








