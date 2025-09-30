import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

import '../services/google_maps_service.dart';
import '../services/flood_repository.dart';
import '../services/weather_service.dart';
import '../models/flood_segment.dart';
import '../models/route_models.dart';
import '../utils/geo.dart';
import 'place_search_delegate.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Completer<GoogleMapController> _ctl = Completer();
  final fromCtl = TextEditingController();
  final toCtl = TextEditingController();

  LatLng? _from;
  LatLng? _to;

  Set<Marker> _markers = {};
  Set<Polyline> _routePolys = {};
  Set<Polyline> _floodPolys = {};
  bool _traffic = true;
  bool _avoidFlood = true;

  List<GRoute> _routes = [];
  List<FloodSegment> _segments = [];
  double? _rain1h;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {}

    Position? pos;
    try { pos = await Geolocator.getCurrentPosition(); } catch (_) {}
    _from = pos != null ? LatLng(pos.latitude, pos.longitude) : const LatLng(10.776, 106.701);
    _markers = { Marker(markerId: const MarkerId('from'), position: _from!, infoWindow: const InfoWindow(title: 'Điểm đi')), };
    setState((){});

    final c = await _ctl.future;
    await c.animateCamera(CameraUpdate.newLatLngZoom(_from!, 14));
    await _refreshFloodAndWeather();
  }

  Future<void> _refreshFloodAndWeather() async {
    final c = await _ctl.future;
    final b = await c.getVisibleRegion();

    // Lấy mưa 1h để hiển thị (dùng cả cho local fallback)
    final center = LatLng(
      (b.northeast.latitude + b.southwest.latitude) / 2,
      (b.northeast.longitude + b.southwest.longitude) / 2,
    );
    _rain1h = await WeatherService().getRainMm1h(center.latitude, center.longitude);

    // Lấy segments qua repository (remote trước, fail -> local)
    _segments = await FloodRepository().getSegments(b);

    // Vẽ các đoạn đang active
    _floodPolys = {};
    for (int i = 0; i < _segments.length; i++) {
      final s = _segments[i];
      final active = s.isActive || (_rain1h != null && s.rainThresholdMmPerHr != null && _rain1h! >= s.rainThresholdMmPerHr!);
      if (active) {
        _floodPolys.add(Polyline(
          polylineId: PolylineId('f$i'),
          points: [s.a, s.b],
          color: Colors.red,
          width: 6,
        ));
      }
    }
    setState((){});
  }

  Future<void> _pickPlace(bool isFrom) async {
    final placeId = await showSearch(context: context, delegate: PlaceSearchDelegate());
    if (placeId == null) return;

    // Lấy toạ độ từ place details
    final svc = GoogleMapsService();
    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/details/json', {
      'place_id': placeId, 'fields': 'name,formatted_address,geometry', 'language': 'vi', 'key': svc.key!,
    });
    final m = await svc.httpGet(uri);
    if (m == null) return;
    final r = m['result'];
    final p = LatLng((r['geometry']['location']['lat'] as num).toDouble(),
                     (r['geometry']['location']['lng'] as num).toDouble());
    final label = (r['name'] as String?) ?? (r['formatted_address'] as String?) ?? 'Địa điểm';

    if (isFrom) {
      _from = p; fromCtl.text = label;
    } else {
      _to = p;   toCtl.text = label;
    }

    _markers = {
      if (_from != null) Marker(markerId: const MarkerId('from'), position: _from!, infoWindow: const InfoWindow(title: 'Điểm đi')),
      if (_to != null) Marker(markerId: const MarkerId('to'), position: _to!, infoWindow: const InfoWindow(title: 'Điểm đến')),
    };
    final c = await _ctl.future;
    await c.animateCamera(CameraUpdate.newLatLngZoom(p, 14));
    setState((){});
  }

  Future<void> _route() async {
    if (_from == null || _to == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chọn điểm đi & đến')));
      return;
    }
    final routes = await GoogleMapsService().directions(origin: _from!, destination: _to!, alternatives: true);
    _routes = routes;

    final activeSegs = _segments.where((s) =>
      s.isActive || (_rain1h != null && s.rainThresholdMmPerHr != null && _rain1h! >= s.rainThresholdMmPerHr!)
    );

    int scoreOf(GRoute r) {
      int base = r.durationInTrafficSec ?? r.durationSec ?? 0;
      if (!_avoidFlood) return base;
      int hits = 0;
      for (int i = 0; i < r.polyline.length - 1; i++) {
        for (final s in activeSegs) {
          if (segmentsIntersect(r.polyline[i], r.polyline[i+1], s.a, s.b)) {
            hits += s.severity.clamp(1, 3);
          }
        }
      }
      return base + hits * 60; // +60s mỗi lần cắt (tính đơn giản)
    }

    _routes.sort((a,b) => scoreOf(a).compareTo(scoreOf(b)));

    _routePolys = {};
    for (int i=0;i<_routes.length;i++) {
      final best = i==0;
      _routePolys.add(Polyline(
        polylineId: PolylineId('r$i'),
        points: _routes[i].polyline,
        width: best ? 6 : 4,
        color: best ? Colors.blue : Colors.grey,
      ));
    }
    setState((){});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pkot'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refreshFloodAndWeather, tooltip: 'Làm mới mưa & ngập'),
        ],
      ),
      body: Column(
        children: [
          _searchBar(),
          Expanded(
            child: GoogleMap(
              onMapCreated: (c){ if(!_ctl.isCompleted) _ctl.complete(c); },
              initialCameraPosition: const CameraPosition(target: LatLng(10.776,106.701), zoom: 14),
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
              trafficEnabled: _traffic,
              markers: _markers,
              polylines: {..._routePolys, ..._floodPolys},
              onCameraIdle: _refreshFloodAndWeather,
            ),
          ),
        ],
      ),
      floatingActionButton: _fab(),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: fromCtl,
              readOnly: true,
              onTap: ()=>_pickPlace(true),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.trip_origin), hintText: 'Điểm đi'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: toCtl,
              readOnly: true,
              onTap: ()=>_pickPlace(false),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.flag), hintText: 'Điểm đến'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fab() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton.extended(
          heroTag: 'route',
          onPressed: _route,
          label: const Text('Chỉ đường'),
          icon: const Icon(Icons.directions),
        ),
        const SizedBox(height: 8),
        FloatingActionButton.small(
          heroTag: 'traffic',
          onPressed: ()=>setState(()=>_traffic=!_traffic),
          tooltip: 'Bật/tắt traffic',
          child: Icon(_traffic? Icons.traffic : Icons.traffic_outlined),
        ),
        const SizedBox(height: 8),
        FloatingActionButton.small(
          heroTag: 'avoid',
          onPressed: ()=>setState(()=>_avoidFlood=!_avoidFlood),
          tooltip: 'Né ngập',
          child: Icon(_avoidFlood? Icons.water_drop : Icons.water_damage_outlined),
        ),
      ],
    );
  }
}
