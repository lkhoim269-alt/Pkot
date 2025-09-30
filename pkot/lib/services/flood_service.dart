import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/flood_segment.dart';
import 'config_service.dart';

class FloodService {
  final _cfg = ConfigService();

  Future<List<FloodSegment>> getSegmentsForBounds(LatLngBounds b) async {
    final base = await _cfg.floodBaseUrl();
    if (base == null || base.isEmpty) return [];
    final uri = Uri.parse(base).replace(
      path: '/segments',
      queryParameters: {
        'bbox': '${b.southwest.latitude},'
            '${b.southwest.longitude},'
            '${b.northeast.latitude},'
            '${b.northeast.longitude}'
      },
    );
    final headers = <String, String>{'Accept': 'application/json'};
    final tok = await _cfg.floodToken();
    if (tok != null && tok.isNotEmpty) {
      headers['Authorization'] = tok.startsWith('Bearer ') ? tok : 'Bearer $tok';
    }

    final res = await http.get(uri, headers: headers);
    if (res.statusCode != 200) return [];
    final m = json.decode(res.body) as Map<String, dynamic>;
    final List segs = m['segments'] ?? [];
    return segs.map((e) => FloodSegment.fromJson(e as Map<String, dynamic>)).toList();
  }
}
