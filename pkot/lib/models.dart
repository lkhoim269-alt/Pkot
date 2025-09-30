class FloodReport {
  final String id;
  final double lat;
  final double lng;
  final double severity; // 0..1
  final int? depthCm;
  final DateTime ts;
  FloodReport({required this.id, required this.lat, required this.lng, required this.severity, this.depthCm, required this.ts});
  factory FloodReport.fromJson(Map<String,dynamic> j) => FloodReport(
    id: j['id'],
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    severity: (j['severity'] as num).toDouble(),
    depthCm: j['depth_cm'] == null ? null : (j['depth_cm'] as num).toInt(),
    ts: DateTime.parse(j['ts'])
  );
}

class RouteAlt {
  final List<List<double>> coords; // [ [lng,lat], ... ]
  final double distanceKm;
  final double durationMin;
  RouteAlt({required this.coords, required this.distanceKm, required this.durationMin});
}