import 'package:flutter/material.dart';
import '../services/google_maps_service.dart';

class PlaceSearchDelegate extends SearchDelegate<String?> {
  final _svc = GoogleMapsService();

  @override
  String? get searchFieldLabel => 'Tìm địa điểm...';

  @override
  List<Widget>? buildActions(BuildContext context) =>
      [if (query.isNotEmpty) IconButton(onPressed: ()=>query='', icon: const Icon(Icons.clear))];

  @override
  Widget? buildLeading(BuildContext context) =>
      IconButton(onPressed: ()=>close(context, null), icon: const Icon(Icons.arrow_back));

  @override
  Widget buildResults(BuildContext context) => _buildList(context);
  @override
  Widget buildSuggestions(BuildContext context) => _buildList(context);

  Widget _buildList(BuildContext context) {
    if (query.trim().isEmpty) return const Center(child: Text('Nhập để tìm...'));
    return FutureBuilder<List<Map<String, String>>>(
      future: _autocomplete(query.trim()),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final items = snap.data!;
        if (items.isEmpty) return const Center(child: Text('Không có gợi ý.'));
        return ListView.separated(
          itemBuilder: (_, i) {
            final p = items[i];
            return ListTile(
              title: Text(p['description']!),
              onTap: ()=>close(context, p['place_id']),
            );
          },
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemCount: items.length,
        );
      },
    );
  }

  Future<List<Map<String, String>>> _autocomplete(String input) async {
    // Dùng Google Places Autocomplete qua Directions key (đơn giản)
    final svc = _svc;
    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/autocomplete/json', {
      'input': input, 'language': 'vi', 'key': svc._key!,
    });
    final res = await svc.httpGet(uri);
    if (res == null) return [];
    final List preds = res['predictions'] ?? [];
    return preds.map<Map<String, String>>((p) =>
      {'place_id': p['place_id'], 'description': p['description']}
    ).toList();
  }
}
