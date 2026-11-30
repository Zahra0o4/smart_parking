
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/parking_store.dart';


class ParkingSpacesScreen extends StatefulWidget {
  final String areaId;
  final String areaName;

  const ParkingSpacesScreen({
    super.key,
    required this.areaId,
    required this.areaName,
  });

  @override
  State<ParkingSpacesScreen> createState() =>
      _ParkingSpacesScreenState();
}

class _ParkingSpacesScreenState extends State<ParkingSpacesScreen> {
  late Future<List<Map<String, dynamic>>> spotsFuture;

RealtimeChannel? _spotsChannel;


@override
void dispose() {
  final channel = _spotsChannel;

  if (channel != null) {
    Supabase.instance.client.removeChannel(channel);
  }

  super.dispose();
}

  
@override
void initState() {
  super.initState();
  loadSpots();

  // Listen for changes to parking spaces in this area
  _spotsChannel = Supabase.instance.client
      .channel('parking-spots-${widget.areaId}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'parking_spots',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'area_id',
          value: widget.areaId,
        ),
        callback: (payload) {
          if (!mounted) return;

          // Reload spaces automatically
          setState(() {
            loadSpots();
          });
        },
      )
      .subscribe();
}


  void loadSpots() {
    spotsFuture = fetchSpots();
  }

  // Read individual parking spaces from Supabase
  Future<List<Map<String, dynamic>>> fetchSpots() async {
    final data = await Supabase.instance.client
        .from('parking_spots')
        .select('id, spot_number, sensor_occupied, allocated_to')
        .eq('area_id', widget.areaId)
        .order('spot_number');

    return List<Map<String, dynamic>>.from(data);
  }

  // Refresh the displayed spaces
  Future<void> refreshSpots() async {
    setState(() {
      loadSpots();
    });

    try {
      await spotsFuture;
    } catch (_) {
      // FutureBuilder displays the error.
    }
  }

  String getStatus(Map<String, dynamic> spot) {
    if (spot['allocated_to'] != null) {
      return 'Reserved';
    }

    if (spot['sensor_occupied'] == true) {
      return 'Occupied';
    }

    if (spot['sensor_occupied'] == false) {
      return 'Available';
    }

    return 'Unknown';
  }

  Color statusColor(String status) {
    switch (status) {
      case 'Reserved':
        return Colors.blue;
      case 'Occupied':
        return Colors.red;
      case 'Available':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

Future<void> allocateSpecificSpot(
  Map<String, dynamic> spot,
) async {
  try {
    // Ask Supabase to reserve this specific space
    final assignedSpot = await Supabase.instance.client.rpc(
      'allocate_specific_spot',
      params: {'p_spot_id': spot['id']},
    );

    // Refresh parking availability
    await parkingStore.loadParkingAreas();

    if (!mounted) return;

    // Refresh the numbered parking spaces
    setState(() {
      loadSpots();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Parking Space $assignedSpot allocated successfully!',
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

  void showSpotDetails(Map<String, dynamic> spot) {
    final status = getStatus(spot);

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
                  'Parking Space ${spot['id']}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Status: $status',
                  style: TextStyle(
                    color: statusColor(status),
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 12),
                
const Text(
  'Select this parking space to reserve it.',
  style: TextStyle(color: Colors.grey),
),

                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Close'),
                  ),
                ),

if (status == 'Available') ...[
  SizedBox(
    width: double.infinity,
    child: ElevatedButton(
      onPressed: () {
        Navigator.pop(sheetContext);
        allocateSpecificSpot(spot);
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      child: const Text('Select This Space'),
    ),
  ),
  const SizedBox(height: 10),
],

              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.areaName),
        backgroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: refreshSpots,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: spotsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 100),
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text('Could not load parking spaces.'),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: refreshSpots,
                      child: const Text('Try Again'),
                    ),
                  ),
                ],
              );
            }

            final spots = snapshot.data ?? [];

            if (spots.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(
                    child: Text('No parking spaces found.'),
                  ),
                ],
              );
            }

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  '${spots.length} Parking Spaces',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Tap a space to view its details.',
                  style: TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Grey = Unknown   Green = Available\n'
                  'Red = Occupied   Blue = Reserved',
                  style: TextStyle(fontSize: 12),
                ),

                const SizedBox(height: 20),

                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.1,
                  ),
                  itemCount: spots.length,
                  itemBuilder: (context, index) {
                    final spot = spots[index];
                    final status = getStatus(spot);
                    final color = statusColor(status);

                    return InkWell(
                      onTap: () => showSpotDetails(spot),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: color,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.local_parking,
                              color: color,
                              size: 30,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              spot['id'] as String,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              status,
                              style: TextStyle(
                                fontSize: 12,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
