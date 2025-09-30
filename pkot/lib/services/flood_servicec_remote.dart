import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/flood_segment.dart';

class FloodServiceRemote {
  final String base;
  final String? bearer; // "Bearer xxx" hoặc null

  FloodServiceRemote({required this.base, this.bearer});

  Future<List<FloodSegment>> getSegmentsForBounds(LatLngBounds b) async {
    final uri = Uri.parse(base).replace(
      path: '/segments',
      queryParameters: {
        'bbox': '${b.southwest.latitude},${b.southwest.longitude},'
                '${b.northeast.latitude},${b.northeast.longitude}'
      },
    );
    final headers = <String, String>{'Accept': 'application/json'};
    if (bearer != null && bearer!.isNotEmpty) headers['Authorization'] = bearer!;
    final res = await http.get(uri, headers: headers);
    if (res.statusCode != 200) {
      throw Exception('Remote /segments ${res.statusCode}');
    }
    final m = json.decode(res.body) as Map<String, dynamic>;
    final List segs = m['segments'] ?? [];
    return segs.map((e) => FloodSegment.fromJson(e as Map<String, dynamic>)).toList();
  }
}
