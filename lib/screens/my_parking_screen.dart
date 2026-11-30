
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/parking_store.dart';
import '../models/parking_area.dart';

class MyParkingScreen extends StatefulWidget {
  const MyParkingScreen({super.key});

  @override
  State<MyParkingScreen> createState() =>
      _MyParkingScreenState();
}

class _MyParkingScreenState extends State<MyParkingScreen> {
  late Future<Map<String, dynamic>?> allocationFuture;
  bool isCancelling = false;

  @override
  void initState() {
    super.initState();
    allocationFuture = fetchAllocation();
  }

  Future<Map<String, dynamic>?> fetchAllocation() async {
    final userId =
        Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please sign in first.');
    }

    return await Supabase.instance.client
        .from('allocations')
        .select('area_id, spot_id, allocated_at')
        .eq('user_id', userId)
        .maybeSingle();
  }

  Future<void> refreshAllocation() async {
    setState(() {
      allocationFuture = fetchAllocation();
    });

    try {
      await allocationFuture;
    } catch (_) {
      // FutureBuilder displays the error.
    }
  }

  Future<void> openDirections(ParkingArea area) async {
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
      final opened = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );

      if (!opened) {
        throw Exception('Could not open directions');
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Directions failed: $error'),
        ),
      );
    }
  }

  Future<void> cancelAllocation() async {
    if (isCancelling) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Parking?'),
        content: const Text(
          'This will release your reserved parking space.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Keep Parking'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Cancel Allocation'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      isCancelling = true;
    });

    try {
      await Supabase.instance.client.rpc('cancel_parking');

      if (!mounted) return;

      // Refresh the reservation first.
      await refreshAllocation();

      // Refresh Home Screen and Map availability.
      try {
        await parkingStore.loadParkingAreas();
      } catch (error) {
        debugPrint('Availability refresh failed: $error');
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Parking allocation cancelled!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cancellation failed: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isCancelling = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          'My Parking',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: refreshAllocation,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh reservation',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refreshAllocation,
        child: FutureBuilder<Map<String, dynamic>?>(
          future: allocationFuture,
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
                  const Icon(Icons.error_outline, size: 50),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text('Could not load reservation.'),
                  ),
                  TextButton(
                    onPressed: refreshAllocation,
                    child: const Text('Try Again'),
                  ),
                ],
              );
            }

            final allocation = snapshot.data;

            // No reservation
            if (allocation == null) {
              return ListView(
                children: const [
                  SizedBox(height: 140),
                  Icon(
                    Icons.local_parking_outlined,
                    size: 75,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 20),
                  Center(
                    child: Text(
                      'No Active Reservation',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Find a parking space using the Map tab.',
                    ),
                  ),
                ],
              );
            }

            final areaId = allocation['area_id'] as String;
            final spotId = allocation['spot_id'] as String?;

            ParkingArea? area;

            for (final item in parkingStore.areas) {
              if (item.id == areaId) {
                area = item;
                break;
              }
            }

            if (area == null) {
              return const Center(
                child: Text('Parking area not found.'),
              );
            }

            final selectedArea = area;

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: Colors.green,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Active Reservation',
                            style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      Center(
                        child: Column(
                          children: [
                            const Icon(
                              Icons.local_parking,
                              color: Color(0xFF2563EB),
                              size: 65,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              spotId ?? 'Area Reservation',
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      Text(
                        selectedArea.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        selectedArea.location,
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 16),

                      if (allocation['allocated_at'] != null)
                        Text(
                          'Reserved: ${DateTime.parse(
                            allocation['allocated_at'] as String,
                          ).toLocal().toString().substring(0, 16)}',
                          style: const TextStyle(
                            color: Colors.grey,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        openDirections(selectedArea),
                    icon: const Icon(Icons.directions_car),
                    label: const Text('Get Directions'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed:
                        isCancelling ? null : cancelAllocation,
                    icon: const Icon(Icons.cancel_outlined),
                    label: Text(
                      isCancelling
                          ? 'Cancelling...'
                          : 'Cancel Allocation',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
