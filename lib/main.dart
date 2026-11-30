
import 'package:flutter/material.dart';
import 'screens/parking_map_screen.dart';
import 'data/parking_store.dart';
import 'package:flutter/material.dart';
import 'screens/parking_map_screen.dart';
import 'data/parking_store.dart';
import 'services/supabase_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/parking_spaces_screen.dart';
import 'screens/my_parking_screen.dart';
import 'screens/notifications_screen.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://xqplnokpjaklwvvztzyp.supabase.co',
    publishableKey: 'sb_publishable_sjy-AQEZUPC9aHM1whZCJQ_DxVM-tj8',
  );
await testSupabaseConnection();

// Sign in anonymously if there is no existing session
final supabase = Supabase.instance.client;

if (supabase.auth.currentUser == null) {
  await supabase.auth.signInAnonymously();
}

// Load real parking information
await parkingStore.loadParkingAreas();
// Start listening for database changes
parkingStore.startRealtime();

  runApp(const SmartParkingApp());
}


class SmartParkingApp extends StatelessWidget {
  const SmartParkingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Parking',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      

home: const MainNavigationScreen(),


    );
  }
}


class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() =>
      _MainNavigationScreenState();
}

class _MainNavigationScreenState
    extends State<MainNavigationScreen> {
  int selectedIndex = 0;
  int myParkingVisit = 0;

  void changeTab(int index) {
    if (index == selectedIndex && index != 2) return;

    setState(() {
      selectedIndex = index;

      // Reload My Parking whenever we enter its tab
      if (index == 2) {
        myParkingVisit++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedBuilder(
        animation: parkingStore,
        builder: (context, child) {
          return IndexedStack(
            index: selectedIndex,
            children: [
              HomeScreen(
                onOpenMap: () => changeTab(1),
              ),
              ParkingMapScreen(
                onOpenMyParking: () => changeTab(2),
              ),
              MyParkingScreen(
                key: ValueKey(myParkingVisit),
              ),
            ],
          );
        },
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: changeTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_parking_outlined),
            selectedIcon: Icon(Icons.local_parking),
            label: 'My Parking',
          ),
        ],
      ),
    );
  }
}



class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenMap;

  const HomeScreen({
    super.key,
    required this.onOpenMap,
  });


  // Temporary sample data.
  // Later, this will come from our database.
  
List<Map<String, dynamic>> get parkingAreas =>
    parkingStore.areas.map((area) {
      return {
        'id': area.id,
        'name': area.name,
        'location': area.location,
        'available': area.available,
        'total': area.total,
      };
    }).toList();


  void showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This feature will be added soon!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int totalSpaces = parkingAreas.fold(
      0,
      (sum, area) => sum + (area['total'] as int),
    );

    final int availableSpaces = parkingAreas.fold(
      0,
      (sum, area) => sum + (area['available'] as int),
    );

    final int occupiedSpaces = totalSpaces - availableSpaces;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Smart Parking',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            
onPressed: () {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => const NotificationsScreen(),
    ),
  );
},

            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome section
            const Text(
              'Welcome! 👋',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Find your perfect parking spot on campus.',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 25),

            // Parking availability summary
            const Text(
              'Parking Overview',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),

            Row(
              children: [
                Expanded(
                  child: statusCard(
                    'Available',
                    availableSpaces.toString(),
                    Icons.check_circle_outline,
                    Colors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: statusCard(
                    'Occupied',
                    occupiedSpaces.toString(),
                    Icons.directions_car,
                    Colors.red,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 25),

            // Find parking button
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                
onPressed: onOpenMap,

icon: const Icon(Icons.location_on),
                label: const Text(
                  'Find Nearest Parking',
                  style: TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            const Text(
              'Nearby Parking Areas',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),

            // Parking area cards
            ...parkingAreas.map((area) {
              final int available = area['available'] as int;
              final bool hasSpaces = available > 0;

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                color: Colors.white,
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.local_parking,
                            color: Color(0xFF2563EB),
                            size: 30,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              area['name'] as String,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            hasSpaces ? 'Available' : 'Full',
                            style: TextStyle(
                              color: hasSpaces
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      Text(
                        area['location'] as String,
                        style: const TextStyle(color: Colors.grey),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        '$available / ${area['total']} spaces available',
                      ),

                      const SizedBox(height: 12),

                      LinearProgressIndicator(
                        value: available / (area['total'] as int),
                        backgroundColor: Colors.grey.shade200,
                        color: hasSpaces ? Colors.green : Colors.red,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(8),
                      ),

                      const SizedBox(height: 12),

                      
Align(
  alignment: Alignment.centerRight,
  child: TextButton(
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ParkingSpacesScreen(
            areaId: area['id'] as String,
            areaName: area['name'] as String,
          ),
        ),
      );
    },
    child: const Text('View Spaces →'),
  ),
),

                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
       // Bottom Navigation Bar
      
    );
  }

  // Reusable card for parking statistics
  Widget statusCard(
    String title,
    String count,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 10),
          Text(
            count,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 5),
          Text(title),
        ],
      ),
    );
  }
}
