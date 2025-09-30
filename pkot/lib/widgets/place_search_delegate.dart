import 'package:flutter/material.dart';
import '../services/google_maps_service.dart';

class PlaceSearchDelegate extends SearchDelegate<PlacePrediction?> {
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
  Widget buildResults(BuildContext context) => _buildList();
  @override
  Widget buildSuggestions(BuildContext context) => _buildList();

  Widget _buildList() {
    if (query.trim().isEmpty) return const Center(child: Text('Nhập để tìm...'));
    return FutureBuilder<List<PlacePrediction>>(
      future: _svc.autocomplete(query.trim()),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final items = snap.data!;
        if (items.isEmpty) return const Center(child: Text('Không có gợi ý.'));
        return ListView.separated(
          itemBuilder: (_, i) {
            final p = items[i];
            return ListTile(title: Text(p.description), onTap: ()=>close(_, p));
          },
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemCount: items.length,
        );
      },
    );
  }
}
