
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState
    extends State<NotificationsScreen> {

  late Future<Map<String, dynamic>> notificationsFuture;

  @override
  void initState() {
    super.initState();
    notificationsFuture = loadNotifications();
  }

  // Get current parking updates from Supabase
  Future<Map<String, dynamic>> loadNotifications() async {
    final supabase = Supabase.instance.client;
    final userId = supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please sign in first.');
    }

    // Get the current user's reservation
    final allocation = await supabase
        .from('allocations')
        .select('area_id, spot_id')
        .eq('user_id', userId)
        .maybeSingle();

    // Get current parking availability
    final areas = await supabase
        .from('parking_areas')
        .select('id, name, available')
        .order('id');

    return {
      'allocation': allocation,
      'areas': areas,
    };
  }

  // Refresh notifications
  Future<void> refreshNotifications() async {
    setState(() {
      notificationsFuture = loadNotifications();
    });

    try {
      await notificationsFuture;
    } catch (_) {
      // FutureBuilder displays the error.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: refreshNotifications,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: refreshNotifications,
        child: FutureBuilder<Map<String, dynamic>>(
          future: notificationsFuture,
          builder: (context, snapshot) {

            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 100),
                  const Icon(
                    Icons.error_outline,
                    size: 50,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'Could not load notifications.',
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: refreshNotifications,
                      child: const Text('Try Again'),
                    ),
                  ),
                ],
              );
            }

            final data = snapshot.data!;
            final allocation = data['allocation']
                as Map<String, dynamic>?;

            final areas = List<Map<String, dynamic>>.from(
              data['areas'] as List,
            );

            // Find full parking areas
            final fullAreas = areas.where(
              (area) => (area['available'] as int) == 0,
            ).toList();

            // Find the name of the reserved area
            String reservedAreaName = 'Parking Area';

            if (allocation != null) {
              for (final area in areas) {
                if (area['id'] == allocation['area_id']) {
                  reservedAreaName = area['name'] as String;
                  break;
                }
              }
            }

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [

                const Text(
                  'Parking Updates',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Current reservation and parking availability.',
                  style: TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 20),

                // Reservation notification
                if (allocation != null)
                  notificationCard(
                    icon: Icons.check_circle,
                    color: Colors.green,
                    title: 'Active Reservation',
                    message: allocation['spot_id'] != null
                        ? 'Parking Space ${allocation['spot_id']} '
                          'is reserved for you.'
                        : 'You have an active parking '
                          'area reservation.',
                    subtitle: reservedAreaName,
                  ),

                // Full parking notifications
                ...fullAreas.map(
                  (area) => notificationCard(
                    icon: Icons.warning_amber_rounded,
                    color: Colors.red,
                    title: 'Parking Area Full',
                    message:
                        '${area['name']} currently has '
                        'no available parking spaces.',
                    subtitle: 'Availability Alert',
                  ),
                ),

                // Empty notification state
                if (allocation == null && fullAreas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Column(
                      children: [
                        Icon(
                          Icons.notifications_none,
                          size: 70,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No Current Notifications',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'You are all caught up!',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // Reusable notification card
  Widget notificationCard({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
    required String subtitle,
  }) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 30),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(message),

                  const SizedBox(height: 8),

                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
