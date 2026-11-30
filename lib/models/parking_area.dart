
import 'package:latlong2/latlong.dart';

class ParkingArea {
  final String id;
  final String name;
  final String location;
  final LatLng coordinates;
  int available;
  final int total;

  ParkingArea({
    required this.id,
    required this.name,
    required this.location,
    required this.coordinates,
    required this.available,
    required this.total,
  });
}
