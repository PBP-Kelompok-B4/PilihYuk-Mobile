import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_form_page.dart';
import 'package:pilihyuk_mobile/widgets/menu_leading.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

class ShelvesPage extends StatelessWidget {
  const ShelvesPage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<CookieRequest>().loggedIn;
    if (!loggedIn) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: menuLeadingWidth(context),
          leading: menuLeading(),
          title: const Text('Shelf'),
        ),
        drawer: const LeftDrawer(),
        body: const _PublicShelves(),
      );
    }
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: menuLeadingWidth(context),
          leading: menuLeading(),
          title: const Text('Shelf'),
          bottom: const TabBar(tabs: [Tab(text: 'Publik'), Tab(text: 'Shelf Saya')]),
        ),
        drawer: const LeftDrawer(),
        body: const TabBarView(children: [_PublicShelves(), _MyShelves()]),
      ),
    );
  }
}

/// Saves or unsaves [shelf] in Shelf Saya, then calls [done] so the list reloads.
Future<void> _toggleSave(BuildContext context, Shelf shelf, VoidCallback done) async {
  try {
    final r = await sendJson(context.read<CookieRequest>(), shelf.saved == true ? 'DELETE' : 'PUT',
        '$baseUrl/api/v1/shelves/${shelf.id}/save/');
    if (context.mounted) {
      showToast(context, r.status >= 300
          ? apiError(r.data)
          : shelf.saved == true ? 'Shelf dihapus dari Shelf Saya.' : 'Shelf disimpan ke Shelf Saya.',
          success: r.status < 300);
    }
    done();
  } on Exception {
    if (context.mounted) showToast(context, 'Gagal menghubungi server. Coba lagi.', success: false);
  }
}

/// Opens [page] and returns once it is closed, so the caller can reload.
Future<void> _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

const shelfSorts = {'terbaru': 'Terbaru diperbarui', 'populer': 'Populer', 'produk': 'Paling banyak produk'};

class _PublicShelves extends StatefulWidget {
  const _PublicShelves();

  @override
  State<_PublicShelves> createState() => _PublicShelvesState();
}

class _PublicShelvesState extends State<_PublicShelves> {
  String _query = '';
  final _search = TextEditingController();
  String _sort = shelfSorts.keys.first;
  Shelf? _featured;
  final List<Shelf> _shelves = [];
  int _page = 0;
  int _numPages = 1;
  int _total = 0;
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
          '?q=${Uri.encodeQueryComponent(_query)}'
          '&urutan=$_sort&page=${_page + 1}');
      if (!mounted || generation != _generation) return;
      setState(() {
        _shelves.addAll([for (final item in data['results']) Shelf.fromJson(item)]);
        _page = data['page'];
        _numPages = data['num_pages'];
        _total = data['count'] ?? _shelves.length;
      });
    } on Exception {
      if (mounted && generation == _generation) setState(() => _failed = true);
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _search.clear();
    _query = '';
    _reload();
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
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Jelajahi Shelf', style: Theme.of(context).textTheme.headlineSmall),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _search,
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
          child: Row(spacing: 8, crossAxisAlignment: CrossAxisAlignment.center, children: [
            const Text('Urutkan:'),
            for (final MapEntry(:key, :value) in shelfSorts.entries)
              ChoiceChip(
                label: Text(value),
                selected: _sort == key,
                onSelected: (_) {
                  _sort = key;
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
              (true, _, _) => _query.isEmpty
                  ? _message('Belum ada shelf publik.')
                  : _message('Shelf tidak ditemukan.', action: ('Hapus pencarian', _clearSearch)),
              _ => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (_featured case final top? when _query.isEmpty) ...[
                      Text('Shelf paling banyak disimpan', style: Theme.of(context).textTheme.labelLarge),
                      _ShelfCard(shelf: top, onChanged: _reload, highlighted: true),
                      const Divider(),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('Menampilkan ${_shelves.length} dari $_total shelf publik',
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                    for (final s in _shelves)
                      _ShelfCard(
                        shelf: s,
                        onChanged: _reload,
                        onSaveToggle: s.saved != null && s.own != true ? () => _toggleSave(context, s, _reload) : null,
                      ),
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

const mineSorts = {'terbaru': 'Terakhir diperbarui', 'nama': 'Nama A–Z'};

class _MyShelvesState extends State<_MyShelves> {
  String _query = '';
  String _sort = mineSorts.keys.first;
  final _search = TextEditingController();
  late Future<({List<Shelf> own, List<Shelf> saved})> _shelves = _fetch();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // shortcut: the first 12 own and 12 saved shelves only, add paging when someone has more.
  Future<({List<Shelf> own, List<Shelf> saved})> _fetch() async {
    final data = await context.read<CookieRequest>()
        .get('$baseUrl/api/v1/shelves/mine/?q=${Uri.encodeQueryComponent(_query)}&urutan=$_sort');
    List<Shelf> parse(dynamic page) => [for (final item in page['results']) Shelf.fromJson(item)];
    return (own: parse(data['own']), saved: parse(data['saved']));
  }

  Future<void> _reload() {
    if (!mounted) return Future.value();
    setState(() { _shelves = _fetch(); });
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
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Cari di Shelf Saya',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (value) {
                    _query = value.trim();
                    _reload();
                  },
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final MapEntry(:key, :value) in mineSorts.entries)
                    ChoiceChip(
                      label: Text(value),
                      selected: _sort == key,
                      onSelected: (_) {
                        _sort = key;
                        _reload();
                      },
                    ),
                ]),
                if (_query.isNotEmpty && own.isEmpty && saved.isEmpty) ...[
                  const Padding(padding: EdgeInsets.all(16), child: Text('Tidak ada shelf yang cocok.', textAlign: TextAlign.center)),
                  Center(
                    child: OutlinedButton(
                      onPressed: () {
                        _search.clear();
                        _query = '';
                        _reload();
                      },
                      child: const Text('Hapus pencarian'),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('Shelf buatanku', style: textTheme.titleMedium),
                if (own.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Kamu belum membuat shelf.')),
                for (final s in own) _ShelfCard(shelf: s, onChanged: _reload),
                const SizedBox(height: 16),
                Text('Shelf yang kusimpan', style: textTheme.titleMedium),
                if (saved.isEmpty)
                  const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada shelf yang disimpan.')),
                for (final s in saved)
                  _ShelfCard(
                    shelf: s,
                    onChanged: _reload,
                    onSaveToggle: () => _toggleSave(context, s.withSaved(true), _reload),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// A ListView, so pull to refresh also works on an empty or failed list.
Widget _message(String text, {(String, VoidCallback)? action}) => ListView(
      children: [
        Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center)),
        if (action case (final label, final onPressed)) Center(child: OutlinedButton(onPressed: onPressed, child: Text(label))),
      ],
    );

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({required this.shelf, required this.onChanged, this.highlighted = false, this.onSaveToggle});

  final Shelf shelf;
  final VoidCallback onChanged;
  final bool highlighted;

  /// Null hides the save button (guests, own shelves).
  final VoidCallback? onSaveToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Future<void> open() async {
      await _open(context, ShelfDetailPage(shelfId: shelf.id));
      onChanged();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: highlighted ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: open,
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
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (onSaveToggle != null)
                  TextButton(
                    onPressed: onSaveToggle,
                    child: Text(shelf.saved == true ? 'Hapus dari Shelf Saya' : 'Simpan ke Shelf Saya'),
                  ),
                FilledButton.tonal(onPressed: open, child: const Text('Bandingkan')),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
