import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_polyline_algorithm/google_polyline_algorithm.dart';
import 'package:http/http.dart' as http;

import '../models/route_models.dart';

/// Dịch vụ gọi Google Maps (Directions + Places).
class GoogleMapsService {
  GoogleMapsService();

  /// API key lấy từ `.env` (GMAPS_REST_API_KEY)
  final String? _key = dotenv.env['GMAPS_REST_API_KEY'];

  /// Cho phép chỗ khác (như SearchDelegate) truy cập key nếu cần.
  String? get key => _key;

  /// GET tiện ích trả về JSON map (hoặc null nếu lỗi / status != 200).
  Future<Map<String, dynamic>?> httpGet(Uri uri) async {
    final res = await http.get(uri);
    if (res.statusCode != 200) return null;
    return json.decode(res.body) as Map<String, dynamic>;
  }

  /// Lấy chỉ đường, có thể trả nhiều route nếu [alternatives] = true.
  Future<List<GRoute>> directions({
    required LatLng origin,
    required LatLng destination,
    bool alternatives = true,
  }) async {
    if (_key == null || _key!.isEmpty) return [];

    final uri = Uri.https('maps.googleapis.com', '/maps/api/directions/json', {
      'origin': '${origin.latitude},${origin.longitude}',
      'destination': '${destination.latitude},${destination.longitude}',
      'alternatives': alternatives ? 'true' : 'false',
      'departure_time': 'now',
      'traffic_model': 'best_guess',
      'key': _key!,
    });

    final m = await httpGet(uri);
    if (m == null) return [];
    final List routes = m['routes'] ?? [];

    return routes.map<GRoute>((r) {
      final legs = (r['legs'] as List?) ?? [];
      final leg = legs.isNotEmpty ? legs.first : null;
      final duration = leg?['duration']?['value'] as int?;
      final durationTraffic = (leg?['duration_in_traffic']?['value'] as int?) ?? duration;

      final enc = (r['overview_polyline']?['points'] as String?) ?? '';
      final points = decodePolyline(enc)
          .map((e) => LatLng(e.latitude, e.longitude))
          .toList();

      return GRoute(
        polyline: points,
        durationSec: duration,
        durationInTrafficSec: durationTraffic,
        summary: r['summary'] as String?,
      );
    }).toList();
  }

  /// Gợi ý địa điểm (Places Autocomplete).
  Future<List<PlacePrediction>> autocomplete(String input, {String language = 'vi'}) async {
    if (_key == null || _key!.isEmpty) return [];

    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/autocomplete/json', {
      'input': input,
      'language': language,
      'key': _key!,
    });

    final m = await httpGet(uri);
    if (m == null) return [];
    final List preds = m['predictions'] ?? [];
    return preds.map((p) => PlacePrediction.fromJson(p)).toList();
  }

  /// Chi tiết địa điểm (name, address, lat/lng) từ place_id.
  Future<PlaceDetails?> placeDetails(String placeId, {String language = 'vi'}) async {
    if (_key == null || _key!.isEmpty) return null;

    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/details/json', {
      'place_id': placeId,
      'fields': 'name,formatted_address,geometry',
      'language': language,
      'key': _key!,
    });

    final m = await httpGet(uri);
    if (m == null) return null;
    final r = m['result'];
    if (r == null) return null;

    final lat = (r['geometry']?['location']?['lat'] as num?)?.toDouble();
    final lng = (r['geometry']?['location']?['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;

    return PlaceDetails(
      primaryText: r['name'] as String?,
      formattedAddress: r['formatted_address'] as String?,
      lat: lat,
      lng: lng,
    );
  }
}

/// Kết quả gợi ý địa điểm (autocomplete).
class PlacePrediction {
  final String placeId;
  final String description;

  PlacePrediction({required this.placeId, required this.description});

  factory PlacePrediction.fromJson(Map<String, dynamic> j) => PlacePrediction(
        placeId: j['place_id'] as String,
        description: j['description'] as String,
      );
}

/// Chi tiết địa điểm từ Place Details.
class PlaceDetails {
  final String? primaryText;
  final String? formattedAddress;
  final double lat;
  final double lng;

  PlaceDetails({
    this.primaryText,
    this.formattedAddress,
    required this.lat,
    required this.lng,
  });

  LatLng get latLng => LatLng(lat, lng);
}
