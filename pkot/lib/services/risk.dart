import 'dart:math';
import '../models.dart';

class RiskService {
  final double wFlood;
  final double wRain;
  final double beta;
  RiskService({this.wFlood=0.7, this.wRain=0.3, this.beta=5.0});

  double _dist(double lat1,double lon1,double lat2,double lon2){
    const R = 6371000.0;
    final dLat = (lat2-lat1) * pi/180.0;
    final dLon = (lon2-lon1) * pi/180.0;
    final a = sin(dLat/2)*sin(dLat/2) + cos(lat1*pi/180.0)*cos(lat2*pi/180.0)*sin(dLon/2)*sin(dLon/2);
    final c = 2*atan2(sqrt(a), sqrt(1-a));
    return R*c;
  }

  double _floodProximityScore(double lat,double lng,List<FloodReport> floods){
    if(floods.isEmpty) return 0.0;
    double best = 0.0;
    for(final f in floods){
      final d = _dist(lat,lng,f.lat,f.lng);
      if(d<200){
        final s = f.severity * exp(-(d*d)/(2*80*80));
        if(s>best) best = s;
      }
    }
    return best;
  }

  double routeRisk(RouteAlt route,List<FloodReport> floods,double rainFactor){
    if(route.coords.isEmpty) return 0.0;
    double acc = 0.0; int n=0;
    for(final p in route.coords){
      final lng = p[0], lat = p[1];
      final flood = _floodProximityScore(lat,lng,floods);
      final riskPoint = wFlood*flood + wRain*rainFactor;
      acc += riskPoint; n++;
    }
    return (n==0)? 0.0 : acc/n;
  }

  double cost(RouteAlt r,double risk){
    return r.distanceKm + beta*risk;
  }
}