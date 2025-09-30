import 'package:google_maps_flutter/google_maps_flutter.dart';

class FloodSegment {
  final String? id;
  final LatLng a;
  final LatLng b;
  final int severity; // 1..3
  final double? rainThresholdMmPerHr;
  final bool isActive;
  final double? rainNowMmPerHr;

  FloodSegment({
    this.id,
    required this.a,
    required this.b,
    required this.severity,
    required this.rainThresholdMmPerHr,
    required this.isActive,
    required this.rainNowMmPerHr,
  });

  factory FloodSegment.fromJson(Map<String, dynamic> j) => FloodSegment(
    id: j['id'] as String?,
    a: LatLng((j['a']['lat'] as num).toDouble(), (j['a']['lng'] as num).toDouble()),
    b: LatLng((j['b']['lat'] as num).toDouble(), (j['b']['lng'] as num).toDouble()),
    severity: (j['severity'] ?? 1) as int,
    rainThresholdMmPerHr: (j['rain_threshold_mm_per_hr'] as num?)?.toDouble(),
    isActive: (j['is_active'] ?? false) as bool,
    rainNowMmPerHr: (j['rain_now_mm_per_hr'] as num?)?.toDouble(),
  );

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'a': { 'lat': a.latitude, 'lng': a.longitude },
    'b': { 'lat': b.latitude, 'lng': b.longitude },
    'severity': severity,
    'rain_threshold_mm_per_hr': rainThresholdMmPerHr,
    'is_active': isActive,
    'rain_now_mm_per_hr': rainNowMmPerHr,
  };
}
