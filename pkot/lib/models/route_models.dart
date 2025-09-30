import 'package:google_maps_flutter/google_maps_flutter.dart';

class GRoute {
  final List<LatLng> polyline;
  final int? durationSec;
  final int? durationInTrafficSec;
  final String? summary;

  GRoute({
    required this.polyline,
    required this.durationSec,
    required this.durationInTrafficSec,
    required this.summary,
  });
}
