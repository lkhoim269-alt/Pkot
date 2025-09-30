import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;

const String API_BASE = 'http://localhost:4000'; // backend Node của bạn

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final Completer<GoogleMapController> _ctrl = Completer();
  static const LatLng _defaultCenter = LatLng(10.776, 106.700); // TP.HCM (ví dụ)
  CameraPosition _camPos = const CameraPosition(target: _defaultCenter, zoom: 12.0);

  // UI state
  final TextEditingController _fromCtrl = TextEditingController();
  final TextEditingController _toCtrl = TextEditingController();
  LatLng? _from;
  LatLng? _to;

  // Map state
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};
  final Set<Circle> _floodCircles = {};

  bool _loadingRoute = false;
  double _beta = 5.0; // trọng số an toàn (nếu dùng thuật toán chọn đường)

  @override
  void initState() {
    super.initState();
    _loadFloods();
  }

  Future<void> _loadFloods() async {
    try {
      final r = await http.get(Uri.parse('$API_BASE/api/floods'));
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        final items = (data['items'] as List);
        final circles = <Circle>{};
        for (final j in items) {
          final lat = (j['lat'] as num).toDouble();
          final lng = (j['lng'] as num).toDouble();
          final sev = (j['severity'] as num).toDouble(); // 0..1
          final id = j['id'].toString();
          circles.add(
            Circle(
              circleId: CircleId('flood_$id'),
              center: LatLng(lat, lng),
              radius: 80, // bán kính hiển thị điểm ngập
              strokeColor: Colors.blue.withOpacity(0.6),
              fillColor: Colors.blue.withOpacity(0.25 + 0.5 * sev),
              strokeWidth: 1,
            ),
          );
        }
        setState(() => _floodCircles..clear()..addAll(circles));
      }
    } catch (_) {}
  }

  Future<LatLng?> _geocode(String q) async {
    try {
      final list = await locationFromAddress(q);
      if (list.isNotEmpty) {
        return LatLng(list.first.latitude, list.first.longitude);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _goTo(LatLng target) async {
    final c = await _ctrl.future;
    await c.animateCamera(CameraUpdate.newCameraPosition(CameraPosition(target: target, zoom: 15)));
  }

  void _setFrom(LatLng p) {
    setState(() {
      _from = p;
      _markers.removeWhere((m) => m.markerId.value == 'from');
      _markers.add(Marker(markerId: const MarkerId('from'), position: p, icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen)));
    });
  }

  void _setTo(LatLng p) {
    setState(() {
      _to = p;
      _markers.removeWhere((m) => m.markerId.value == 'to');
      _markers.add(Marker(markerId: const MarkerId('to'), position: p, icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed)));
    });
  }

  Future<void> _pickByTap(LatLng p) async {
    if (_from == null) {
      _setFrom(p);
      _fromCtrl.text = '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';
      await _goTo(p);
    } else if (_to == null) {
      _setTo(p);
      _toCtrl.text = '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';
      await _goTo(p);
      _buildRoute();
    } else {
      // reset
      setState(() {
        _from = null;
        _to = null;
        _markers.clear();
        _polylines.clear();
      });
      _pickByTap(p);
    }
  }

  // Dùng OSRM miễn phí để lấy polyline giữa 2 điểm, vẽ trên GoogleMap
  Future<void> _buildRoute() async {
    if (_from == null || _to == null) return;
    setState(() => _loadingRoute = true);
    try {
      final url = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/${_from!.longitude},${_from!.latitude};${_to!.longitude},${_to!.latitude}?overview=full&geometries=geojson');
      final r = await http.get(url);
      if (r.statusCode == 200) {
        final j = jsonDecode(r.body);
        final coords = (j['routes'][0]['geometry']['coordinates'] as List).cast<List>();
        final pts = coords.map((p) => LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble())).toList();

        final pl = Polyline(
          polylineId: const PolylineId('route'),
          width: 6,
          color: Colors.green,
          points: pts,
        );
        setState(() {
          _polylines
            ..removeWhere((x) => x.polylineId.value == 'route')
            ..add(pl);
        });

        // fit camera
        if (pts.isNotEmpty) {
          double minLat = pts.first.latitude, maxLat = pts.first.latitude;
          double minLng = pts.first.longitude, maxLng = pts.first.longitude;
          for (final p in pts) {
            if (p.latitude < minLat) minLat = p.latitude;
            if (p.latitude > maxLat) maxLat = p.latitude;
            if (p.longitude < minLng) minLng = p.longitude;
            if (p.longitude > maxLng) maxLng = p.longitude;
          }
          final c = await _ctrl.future;
          await c.animateCamera(
            CameraUpdate.newLatLngBounds(
              LatLngBounds(southwest: LatLng(minLat, minLng), northeast: LatLng(maxLat, maxLng)),
              50,
            ),
          );
        }
      } else {
        _showSnack('Không lấy được route (OSRM lỗi: ${r.statusCode})');
      }
    } catch (e) {
      _showSnack('Lỗi lấy route: $e');
    } finally {
      if (mounted) setState(() => _loadingRoute = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bản đồ an toàn (Google Maps)'),
        actions: [
          IconButton(
            tooltip: 'Làm mới điểm ngập',
            onPressed: _loadFloods,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _camPos,
            onMapCreated: (c) => _ctrl.complete(c),
            myLocationButtonEnabled: true,
            myLocationEnabled: true,
            mapToolbarEnabled: true,
            zoomControlsEnabled: false,
            onTap: _pickByTap,
            markers: _markers,
            polylines: _polylines,
            circles: _floodCircles,
          ),

          // Ô tìm kiếm
          Positioned(
            left: 12, right: 12, top: 12,
            child: Column(
              children: [
                _SearchBox(
                  hint: 'Điểm đi (gõ địa chỉ hoặc chạm map)',
                  controller: _fromCtrl,
                  onSubmit: (txt) async {
                    final p = await _geocode(txt);
                    if (p == null) return _showSnack('Không tìm thấy: $txt');
                    _setFrom(p);
                    _goTo(p);
                  },
                ),
                const SizedBox(height: 8),
                _SearchBox(
                  hint: 'Điểm đến (gõ địa chỉ hoặc chạm map)',
                  controller: _toCtrl,
                  onSubmit: (txt) async {
                    final p = await _geocode(txt);
                    if (p == null) return _showSnack('Không tìm thấy: $txt');
                    _setTo(p);
                    _goTo(p);
                    _buildRoute();
                  },
                ),
              ],
            ),
          ),

          // Thanh trượt β (tuỳ chọn)
          Positioned(
            left: 12, right: 12, bottom: 24,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    const Text('β', style: TextStyle(fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Slider(
                        value: _beta,
                        min: 1, max: 10, divisions: 9,
                        label: _beta.toStringAsFixed(0),
                        onChanged: (v) => setState(() => _beta = v),
                      ),
                    ),
                    if (_loadingRoute) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    TextButton.icon(
                      onPressed: _buildRoute,
                      icon: const Icon(Icons.directions),
                      label: const Text('Lấy đường'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final FutureOr<void> Function(String) onSubmit;
  const _SearchBox({required this.hint, required this.controller, required this.onSubmit});

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onSubmitted: onSubmit,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          hintText: hint,
          suffixIcon: IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => onSubmit(controller.text),
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          filled: true,
        ),
      ),
    );
  }
}
