import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/flood_segment.dart';
import 'weather_service.dart';

class LocalFloodFileService {
  final String assetPath; // "assets/data/flood_segments.json"

  LocalFloodFileService({required this.assetPath});

  bool _intersects(LatLng a, LatLng b, LatLngBounds box) {
    final minLat = a.latitude < b.latitude ? a.latitude : b.latitude;
    final maxLat = a.latitude > b.latitude ? a.latitude : b.latitude;
    final minLng = a.longitude < b.longitude ? a.longitude : b.longitude;
    final maxLng = a.longitude > b.longitude ? a.longitude : b.longitude;
    return maxLat >= box.southwest.latitude &&
           minLat <= box.northeast.latitude &&
           maxLng >= box.southwest.longitude &&
           minLng <= box.northeast.longitude;
  }

  Future<List<FloodSegment>> getSegmentsForBounds(LatLngBounds b) async {
    final raw = await rootBundle.loadString(assetPath);
    final data = json.decode(raw) as Map<String, dynamic>;
    final List list = data['segments'] ?? [];

    // Lấy mưa 1h hiện tại ở tâm bbox
    final center = LatLng(
      (b.northeast.latitude + b.southwest.latitude) / 2,
      (b.northeast.longitude + b.southwest.longitude) / 2,
    );
    final rain = await WeatherService().getRainMm1h(center.latitude, center.longitude);

    final out = <FloodSegment>[];
    for (final e in list) {
      final j = e as Map<String, dynamic>;
      final seg = FloodSegment.fromJson({
        ...j,
        'is_active': false,                // tạm thời, sẽ tính dưới
        'rain_now_mm_per_hr': rain,       // gắn giá trị đang mưa
      });
      if (_intersects(seg.a, seg.b, b)) {
        final thr = seg.rainThresholdMmPerHr;
        final active = (rain != null && thr != null) ? (rain >= thr) : false;
        out.add(FloodSegment(
          id: seg.id,
          a: seg.a,
          b: seg.b,
          severity: seg.severity,
          rainThresholdMmPerHr: seg.rainThresholdMmPerHr,
          isActive: active,
          rainNowMmPerHr: rain,
        ));
      }
    }
    return out;
  }
}
