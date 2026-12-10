import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;

/// Searches the catalog and adds products to the shelf [shelfId].
class ShelfCandidatesPage extends StatefulWidget {
  const ShelfCandidatesPage({super.key, required this.shelfId});

  final int shelfId;

  @override
  State<ShelfCandidatesPage> createState() => _ShelfCandidatesPageState();
}

class _ShelfCandidatesPageState extends State<ShelfCandidatesPage> {
  String _query = '';
  late Future<List<ShelfProduct>> _products = _fetch();

  // shortcut: only the first 12 matches are shown, add paging if users ask for it.
  Future<List<ShelfProduct>> _fetch() async {
    final data = await context.read<CookieRequest>().get(
        '$baseUrl/api/v1/shelves/${widget.shelfId}/candidates/?q=${Uri.encodeQueryComponent(_query)}');
    return [for (final item in data['results']) ShelfProduct.fromJson(item)];
  }

  bool _adding = false;

  Future<void> _add(ShelfProduct product) async {
    if (_adding) return;
    _adding = true;
    try {
      final r = await sendJson(context.read<CookieRequest>(), 'POST',
          '$baseUrl/api/v1/shelves/${widget.shelfId}/products/', {'product': product.id});
      if (!mounted) return;
      if (r.status == 201) {
        showToast(context, '${product.name} ditambahkan ke shelf.');
        setState(() { _products = _fetch(); });
      } else {
        showToast(context, apiError(r.data), success: false);
      }
    } on Exception {
      if (mounted) showToast(context, 'Gagal menghubungi server. Coba lagi.', success: false);
    } finally {
      _adding = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah produk')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Cari nama produk atau merek',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (value) => setState(() {
                _query = value.trim();
                _products = _fetch();
              }),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<ShelfProduct>>(
              future: _products,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) return const Center(child: Text('Gagal memuat produk.'));
                final products = snapshot.data!;
                if (products.isEmpty) return const Center(child: Text('Produk tidak ditemukan.'));
                return ListView(
                  children: [
                    for (final p in products)
                      ListTile(
                        title: Text(p.name),
                        subtitle: Text([p.brand, p.quantity].where((s) => s.isNotEmpty).join(' · ')),
                        trailing: p.inShelf
                            ? const Text('Sudah di shelf')
                            : IconButton(
                                tooltip: 'Tambahkan ${p.name}',
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => _add(p),
                              ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
