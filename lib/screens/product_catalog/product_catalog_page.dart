import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;
import 'package:pilihyuk_mobile/screens/data_correction/correction_widgets.dart' show showConfirmSheet;
import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../login.dart';

import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/product_catalog.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

part 'beranda_page.dart';
part 'catalog_actions.dart';

const _ink = Color(0xFF16201A);
const _muted = Color(0xFF6E756E);

class ProductCatalogPage extends StatefulWidget {
  const ProductCatalogPage({super.key});
  @override
  State<ProductCatalogPage> createState() => _ProductCatalogPageState();
}

class _ProductCatalogPageState extends State<ProductCatalogPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  bool _started = false,
      _loading = true,
      _loadingMore = false,
      _moreError = false;
  String? _error;
  int _generation = 0, _page = 0, _count = 0, _pageSize = 12;
  String _query = '';
  Map<String, String> _filters = {};
  List<CatalogProduct> _products = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_loading || _loadingMore)) return;
    final generation = more ? _generation : ++_generation;
    final requestedPage = more ? _page + 1 : 1;
    final query = _query;
    setState(() {
      if (more) {
        _loadingMore = true;
        _moreError = false;
      } else {
        _loading = true;
        _error = null;
        _loadingMore = false;
        _moreError = false;
      }
    });
    try {
      final result = await CatalogApi(context.read<CookieRequest>())
          .list(query: query, page: requestedPage, filters: _filters);
      if (!mounted || generation != _generation) return;
      setState(() {
        _products = more
            ? [
                ..._products,
                ...result.products.where(
                  (item) => !_products.any((old) => old.id == item.id),
                ),
              ]
            : result.products;
        _page = result.page;
        _pageSize = result.pageSize;
        _count = result.count;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (more) {
          _moreError = true;
        } else {
          _error = catalogErrorText(e);
        }
      });
    }
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    // Invalidate any request immediately, including an in-flight load-more.
    ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _query = value.trim();
      _load();
    });
  }

  Future<void> _showFilters() async {
    final api = CatalogApi(context.read<CookieRequest>());
    Map<String, List<String>> options;
    try {
      options = await api.filters();
    } catch (_) {
      if (mounted) {
        showToast(context, 'Pilihan filter gagal dimuat.', success: false);
      }
      return;
    }
    if (!mounted) return;
    // Server options may repeat or go stale; a dropdown whose value is
    // missing from (or duplicated in) its items throws, so sanitise both.
    final choices = {
      for (final key in options.keys) key: uniqueChoices(options[key]!),
    };
    final selected = Map<String, String>.from(_filters)
      ..removeWhere(
        (key, value) =>
            choices.containsKey(key) && !choices[key]!.contains(value),
      );
    final applied = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, update) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Filter produk',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  for (final key in [
                    'category',
                    'brand',
                    'origin',
                    'nutrition_grade',
                  ])
                    DropdownButtonFormField<String>(
                      initialValue: selected[key] ?? '',
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: {
                          'category': 'Kategori',
                          'brand': 'Merek',
                          'origin': 'Asal',
                          'nutrition_grade': 'Nutri-Score',
                        }[key],
                      ),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('Semua')),
                        for (final value in choices[key] ?? const <String>[])
                          DropdownMenuItem(value: value, child: Text(value)),
                      ],
                      onChanged: (value) => update(() {
                        if (value == null || value.isEmpty) {
                          selected.remove(key);
                        } else {
                          selected[key] = value;
                        }
                      }),
                    ),
                  SwitchListTile(
                    title: const Text('Berlabel halal'),
                    value: selected['halal'] == '1',
                    onChanged: (value) => update(() {
                      if (value) {
                        selected['halal'] = '1';
                      } else {
                        selected.remove('halal');
                      }
                    }),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(sheetContext, {}),
                        child: const Text('Reset'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () => Navigator.pop(sheetContext, selected),
                        child: const Text('Terapkan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || applied == null) return;
    _debounce?.cancel();
    _query = _search.text.trim();
    setState(() => _filters = applied);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog Produk'),
        actions: [
          for (final action in ['Tambah produk', 'Riwayat lihat'])
            IconButton(
              tooltip: action,
              icon: Icon(action == 'Tambah produk' ? Icons.add : Icons.history),
              onPressed: () async {
                final login = !context.read<CookieRequest>().loggedIn;
                final page = login
                    ? const LoginPage()
                    : action == 'Tambah produk'
                    ? const _Editor(lookup: true)
                    : const _History();
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => page),
                );
                // Viewing history changes nothing; keep the list and scroll.
                if (mounted && (login || action == 'Tambah produk')) _load();
              },
            ),
        ],
      ),
      drawer: const LeftDrawer(),
      body: RefreshIndicator(
        onRefresh: () {
          _debounce?.cancel();
          _query = _search.text.trim();
          return _load();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          children: [
            const Text(
              'Katalog Produk',
              style: TextStyle(
                fontSize: 28,
                height: 1.18,
                fontWeight: FontWeight.bold,
                color: _ink,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Cari produk',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _search,
              onChanged: _searchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama produk atau merek...',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCFC9BB)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCFC9BB)),
                ),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _search.clear();
                          _searchChanged('');
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _showFilters,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  alignment: Alignment.centerLeft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  _filters.isEmpty
                      ? 'Filter'
                      : 'Filter (${_filters.length} aktif)',
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Saring kategori, merek, asal, skor gizi, dan label halal.',
              style: TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 24),
            if (_loading)
              const _CatalogSkeleton()
            else if (_error case final error?)
              _MessageCard(
                title: 'Data produk gagal dimuat.',
                message: error,
                button: 'Coba lagi',
                onPressed: () => _load(),
              )
            else if (_products.isEmpty)
              _MessageCard(
                title: 'Tidak ada produk yang cocok.',
                message: 'Coba kata kunci atau merek lain.',
                button: 'Lihat katalog',
                onPressed: () {
                  _filters = {};
                  _search.clear();
                  _searchChanged('');
                },
              )
            else ...[
              Text(
                '$_count produk',
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              for (final product in _products) ...[
                _ProductCard(
                  product: product,
                  // Apply edits and deletions in place instead of reloading,
                  // so pagination and scroll position survive the detail.
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductDetailPage(
                        id: product.id,
                        onChanged: (updated) {
                          if (!mounted) return;
                          setState(() {
                            if (updated == null) {
                              final before = _products.length;
                              _products = [
                                for (final p in _products)
                                  if (p.id != product.id) p,
                              ];
                              _count -= before - _products.length;
                            } else {
                              _products = [
                                for (final p in _products)
                                  p.id == updated.id ? updated : p,
                              ];
                            }
                          });
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if (_page * _pageSize < _count)
                OutlinedButton(
                  onPressed: _loadingMore ? null : () => _load(more: true),
                  child: Text(
                    _loadingMore
                        ? 'Memuat...'
                        : _moreError
                        ? 'Coba lagi'
                        : 'Muat lebih banyak',
                  ),
                ),
              if (_moreError)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Produk berikutnya gagal dimuat.',
                    style: TextStyle(color: _muted),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

String _number(double? value, String unit) {
  if (value == null) return '—';
  final rounded = value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  return '$rounded $unit';
}

String _grade(String value) => switch (value.toLowerCase()) {
  '' || 'unknown' => 'Tidak diketahui',
  'not-applicable' => 'Tidak berlaku',
  'a-plus' => 'A+',
  _ => value.toUpperCase(),
};

Color _gradeColor(String value) => switch (value.toLowerCase()) {
  'a' || 'a-plus' => const Color(0xFF247A38),
  'b' => const Color(0xFF73A942),
  'c' => const Color(0xFFE4B83E),
  'd' => const Color(0xFFE78A37),
  'e' || 'f' => const Color(0xFFC94D38),
  _ => const Color(0xFF777D76),
};

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final CatalogProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = [
      product.brand,
      product.quantity,
    ].where((v) => v.trim().isNotEmpty).join(' · ');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 170,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _ProductImage(url: product.imageUrl),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Wrap(
                      spacing: 8,
                      children: [
                        _Pill(
                          text: 'Nutri-Score ${_grade(product.nutritionGrade)}',
                          color: _gradeColor(product.nutritionGrade),
                          foreground: Colors.white,
                        ),
                        if (product.environmentalEstimated)
                          const _Pill(
                            text: 'Estimasi',
                            color: Color(0xFFFBF0D6),
                            foreground: Color(0xFFB47800),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name.isEmpty ? 'Nama tidak tersedia' : product.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      meta,
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _Pill(
                        text:
                            'Green-Score ${_grade(product.environmentalGrade)}',
                        color: const Color(0xFFE4EFE0),
                        foreground: const Color(0xFF3F7A2E),
                      ),
                      _Pill(
                        text: product.novaGroup == null
                            ? 'NOVA tidak diketahui'
                            : 'NOVA ${product.novaGroup}',
                        color: const Color(0xFFF1EEE7),
                        foreground: _ink,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Per 100 g',
                    style: TextStyle(fontSize: 11, color: _muted),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          value: _number(product.energy, 'kcal'),
                          label: 'Kalori',
                        ),
                      ),
                      Expanded(
                        child: _Stat(
                          value: _number(product.protein, 'g'),
                          label: 'Protein',
                        ),
                      ),
                      Expanded(
                        child: _Stat(
                          value: _number(product.sugar, 'g'),
                          label: 'Gula',
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Center(
                    child: TextButton(
                      onPressed: onTap,
                      child: const Text('Lihat Detail'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.url});
  final String url;
  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url);
    final fallback = Container(
      color: const Color(0xFFD9D9DE),
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: _muted, size: 40),
    );
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return fallback;
    }
    return Image.network(
      url,
      cacheWidth: 400,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => fallback,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : fallback,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    required this.foreground,
  });
  final String text;
  final Color color, foreground;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: foreground,
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      ),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: Color(0xFF969C95)),
      ),
    ],
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.title,
    required this.message,
    required this.button,
    required this.onPressed,
  });
  final String title, message, button;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(message, style: const TextStyle(color: _muted)),
        const SizedBox(height: 12),
        FilledButton(onPressed: onPressed, child: Text(button)),
      ],
    ),
  );
}

