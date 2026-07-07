import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:geolocator/geolocator.dart'; // Import geolocator to read GPS coordinates
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:url_launcher/url_launcher.dart';

const Color brandGreen = Color(0xFF00C853);
const Color darkBg = Color(0xFF121212);
const Color cardBg = Color(0xFF1E1E1E);


// Assuming you have these colors defined somewhere, if not, here they are:
const Color darkCardBg = Color(0xFF2C2C2C); // Unselected background
const Color selectedCardBg = Color(0xFF1C3A27); // Selected dark green background

class VehicleSelectionScreen extends StatefulWidget {
  final String phoneNumber;
  const VehicleSelectionScreen({super.key, required this.phoneNumber});

  @override
  State<VehicleSelectionScreen> createState() => _VehicleSelectionScreenState();
}

class _VehicleSelectionScreenState extends State<VehicleSelectionScreen> {
  // Setting 'motorcycle' as default selected to match your screenshot
  String? selectedVehicle = 'motorcycle';

  // IMPORTANT: Update the 'image' paths to where your actual assets are stored
  final List<Map<String, dynamic>> vehicles = [
    {
      'id': 'motorcycle',
      'title': 'Motorcycle',
      'image': 'assets/images/Firstimage.png' // Replace with your asset path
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        automaticallyImplyLeading: false,

        backgroundColor: Colors.black,
        title: const Text('Select vehicle', style: TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // The purple circle icon from the screenshot
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Color(0xFF7B51D3),
              shape: BoxShape.circle,
            ),
          ),
          const Icon(Icons.more_vert, color: Colors.white),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: vehicles.length,
              itemBuilder: (context, index) {
                final vehicle = vehicles[index];
                final isSelected = selectedVehicle == vehicle['id'];

                return GestureDetector(
                  onTap: () => setState(() => selectedVehicle = vehicle['id']),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    clipBehavior: Clip.antiAlias, // Ensures the corners of the white container are rounded
                    decoration: BoxDecoration(
                      color: isSelected ? selectedCardBg : darkCardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? brandGreen : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        // TOP HALF: White background with Illustration
                        Container(
                          height: 110,
                          width: double.infinity,
                          color: Colors.white,
                          child: Center(
                            // USING Image.asset INSTEAD OF ICON
                            child: Image.asset(
                              vehicle['image'],
                              fit: BoxFit.contain,
                              // Error builder just in case you haven't added assets yet
                              errorBuilder: (context, error, stackTrace) => const Center(
                                child: Text(
                                  'Image Missing',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // BOTTOM HALF: Dark background with Text and Radio Button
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
                                    style: const TextStyle(
                                      color: Colors.white,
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
                                          color: Colors.grey[400],
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              // Radio Button (Green in both states, just like the image)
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

          // NEXT BUTTON
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: selectedVehicle == null
                    ? null
                    : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CitySelectionScreen(
                        phoneNumber: widget.phoneNumber,
                        vehicle: selectedVehicle!,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandGreen,
                  disabledBackgroundColor: Colors.grey[800],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Next', style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold)),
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
  City? detectedCurrentCity; // Holds the matching city object found from your API
  bool isLoading = true;
  bool isDetectingLocation = true;
  City? selectedCity; // <-- ADD THIS HERE

  String? errorMessage;

  TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initLocationAndCities();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _initLocationAndCities() async {
    // 1. Fetch cities from your API first
    await fetchCities();
    // 2. Detect location and auto-match it with your API list
    await _detectCurrentLocationCity();
  }

// Automatically detects user's location and finds the matching city from your API
// Automatically detects user's location and finds the matching city from your API
  Future<void> _detectCurrentLocationCity() async {
    try {
      if (mounted) {
        setState(() => isDetectingLocation = true);
      }

      // 1. CRITICAL: Check and Request Permissions First
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("Location services are disabled.");
        return; // Exit if GPS is physically turned off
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

      // 2. Fetch Position
      Position? position;
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {}

      position ??= await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // 3. Fetch Data from Nominatim
      final response = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}',
        ),
        headers: {
          'User-Agent': 'TryEatDeliveryApp/1.0',
          'Accept-Language': 'en', // Force English responses to match your API list
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data["address"] as Map<String, dynamic>?;

        if (address != null) {
          print("Full Detected Address: $address");
          bool matchFound = false;

          // 4. SMART MATCHING: Loop through every value Nominatim returned
          for (final city in allCities) {
            String apiCityName = city.cityName.toLowerCase().trim();

            for (final geoValueRaw in address.values) {
              String geoValue = geoValueRaw.toString().toLowerCase().trim();

              // If any part of the Nominatim address matches your API city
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
                break; // Break inner loop
              }
            }
            if (matchFound) break; // Break outer loop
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
              .where((city) => city.status == 1) // Active cities only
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
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Select city', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search your work city',
                hintStyle: const TextStyle(color: Colors.grey),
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

          // Core API Loading state
          if (isLoading)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(
                  color: brandGreen,
                ),
              ),
            ),

          // Error handling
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
                      style: const TextStyle(color: Colors.white),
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
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),

          // Content rendering when API data exists
          if (!isLoading && errorMessage == null)
            Expanded(
              child: Column(
                children: [
                  // DYNAMIC CURRENT LOCATION HEADER
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      'CURRENT LOCATION',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),

                  // State A: A city from your API matches the current location coordinates
                  if (detectedCurrentCity != null)
                    ListTile(
                      leading: const Icon(Icons.my_location, color: brandGreen),
                      title: Text(
                        detectedCurrentCity!.cityName, // Clean API Name
                        style: const TextStyle(
                          color: Colors.white,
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
                  // State B: GPS coordinate processing is still running
                  else if (isDetectingLocation)
                    ListTile(
                      leading: const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: brandGreen),
                      ),
                      title: const Text(
                        'Detecting your location...',
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    )
                  // State C: Finished searching, but your API does not serve this user's current city yet
                  else
                    const ListTile(
                      leading: Icon(Icons.location_off, color: Colors.grey),
                      title: Text(
                        'Location detected outside service areas',
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                      subtitle: Text(
                        'Please select a city manually from the list below',
                        style: TextStyle(color: Colors.white24, fontSize: 11),
                      ),
                    ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.0),
                    child: Text(
                      'ALL CITIES',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),

                  if (filteredCities.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Text(
                          'No cities found',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),

                  if (filteredCities.isNotEmpty)
                    Expanded(
                      child: ListView.separated(
                        itemCount: filteredCities.length,
                        separatorBuilder: (context, index) =>
                        const Divider(color: Colors.grey, height: 1),
                        itemBuilder: (context, index) {
                          final city = filteredCities[index];

                          // Avoid showing the current location city twice on the same screen
                          if (detectedCurrentCity != null && city.id == detectedCurrentCity!.id) {
                            return const SizedBox.shrink();
                          }

                          return ListTile(
                            title: Text(
                              city.cityName,
                              style: const TextStyle(color: Colors.white),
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
                        ),
                        onPressed: selectedCity == null
                            ? null
                            : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StoreSelectionScreen(
                                city: selectedCity!.cityName,
                              ),
                            ),
                          );
                        },
                        child: const Text(
                          "Next",
                          style: TextStyle(color: Colors.white),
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

  @override
  void initState() {
    super.initState();
    _fetchStores();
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

  // --- NEW METHOD FOR HELP BOTTOM SHEET ---
// --- CORRECTED HELP BOTTOM SHEET ---
  void _showHelpBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF2C2C2C),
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

              /// Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Need help?",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.pop(bottomSheetContext);
                    },
                  )
                ],
              ),

              const SizedBox(height: 25),

              /// Phone Icon
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  color: Color(0xff1A1A1A),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.phone_in_talk_outlined,
                  color: Colors.white,
                  size: 38,
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                "Want to call Tryeat support?",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),

              const SizedBox(height: 30),

              Row(
                children: [

                  /// No Button
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Colors.white54,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      child: const Text(
                        "No, don't call",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 15),

                  /// Yes Button
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      onPressed: () async {
                        Navigator.pop(bottomSheetContext);

                        const String supportNumber = "8317211451";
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
                      child: const Text(
                        "Yes, call support",
                        style: TextStyle(
                          color: Colors.black,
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
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Select store', style: TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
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
          const Icon(Icons.more_vert, color: Colors.white),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // TRIGGER BOTTOM SHEET HERE
        onPressed: () => _showHelpBottomSheet(context),
        backgroundColor: brandGreen,
        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
        label: const Text("Help", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,

      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: brandGreen))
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
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search stores in your city',
                        hintStyle: const TextStyle(color: Colors.grey),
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
                                const Text(
                                  "How to Select\nStore?",
                                  style: TextStyle(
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
                        const Expanded(child: Divider(color: Colors.white24, thickness: 1)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0),
                          child: Text(
                            'NEARBY STORES IN ${widget.city.toUpperCase()}',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const Expanded(child: Divider(color: Colors.white24, thickness: 1)),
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
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.stars, color: Colors.white, size: 14),
                                      SizedBox(width: 4),
                                      Text(
                                        "Recommended",
                                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Icon(
                                      isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                      color: isSelected ? brandGreen : Colors.grey,
                                    )
                                  ],
                                ),
                                const SizedBox(height: 8),

                                Text(
                                  store['full_address'] ?? 'Address not available',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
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

// Locate your bottom "Next" button container inside StoreSelectionScreen
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16.0),
            color: Colors.black,
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: selectedStoreId == null
                    ? null
                    : () {
                  // Find the selected store object map from the list
                  final selectedStore = stores.firstWhere((s) => s['id'] == selectedStoreId);

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SubmitAadhaarScreen(storeData: selectedStore),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandGreen,
                  disabledBackgroundColor: Colors.grey[800],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Next',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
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



class SubmitAadhaarScreen extends StatefulWidget {
  final Map<String, dynamic> storeData;

  const SubmitAadhaarScreen({super.key, required this.storeData});

  @override
  State<SubmitAadhaarScreen> createState() => _SubmitAadhaarScreenState();
}

class _SubmitAadhaarScreenState extends State<SubmitAadhaarScreen> {
  bool showFailureBanner = true;

  // --- NEW: EXACT UI MATCH FOR FAILURE DIALOG ---
  void _showFailureDialog() {
    showDialog(
      context: context,
      barrierDismissible: false, // Prevents dismissing by tapping outside
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: const Color(0xFF2C2C2C), // Dark grey background
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Red Exclamation Icon
                Container(
                  width: 65,
                  height: 65,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF4B4B), // Red background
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

                // Error Text
                const Text(
                  "Aadhaar not verified, please\ntry again",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 32),

                // Okay Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext); // Close the dialog
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      "Okay",
                      style: TextStyle(
                        color: Colors.white,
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

  // --- EXACT UI MATCH FOR STORE HELP BOTTOM SHEET ---
  void _showStoreHelpBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF2C2C2C),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) {
        // 🔥 Extract ALL data from API
        String storeName = widget.storeData['store_name'] ?? 'Tryeat Store';
        String fullAddress = widget.storeData['full_address'] ?? 'Address not available';
        String managerName = widget.storeData['store_manager_name'] ?? 'Store Manager';
        String managerPhone = widget.storeData['store_manager_phone'] ?? '';
        String alternatePhone = widget.storeData['store_phone'] ?? '';

        // 🔥 CRITICAL: Extract latitude & longitude from API
        double storeLat = double.tryParse(widget.storeData['latitude']?.toString() ?? '0') ?? 18.59648303;
        double storeLng = double.tryParse(widget.storeData['longitude']?.toString() ?? '0') ?? 73.71798623;

        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Need help?",
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(bottomSheetContext),
                    )
                  ],
                ),
              ),

              const Divider(color: Colors.white24, thickness: 1, height: 1),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Store Name & Address
                    Text(
                      storeName,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      fullAddress,
                      style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                    ),

                    const SizedBox(height: 24),

                    // Store Contact Section
                    const Text(
                      'STORE CONTACT INFORMATION',
                      style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 12),

                    // Store Manager Card
                    if (managerPhone.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                            color: const Color(0xFF454545),
                            borderRadius: BorderRadius.circular(8)
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                "Store Manager: $managerName",
                                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.phone_in_talk, color: brandGreen),
                              onPressed: () => _openDialer(bottomSheetContext, managerPhone),
                            ),
                          ],
                        ),
                      ),

                    // Store Support Card
                    if (alternatePhone.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                            color: const Color(0xFF454545),
                            borderRadius: BorderRadius.circular(8)
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                "Store Support Desk",
                                style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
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

              const Divider(color: Colors.white24, thickness: 1, height: 1),
              const SizedBox(height: 16),

              // 🔥 GO TO STORE BUTTON - OPENS MAP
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text(
                      "Go to Store",
                      style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold),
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

// 🔥 OPEN GOOGLE MAPS WITH NAVIGATION TO STORE
  void _openStoreMap(double lat, double lng, String storeName) async {
    // URL-encode store name for better display
    String encodedStoreName = Uri.encodeComponent(storeName);

    // Google Maps URL with destination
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
        // Fallback to browser
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      // Error handling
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

  void _showMapOptions(BuildContext context, double lat, double lng, String storeName) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose Navigation App',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.map, color: Colors.blue),
                title: const Text('Open in Google Maps'),
                onTap: () {
                  Navigator.pop(context);
                  _openStoreMap(lat, lng, storeName);
                },
              ),
              ListTile(
                leading: const Icon(Icons.map, color: Colors.green),
                title: const Text('Open in Waze'),
                onTap: () {
                  Navigator.pop(context);
                  _openWaze(lat, lng);
                },
              ),
            ],
          ),
        );
      },
    );
  }

// 🔥 OPEN WAZE
  void _openWaze(double lat, double lng) async {
    final String wazeUrl = 'waze://?ll=$lat,$lng&navigate=yes';
    final Uri uri = Uri.parse(wazeUrl);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback to browser Waze
        final String wazeWebUrl = 'https://www.waze.com/ul?ll=$lat,$lng&navigate=yes';
        await launchUrl(Uri.parse(wazeWebUrl));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waze not installed. Opening Google Maps...')),
      );
      _openStoreMap(lat, lng, 'Store');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Submit Aadhaar', style: TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: Color(0xFF5E4B8A), shape: BoxShape.circle),
          ),
          const Icon(Icons.more_vert, color: Colors.white),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStoreHelpBottomSheet(context),
        backgroundColor: brandGreen,
        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
        label: const Text("Help", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Column(
        children: [
          if (showFailureBanner)
          // Container was commented out by you
          // ...
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(color: const Color(0xFFFFDE59), borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "How to Verify\nAadhaar Card?",
                                    style: TextStyle(color: Colors.black, fontSize: 22, fontWeight: FontWeight.bold, height: 1.2),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: const Color(0xFF2C3240), borderRadius: BorderRadius.circular(4)),
                                    child: const Text("1m 5s", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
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
                                decoration: BoxDecoration(color: const Color(0xFFE3F2FD), borderRadius: BorderRadius.circular(8)),
                                child: const Center(child: Icon(Icons.account_box, size: 45, color: Colors.blueGrey)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Row(
                        children: [
                          Expanded(child: Divider(color: Colors.white24, thickness: 1)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12.0),
                            child: Text(
                              'BENEFITS OF AADHAAR',
                              style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                            ),
                          ),
                          Expanded(child: Divider(color: Colors.white24, thickness: 1)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12, width: 1),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.check_circle_outlined, color: brandGreen, size: 24),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("ID verification time", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                  SizedBox(height: 4),
                                  Text("Without Aadhaar", style: TextStyle(color: Colors.grey, fontSize: 13)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text("5 Minutes", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                SizedBox(height: 4),
                                Text("2-3 days", style: TextStyle(color: Colors.grey, fontSize: 13)),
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
            color: Colors.black,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    // 🔥 UPDATED LOGIC HERE: Wait for return, then show pop-up
                    onPressed: () async {
                      // Navigate to the Verification Screen and wait for it to pop back
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AadhaarVerificationScreen(),
                        ),
                      );

                      // Show the failure dialog one time when coming back
                      if (mounted) {
                        _showFailureDialog();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text(
                      'Verify your Aadhaar',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () {},
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      'Skip Aadhaar verification',
                      style: TextStyle(color: brandGreen, fontSize: 15, fontWeight: FontWeight.bold),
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
}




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

  @override
  void dispose() {
    _aadhaarController.dispose();
    _otpController.dispose();
    _timer?.cancel();
    super.dispose();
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
    // Hide keyboard
    FocusScope.of(context).unfocus();

    setState(() {
      _isOtpSent = true;
    });
    _startTimer();
  }

  @override
  @override
  Widget build(BuildContext context) {
    // Colors matching your design
    const Color activeBlue = Color(0xFF3354F4);
    const Color disabledGrey = Color(0xFFBDBDBD);
    const Color textGrey = Color(0xFF757575);

    return Scaffold(
      backgroundColor: Colors.white, // Body is white
      appBar: AppBar(
        backgroundColor: Colors.black, // AppBar is black
        title: const Text('Aadhaar verification', style: TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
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

                  // 1. Top Illustration (Updated to use actual image asset)
                  Center(
                    child: SizedBox(
                      height: 140, // Adjust height as needed
                      child: Image.asset(
                        'assets/images/aadhaar.png', // Ensure this path matches your asset folder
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

                  // 2. Title
                  const Center(
                    child: Text(
                      "Enter Aadhaar details for verification",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // 3. Aadhaar Input Field
                  const Text("Aadhaar number", style: TextStyle(fontSize: 14, color: textGrey)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _aadhaarController,
                    keyboardType: TextInputType.number,
                    enabled: !_isOtpSent, // Disable editing if OTP is sent
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                      _AadhaarNumberFormatter(), // Custom formatter defined below
                    ],
                    onChanged: (value) {
                      setState(() {
                        // 12 digits + 2 spaces = length of 14
                        _isAadhaarValid = value.length == 14;
                      });
                    },
                    style: const TextStyle(fontSize: 16, letterSpacing: 1.5),
                    decoration: InputDecoration(
                      hintText: 'Enter your 12-digit Aadhaar number',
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
                  const Text(
                    "Aadhaar ID should be linked to your mobile number.",
                    style: TextStyle(fontSize: 12, color: textGrey),
                  ),
                  const SizedBox(height: 24),

                  // 4. Send OTP Button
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
                        child: const Text(
                          "Send OTP",
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),

                  // 5. OTP Section (Shows only after clicking Send OTP)
                  if (_isOtpSent) ...[
                    const Text("OTP", style: TextStyle(fontSize: 14, color: textGrey)),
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
                          _isOtpValid = value.length == 6; // Assuming 6 digit OTP
                        });
                      },
                      style: const TextStyle(fontSize: 16, letterSpacing: 2.0),
                      decoration: InputDecoration(
                        hintText: 'Enter OTP',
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

                    // OTP Status Text
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(
                          child: Text(
                            "OTP sent to Aadhaar-linked mobile number.\n3 attempts left.",
                            style: TextStyle(fontSize: 12, color: textGrey, height: 1.4),
                          ),
                        ),
                        Text(
                          "${_timerSeconds}s",
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Complete Verification Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isOtpValid ? () {
                          // Handle OTP verification success
                          print("OTP Verified!");
                        } : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: activeBlue,
                          disabledBackgroundColor: disabledGrey,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        child: const Text(
                          "Complete Aadhaar OTP Verification",
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 6. Bottom Disclaimer Text
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: RichText(
              textAlign: TextAlign.center,
              text: const TextSpan(
                style: TextStyle(color: Colors.black54, fontSize: 11, height: 1.5),
                children: [
                  TextSpan(text: "Tryeat does not collect or store any Aadhaar information. We assure Real-time ID verification & 100% security with 256 bit encryption. By clicking on Send OTP, you consent to sharing your Aadhaar details with "),
                  TextSpan(text: "Surepass", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
                  TextSpan(text: " for offline verification purposes and agree to the\n\n"),
                  TextSpan(text: "\"terms and conditions\"", style: TextStyle(color: activeBlue, fontWeight: FontWeight.w500)),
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
      // Add a space after every 4th digit, except at the very end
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









