import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models.dart';

const String API_BASE = 'http://192.168.1.122:4000';

class ApiClient {
  Future<List<FloodReport>> fetchFloods() async {
    final uri = Uri.parse('$API_BASE/api/floods');
    final res = await http.get(uri);
    if(res.statusCode!=200) throw Exception('Failed to load floods');
    final data = jsonDecode(res.body);
    return (data['items'] as List).map((j)=>FloodReport.fromJson(j)).toList();
  }

  Future<Map<String,dynamic>> postFlood(double lat,double lng,double severity) async {
    final res = await http.post(Uri.parse('$API_BASE/api/floods'),
      headers: {'Content-Type':'application/json'},
      body: jsonEncode({'lat':lat,'lng':lng,'severity':severity})
    );
    if(res.statusCode!=201) throw Exception('Failed to post flood');
    return jsonDecode(res.body);
  }

  Future<double> fetchRainFactor() async {
    final res = await http.get(Uri.parse('$API_BASE/api/risk-factors'));
    if(res.statusCode!=200) return 0.3;
    final j = jsonDecode(res.body);
    return (j['rain_factor'] as num).toDouble();
  }
}