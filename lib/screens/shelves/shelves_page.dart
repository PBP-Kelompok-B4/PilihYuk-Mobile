import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_form_page.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

class ShelvesPage extends StatelessWidget {
  const ShelvesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<CookieRequest>().loggedIn;
    if (!loggedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('Shelf')),
        drawer: const LeftDrawer(),
        body: const _PublicShelves(),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Shelf'),
          bottom: const TabBar(tabs: [Tab(text: 'Publik'), Tab(text: 'Shelf Saya')]),
        ),
        drawer: const LeftDrawer(),
        body: const TabBarView(children: [_PublicShelves(), _MyShelves()]),
      ),
    );
  }
}

/// Opens [page] and returns once it is closed, so the caller can reload.
Future<void> _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

const shelfContexts = ['Minimarket', 'Kantor', 'Dapur'];
const shelfSorts = {'terbaru': 'Terbaru', 'populer': 'Populer', 'produk': 'Produk terbanyak'};

class _PublicShelves extends StatefulWidget {
  const _PublicShelves();

  @override
  State<_PublicShelves> createState() => _PublicShelvesState();
}

class _PublicShelvesState extends State<_PublicShelves> {
  String _query = '';
  String _sort = shelfSorts.keys.first;
  String? _context;
  Shelf? _featured;
  final List<Shelf> _shelves = [];
  int _page = 0;
  int _numPages = 1;
  int _generation = 0;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadMore();
    _loadFeatured();
  }

  /// The most saved public shelf with at least two products, like the web landing page.
  Future<void> _loadFeatured() async {
    try {
      final data = await context.read<CookieRequest>().get('$baseUrl/api/v1/shelves/?urutan=populer');
      final top = [for (final item in data['results']) Shelf.fromJson(item)]
          .where((s) => s.itemCount >= 2 && s.saveCount > 0)
          .firstOrNull;
      if (mounted) setState(() => _featured = top);
    } on Exception {
      // The highlight is optional; the list below shows its own error.
    }
  }

  Future<void> _loadMore() async {
    final generation = _generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await context.read<CookieRequest>().get('$baseUrl/api/v1/shelves/'
          '?q=${Uri.encodeQueryComponent(_query)}&konteks=${Uri.encodeQueryComponent(_context ?? '')}'
          '&urutan=$_sort&page=${_page + 1}');
      if (!mounted || generation != _generation) return;
      setState(() {
        _shelves.addAll([for (final item in data['results']) Shelf.fromJson(item)]);
        _page = data['page'];
        _numPages = data['num_pages'];
      });
    } on Exception {
      if (mounted && generation == _generation) setState(() => _failed = true);
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  /// Starts again from page 1; answers of an older load are dropped.
  Future<void> _reload() {
    if (!mounted) return Future.value();
    _generation++;
    _shelves.clear();
    _page = 0;
    return _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              labelText: 'Cari shelf',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) {
              _query = value.trim();
              _reload();
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(spacing: 8, children: [
            for (final MapEntry(:key, :value) in shelfSorts.entries)
              ChoiceChip(
                label: Text(value),
                selected: _sort == key,
                onSelected: (_) {
                  _sort = key;
                  _reload();
                },
              ),
            for (final name in shelfContexts)
              FilterChip(
                label: Text(name),
                selected: _context == name,
                onSelected: (on) {
                  _context = on ? name : null;
                  _reload();
                },
              ),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: switch ((_shelves.isEmpty, _loading, _failed)) {
              (true, true, _) => const Center(child: CircularProgressIndicator()),
              (true, _, true) => _message('Gagal memuat shelf. Tarik ke bawah untuk mencoba lagi.'),
              (true, _, _) => _message(_query.isEmpty ? 'Belum ada shelf publik.' : 'Shelf tidak ditemukan.'),
              _ => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (_featured case final top? when _query.isEmpty && _context == null) ...[
                      Text('Shelf paling banyak disimpan', style: Theme.of(context).textTheme.labelLarge),
                      _ShelfCard(shelf: top, onChanged: _reload, highlighted: true),
                      const Divider(),
                    ],
                    for (final s in _shelves) _ShelfCard(shelf: s, onChanged: _reload),
                    if (_failed) const Text('Gagal memuat shelf berikutnya.', textAlign: TextAlign.center),
                    if (_page < _numPages)
                      OutlinedButton(
                        onPressed: _loading ? null : _loadMore,
                        child: Text(_loading ? 'Memuat...' : 'Muat lebih banyak'),
                      ),
                  ],
                ),
            },
          ),
        ),
      ],
    );
  }
}

class _MyShelves extends StatefulWidget {
  const _MyShelves();

  @override
  State<_MyShelves> createState() => _MyShelvesState();
}

class _MyShelvesState extends State<_MyShelves> {
  late Future<({List<Shelf> own, List<Shelf> saved})> _shelves = _fetch();

  // shortcut: the first 12 own and 12 saved shelves only, add paging when someone has more.
  Future<({List<Shelf> own, List<Shelf> saved})> _fetch() async {
    final data = await context.read<CookieRequest>().get('$baseUrl/api/v1/shelves/mine/');
    List<Shelf> parse(dynamic page) => [for (final item in page['results']) Shelf.fromJson(item)];
    return (own: parse(data['own']), saved: parse(data['saved']));
  }

  Future<void> _reload() {
    if (!mounted) return Future.value();
    setState(() => _shelves = _fetch());
    return _shelves.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await _open(context, const ShelfFormPage());
          _reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Buat shelf'),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder(
          future: _shelves,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _message('Gagal memuat Shelf Saya. Tarik ke bawah untuk mencoba lagi.');
            }
            final (:own, :saved) = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Text('Shelf buatanku', style: textTheme.titleMedium),
                if (own.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Kamu belum membuat shelf.')),
                for (final s in own) _ShelfCard(shelf: s, onChanged: _reload),
                const SizedBox(height: 16),
                Text('Shelf yang kusimpan', style: textTheme.titleMedium),
                if (saved.isEmpty)
                  const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada shelf yang disimpan.')),
                for (final s in saved) _ShelfCard(shelf: s, onChanged: _reload),
              ],
            );
          },
        ),
      ),
    );
  }
}

// A ListView, so pull to refresh also works on an empty or failed list.
Widget _message(String text) => ListView(
      children: [Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center))],
    );

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({required this.shelf, required this.onChanged, this.highlighted = false});

  final Shelf shelf;
  final VoidCallback onChanged;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: highlighted ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: () async {
          await _open(context, ShelfDetailPage(shelfId: shelf.id));
          onChanged();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (shelf.images.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(spacing: 8, children: [
                    for (final url in shelf.images)
                      Image.network(url, height: 56, width: 56, fit: BoxFit.contain, excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox(width: 56, height: 56)),
                  ]),
                ),
              Text(shelf.name, style: textTheme.titleMedium),
              if (shelf.storeContext.isNotEmpty) Text(shelf.storeContext, style: textTheme.bodySmall),
              if (shelf.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(shelf.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              const SizedBox(height: 8),
              Text(
                '${shelf.itemCount} produk · ${shelf.saveCount} disimpan · oleh ${shelf.owner}'
                '${shelf.isPrivate ? ' · Privat' : ''}',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
