import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'config_service.dart';
import 'flood_service_remote.dart';
import 'local_flood_file_service.dart';
import '../models/flood_segment.dart';

class FloodRepository {
  final _cfg = ConfigService();

  Future<List<FloodSegment>> getSegments(LatLngBounds b) async {
    await _cfg.load();
    final base = await _cfg.floodBaseUrl();
    final tok  = await _cfg.floodToken();
    final bearer = (tok != null && tok.isNotEmpty)
        ? (tok.startsWith('Bearer ') ? tok : 'Bearer $tok')
        : null;

    // 1) Thử gọi backend nếu có base
    if (base != null && base.isNotEmpty) {
      try {
        final remote = FloodServiceRemote(base: base, bearer: bearer);
        final segs = await remote.getSegmentsForBounds(b);
        if (segs.isNotEmpty) return segs; // có dữ liệu thì trả luôn
      } catch (_) {
        // ignore và fallback local
      }
    }

    // 2) Fallback: đọc asset cục bộ
    final local = LocalFloodFileService(assetPath: 'assets/data/flood_segments.json');
    return local.getSegmentsForBounds(b);
  }
}
