import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class WeatherService {
  final _key = dotenv.env['OWM_API_KEY'];

  Future<double?> getRainMm1h(double lat, double lng) async {
    if (_key == null || _key!.isEmpty) return null;
    final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': '$lat',
      'lon': '$lng',
      'appid': _key!,
      'units': 'metric',
    });
    final res = await http.get(uri);
    if (res.statusCode != 200) return null;
    final m = json.decode(res.body);
    final v = m?['rain']?['1h'];
    if (v is num) return v.toDouble();
    return 0.0;
  }
}
