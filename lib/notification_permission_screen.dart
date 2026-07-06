import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart'; // Import geolocator to read GPS coordinates
import 'package:http/http.dart' as http;
import 'dart:convert';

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


// Assuming you have these defined globally in your app.
// If not, keep these local constants:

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
        onPressed: () {},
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

                                // Strictly using API full_address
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
                  print("Proceed to Next Step!");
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