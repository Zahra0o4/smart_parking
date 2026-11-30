
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../models/parking_area.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ParkingStore extends ChangeNotifier {
  

RealtimeChannel? _parkingChannel;

  int version = 0;

  final List<ParkingArea> areas = [
    ParkingArea(
      id: 'A',
      name: 'Parking Area A',
      location: 'Near Main Entrance',
      coordinates: const LatLng(27.010, 49.660),
      available: 12,
      total: 30,
    ),
    ParkingArea(
      id: 'B',
      name: 'Parking Area B',
      location: 'Near College Building',
      coordinates: const LatLng(27.016, 49.675),
      available: 8,
      total: 25,
    ),
    ParkingArea(
      id: 'C',
      name: 'Parking Area C',
      location: 'Near Library',
      coordinates: const LatLng(27.000, 49.645),
      available: 0,
      total: 20,
    ),
  ];

  bool allocate(ParkingArea area) {
    if (!areas.contains(area) || area.available <= 0) {
      return false;
    }

    area.available--;
    version++;
    notifyListeners();

    return true;
  }

Future<void> loadParkingAreas() async {
  // Fetch the latest parking data from Supabase
  final data = await Supabase.instance.client
      .from('parking_areas')
      .select()
      .order('id');

  final updatedAreas = data.map((row) {
    return ParkingArea(
      id: row['id'] as String,
      name: row['name'] as String,
      location: row['location'] as String,
      coordinates: LatLng(
        (row['latitude'] as num).toDouble(),
        (row['longitude'] as num).toDouble(),
      ),
      available: row['available'] as int,
      total: row['total'] as int,
    );
  }).toList();

  // Replace temporary data with server data
  areas
    ..clear()
    ..addAll(updatedAreas);

  version++;
  notifyListeners();
}

void startRealtime() {
  // Avoid creating duplicate subscriptions
  if (_parkingChannel != null) return;

  _parkingChannel = Supabase.instance.client
      .channel('parking-areas-live')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'parking_areas',
        callback: (payload) async {
          try {
            // Fetch the newest data from Supabase
            await loadParkingAreas();
          } catch (error) {
            debugPrint('Realtime refresh failed: $error');
          }
        },
      )
      .subscribe();
}


}

// One shared instance for the application
final parkingStore = ParkingStore();
