
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../models/parking_area.dart';
import '../data/parking_store.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'parking_spaces_screen.dart';

// Temporary parking data



class ParkingMapScreen extends StatefulWidget {
  final VoidCallback? onOpenMyParking;

  const ParkingMapScreen({
    super.key,
    this.onOpenMyParking,
  });


  @override
  State<ParkingMapScreen> createState() =>
      _ParkingMapScreenState();
}

class _ParkingMapScreenState extends State<ParkingMapScreen> {
  final MapController mapController = MapController();

  LatLng? userLocation;
  bool isLoadingLocation = false;

  // Demo coordinates, not actual campus parking locations
  
List<ParkingArea> get parkingAreas => parkingStore.areas;


  // Get the user's current GPS location
  Future<void> getUserLocation() async {
    if (isLoadingLocation) return;

    setState(() {
      isLoadingLocation = true;
    });

    try {
      // Check whether location services are enabled
      bool serviceEnabled =
          await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception(
          'Location services are disabled. '
          'Please enable location in device settings.',
        );
      }

      // Check location permission
      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception('Location permission was denied.');
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission is permanently denied. '
          'Enable it in app settings.',
        );
      }

      // Get current position
      final Position position =
          await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );

      if (!mounted) return;

      final LatLng location = LatLng(
        position.latitude,
        position.longitude,
      );

      setState(() {
        userLocation = location;
      });

      // Move the map to the user's location
      mapController.move(location, 16);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is Exception
                ? e.toString().replaceFirst('Exception: ', '')
                : 'Unable to get your location: $e',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoadingLocation = false;
        });
      }
    }
  }

  // Find the nearest available parking area
  Future<void> findNearestParking() async {

    // Step 1: Get GPS location if we don't have it
    if (userLocation == null) {
      await getUserLocation();
    }

    if (!mounted || userLocation == null) return;

    // Step 2: Exclude full parking areas
    final availableAreas = parkingAreas
        .where((area) => area.available > 0)
        .toList();

    if (availableAreas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No available parking spaces found.'),
        ),
      );
      return;
    }

    // Step 3: Find the nearest available area
    ParkingArea nearestArea = availableAreas.first;
    double shortestDistance = double.infinity;

    for (final area in availableAreas) {
      final distance = Geolocator.distanceBetween(
        userLocation!.latitude,
        userLocation!.longitude,
        area.coordinates.latitude,
        area.coordinates.longitude,
      );

      if (distance < shortestDistance) {
        shortestDistance = distance;
        nearestArea = area;
      }
    }

    // Step 4: Move the map to the nearest parking area
    mapController.move(
      nearestArea.coordinates,
      16,
    );

    // Step 5: Display the result
    showParkingDetails(nearestArea);
  }

  // Find the nearest available parking area
  

  // ADD THE NEW FUNCTION HERE
 

Future<void> allocateParking(ParkingArea area) async {
  if (area.available <= 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sorry, this parking area is full!'),
      ),
    );
    return;
  }

  try {
    // Request allocation from the Supabase server
    await Supabase.instance.client.rpc(
      'allocate_parking',
      params: {'p_area_id': area.id},
    );

    // Reload parking data from the database
    await parkingStore.loadParkingAreas();

    if (!mounted) return;

    // Refresh map markers
    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Parking successfully allocated in ${area.name}!',
        ),
        backgroundColor: Colors.green,
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Allocation failed: $error'),
        duration: const Duration(seconds: 6),
      ),
    );
  }
}

Future<void> openParkingDirections(ParkingArea area) async {
  final destination =
      '${area.coordinates.latitude},'
      '${area.coordinates.longitude}';

  final url = Uri.https(
    'www.google.com',
    '/maps/dir/',
    {
      'api': '1',
      'destination': destination,
      'travelmode': 'driving',
    },
  );

  try {
    final success = await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
    );

    if (!success) {
      throw Exception('Could not open directions.');
    }
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Unable to open Google Maps: $error'),
      ),
    );
  }
}

Future<void> showMyParking() async {
  try {
    final userId =
        Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please sign in first.');
    }

    // Find the current user's allocation
    final allocation = await Supabase.instance.client
        .from('allocations')
.select('area_id, spot_id')        .eq('user_id', userId)
        .maybeSingle();

    if (!mounted) return;

    if (allocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have no active parking allocation.'),
        ),
      );
      return;
    }

    final areaId = allocation['area_id'] as String;
