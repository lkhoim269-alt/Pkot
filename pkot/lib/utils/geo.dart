import 'package:google_maps_flutter/google_maps_flutter.dart';

double _cross(LatLng a, LatLng b, LatLng c) {
  final abx = b.longitude - a.longitude;
  final aby = b.latitude - a.latitude;
  final acx = c.longitude - a.longitude;
  final acy = c.latitude - a.latitude;
  return abx * acy - aby * acx;
}

bool _onSegment(LatLng a, LatLng b, LatLng p) {
  final minx = a.longitude <= b.longitude ? a.longitude : b.longitude;
  final maxx = a.longitude >= b.longitude ? a.longitude : b.longitude;
  final miny = a.latitude  <= b.latitude  ? a.latitude  : b.latitude;
  final maxy = a.latitude  >= b.latitude  ? a.latitude  : b.latitude;
  return p.longitude >= minx && p.longitude <= maxx &&
         p.latitude  >= miny && p.latitude  <= maxy;
}

bool segmentsIntersect(LatLng a, LatLng b, LatLng c, LatLng d) {
  final d1 = _cross(a, b, c);
  final d2 = _cross(a, b, d);
  final d3 = _cross(c, d, a);
  final d4 = _cross(c, d, b);

  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) return true;

  if (d1 == 0 && _onSegment(a, b, c)) return true;
  if (d2 == 0 && _onSegment(a, b, d)) return true;
  if (d3 == 0 && _onSegment(c, d, a)) return true;
  if (d4 == 0 && _onSegment(c, d, b)) return true;

  return false;
}