class _CatalogSkeleton extends StatelessWidget {
  const _CatalogSkeleton();
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Memuat katalog',
    child: Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Memuat katalog...',
            style: TextStyle(fontSize: 12, color: _muted),
          ),
          const SizedBox(height: 12),
          const _SkeletonBar(width: 200, height: 14),
          const SizedBox(height: 12),
          const _SkeletonBar(width: 140, height: 14),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    children: [
                      _SkeletonBar(height: 70),
                      SizedBox(height: 8),
                      _SkeletonBar(height: 11),
                      SizedBox(height: 8),
                      _SkeletonBar(height: 11),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({this.width, required this.height});
  final double? width, height;
  @override
  Widget build(BuildContext context) => Container(
    width: width ?? double.infinity,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE9E5DB),
      borderRadius: BorderRadius.circular(7),
    ),
  );
}

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.id, this.onChanged});
  final int id;

  /// Reports an edit (the new product) or a deletion (null) to the list.
  final void Function(CatalogProduct? updated)? onChanged;
  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late Future<CatalogProduct> _product;
  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _fetch();
    }
  }

  void _fetch() {
    _product = CatalogApi(context.read<CookieRequest>()).detail(widget.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Produk')),
    body: FutureBuilder<CatalogProduct>(
      future: _product,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          final error = snapshot.error;
          final login = error is CatalogFailure && error.needsLogin;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _MessageCard(
                title: 'Detail produk gagal dimuat.',
                message: error == null
                    ? 'Respons server tidak valid. Coba lagi.'
                    : catalogErrorText(error),
                button: login ? 'Masuk' : 'Coba lagi',
                onPressed: () async {
                  if (login) {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                    );
                  }
                  if (mounted) setState(_fetch);
                },
              ),
            ],
          );
        }
        final p = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (p.canEdit)
              OutlinedButton(
                onPressed: () async {
                  final updated = await Navigator.push<CatalogProduct>(
                    context,
                    MaterialPageRoute(builder: (_) => _Editor(product: p)),
                  );
                  if (mounted && updated != null) {
                    // Block body: an arrow would return the Future to setState.
                    setState(() {
                      _product = Future.value(updated);
                    });
                    widget.onChanged?.call(updated);
                  }
                },
                child: const Text('Sunting produk'),
              ),
            if (p.canDelete)
              OutlinedButton(
                onPressed: () =>
                    Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _Editor(product: p, deleting: true),
                      ),
                    ).then((removed) {
                      if (context.mounted && removed == true) {
                        widget.onChanged?.call(null);
                        Navigator.pop(context);
                      }
                    }),
                child: const Text('Hapus produk'),
              ),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 220,
                child: _ProductImage(url: p.imageUrl),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              p.name,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              [
                p.brand,
                p.quantity,
              ].where((v) => v.trim().isNotEmpty).join(' · '),
              style: const TextStyle(color: _muted),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill(
                  text: 'Nutri-Score ${_grade(p.nutritionGrade)}',
                  color: _gradeColor(p.nutritionGrade),
                  foreground: Colors.white,
                ),
                _Pill(
                  text:
                      'Green-Score ${_grade(p.environmentalGrade)}${p.environmentalEstimated ? ' (estimasi)' : ''}',
                  color: _gradeColor(p.environmentalGrade),
                  foreground: Colors.white,
                ),
                if (p.novaGroup != null)
                  _Pill(
                    text: 'NOVA ${p.novaGroup}',
                    color: const Color(0xFFF1EEE7),
                    foreground: _ink,
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Informasi gizi per 100 g',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            for (final (label, key, unit) in [
              ('Energi', 'energy_kcal_100g', 'kkal'),
              ('Protein', 'proteins_100g', 'g'),
              ('Lemak', 'fat_100g', 'g'),
              ('Lemak jenuh', 'saturated_fat_100g', 'g'),
              ('Karbohidrat', 'carbohydrates_100g', 'g'),
              ('Gula', 'sugars_100g', 'g'),
              ('Serat', 'fiber_100g', 'g'),
              ('Natrium', 'sodium_100g', 'mg'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '$label: ${_number(key == 'sodium_100g' ? (p.nutrient(key) == null ? null : p.nutrient(key)! * 1000) : p.nutrient(key), unit)}',
                ),
              ),
            const SizedBox(height: 20),
            Text(
              'Barcode: ${p.value('code').isEmpty ? 'Tidak tersedia' : p.value('code')}',
            ),
            Text(
              'Asal: ${p.value('origin').isEmpty ? 'Tidak diketahui' : p.value('origin')}',
            ),
            Text(
              'Ukuran saji: ${p.value('serving_size').isEmpty ? 'Tidak tersedia' : p.value('serving_size')}',
            ),
            Text(
              p.halalLabeled
                  ? 'Berlabel halal'
                  : 'Tidak tercatat berlabel halal',
            ),
            if (p.value('source') == 'off')
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Sumber: Open Food Facts'),
              ),
            if (p.value('source') == 'manual')
              const Text('Sumber: Kontribusi manual'),
            // The API exposes only a raw user id; never show it. Owners
            // (who may delete) see that the contribution is theirs.
            if (p.value('source') == 'manual' && p.canDelete)
              const Text('Kontribusi Anda'),
            if (p.value('source') == 'off' && p.value('off_url').isNotEmpty)
              TextButton(
                onPressed: () async {
                  final url = Uri.tryParse(p.value('off_url'));
                  bool opened = false;
                  if (url?.scheme == 'https' &&
                      url?.host == 'world.openfoodfacts.org') {
                    try {
                      opened = await launchUrl(url!);
                    } on Exception {
                      opened = false;
                    }
                  }
                  if (context.mounted && !opened) {
                    showToast(context, 'Tautan sumber gagal dibuka.', success: false);
                  }
                },
                child: const Text('Lihat di Open Food Facts'),
              ),
            for (final (label, key) in [
              ('Alergen', 'allergens'),
              ('Kemasan', 'packaging_tags'),
              ('Label', 'labels_tags'),
            ])
              if (p.tagLabels(key) case final tags when tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('$label: ${tags.join(', ')}'),
                ),
            if (p.category.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Kategori: ${p.category}'),
            ],
            if (p.ingredients.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'Komposisi',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(p.ingredients),
            ],
          ],
        );
      },
    ),
  );
}