final spotId = allocation['spot_id'] as String?;
    // Find the matching parking area
    final area = parkingStore.areas.firstWhere(
      (item) => item.id == areaId,
    );

    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Parking',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 16),

                Text(
                  area.name,
                  style: const TextStyle(fontSize: 18),
                ),

                const SizedBox(height: 8),

                Text(
                  area.location,
                  style: const TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 12),

                
if (spotId != null) ...[
  const SizedBox(height: 12),

  Text(
    'Parking Space: $spotId',
    style: const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
      color: Color(0xFF2563EB),
    ),
  ),
] else ...[
  const SizedBox(height: 12),

  const Text(
    'No specific space assigned',
    style: TextStyle(color: Colors.grey),
  ),
],

const SizedBox(height: 12),

const Text(
  'Status: Allocated',
  style: TextStyle(
    color: Colors.green,
    fontWeight: FontWeight.bold,
  ),
),


                const SizedBox(height: 24),

SizedBox(
  width: double.infinity,
  height: 50,
  child: ElevatedButton.icon(
    onPressed: () => openParkingDirections(area),
    icon: const Icon(Icons.directions_car),
    label: const Text('Get Directions'),
    style: ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF2563EB),
      foregroundColor: Colors.white,
    ),
  ),
),

const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      cancelParking();
                    },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel Allocation'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not load parking: $error'),
      ),
    );
  }
}


Future<void> cancelParking() async {
  try {
    // Cancel allocation on the server
    await Supabase.instance.client.rpc(
      'cancel_parking',
    );

    // Reload updated parking availability
    await parkingStore.loadParkingAreas();

    if (!mounted) return;

    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Parking allocation cancelled successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cancellation failed: $error'),
        duration: const Duration(seconds: 6),
      ),
    );
  }
}





  


  // Parking details bottom sheet
  void showParkingDetails(ParkingArea area) {
    final bool isAvailable = area.available > 0;

    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  area.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  area.location,
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),
                Text(
                  '${area.available} / ${area.total} spaces available',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 12),
                Text(
                  isAvailable ? 'Available' : 'Full',
                  style: TextStyle(
                    color: isAvailable
                        ? Colors.green
                        : Colors.red,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                   


onPressed: isAvailable
    ? () {
        Navigator.pop(sheetContext);

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ParkingSpacesScreen(
              areaId: area.id,
              areaName: area.name,
            ),
          ),
        );
      }
    : null,



                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Choose Parking Space'),
                  ),
                ),

const SizedBox(height: 10),

SizedBox(
  width: double.infinity,
  child: OutlinedButton.icon(
    onPressed: () {
      Navigator.pop(sheetContext);

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ParkingSpacesScreen(
            areaId: area.id,
            areaName: area.name,
          ),
        ),
      );
    },
    icon: const Icon(Icons.grid_view),
    label: const Text('View Individual Spaces'),
  ),
),

              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          'Parking Map',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
      ),

      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: mapController,
              options: const MapOptions(
                initialCenter: LatLng(27.09, 49.57),
initialZoom: 12,
                minZoom: 3,
                maxZoom: 19,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName:
                      'com.example.smart_parking',
                ),

                // Parking markers
                MarkerLayer(
                  markers: parkingAreas.map((area) {
                    final bool available =
                        area.available > 0;

                    return Marker(
                      point: area.coordinates,
                      width: 55,
                      height: 55,
                      child: GestureDetector(
                        onTap: () => showParkingDetails(area),
                        child: Container(
                          decoration: BoxDecoration(
                            color: available
                                ? Colors.green
                                : Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.local_parking,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                // User location marker
                if (userLocation != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: userLocation!,
                        width: 45,
                        height: 45,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 4,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.person_pin_circle,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ],
                  ),

                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution(
                      'OpenStreetMap contributors',
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Bottom panel
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Find Available Parking',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'View parking areas or find your location.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),

                // GPS button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: isLoadingLocation
                        ? null
                        : getUserLocation,
                    icon: isLoadingLocation
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.my_location),
                    label: Text(
                      isLoadingLocation
                          ? 'Locating...'
                          : 'My Location',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                
              // Search parking button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: isLoadingLocation
                      ? null
                      : findNearestParking,
                  icon: const Icon(Icons.search),
                  label: const Text('Search Parking'),
                ),
              ),

              const SizedBox(height: 10),

              // My Parking button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: widget.onOpenMyParking ?? showMyParking,
                  icon: const Icon(Icons.local_parking),
                  label: const Text('My Parking'),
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
