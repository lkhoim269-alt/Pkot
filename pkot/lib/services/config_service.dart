import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ConfigService {
  static final ConfigService _i = ConfigService._();
  ConfigService._();
  factory ConfigService() => _i;

  String? _rushHoursRaw;
  String? _floodBase;
  String? _floodToken;

  String get _rhoursPath =>
      dotenv.env['RUSH_HOURS_FILE']?.trim().isNotEmpty == true
          ? dotenv.env['RUSH_HOURS_FILE']!.trim()
          : 'assets/config/-rhours.txt';

  String get _fbasePath =>
      dotenv.env['FLOOD_API_BASE_FILE']?.trim().isNotEmpty == true
          ? dotenv.env['FLOOD_API_BASE_FILE']!.trim()
          : 'assets/config/-fbase.txt';

  String get _ftokenPath =>
      dotenv.env['FLOOD_API_TOKEN_FILE']?.trim().isNotEmpty == true
          ? dotenv.env['FLOOD_API_TOKEN_FILE']!.trim()
          : 'assets/config/-ftoken.txt';

  Future<void> load() async {
    _rushHoursRaw ??= await _readTrim(_rhoursPath);
    _floodBase ??= await _readTrim(_fbasePath);
    _floodToken ??= await _readTrim(_ftokenPath);
  }

  Future<String?> _readTrim(String assetPath) async {
    try {
      final s = await rootBundle.loadString(assetPath);
      final t = s.replaceAll('\r', '').trim();
      return t.isEmpty ? null : t;
    } catch (_) { return null; }
  }

  Future<String?> rushHoursRaw() async { await load(); return _rushHoursRaw; }
  Future<String?> floodBaseUrl() async { await load(); return _floodBase; }
  Future<String?> floodToken() async { await load(); return _floodToken; }
}
