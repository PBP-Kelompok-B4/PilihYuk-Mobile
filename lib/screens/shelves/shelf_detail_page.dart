import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;
import 'package:pilihyuk_mobile/screens/data_correction/correction_widgets.dart' show showConfirmSheet;
import 'package:pilihyuk_mobile/screens/data_correction/data_correction_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/module_navigation.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart' show ProductDetailPage;
import 'package:pilihyuk_mobile/screens/shelves/shelf_candidates_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_form_page.dart';

const maxCompared = 4;

/// Official Nutri-Score colors, A to E.
const nutriColors = {
  'a': Color(0xFF038141),
  'b': Color(0xFF85BB2F),
  'c': Color(0xFFFECB02),
  'd': Color(0xFFEE8100),
  'e': Color(0xFFE63E11),
};

class ShelfDetailPage extends StatefulWidget {
  const ShelfDetailPage({super.key, required this.shelfId});

  final int shelfId;

  @override
  State<ShelfDetailPage> createState() => _ShelfDetailPageState();
}

class _ShelfDetailPageState extends State<ShelfDetailPage> {
  List<int> _chosen = [];
  bool _usePreferences = true;
  late Future<ShelfDetail> _detail = _fetch();

  String get _url => '$baseUrl/api/v1/shelves/${widget.shelfId}/';

  Future<ShelfDetail> _fetch() async {
    final query = [for (final id in _chosen) 'compare=$id', if (!_usePreferences) 'preferensi=0'].join('&');
    final data = await context.read<CookieRequest>().get('$_url?$query');
    if (data['id'] == null) throw Exception(apiError(data));
    return ShelfDetail.fromJson(data);
  }

  // Errors already show in the FutureBuilder, so pull to refresh must not rethrow them.
  Future<void> _reload() {
    if (!mounted) return Future.value();
    setState(() { _detail = _fetch(); });
    return _detail.then((_) {}, onError: (_) {});
  }

  // Builds on what is on screen, so a slow older reply cannot bring back an old selection.
  void _toggleCompare(ShelfDetail detail, int id) {
    final next = [...detail.compared];
    if (!next.remove(id)) {
      if (next.length >= maxCompared) return _snack('Maksimal $maxCompared produk dibandingkan.', success: false);
      next.add(id);
    }
    if (next.isEmpty) return _snack('Pilih minimal 1 produk untuk dibandingkan.', success: false);
    _chosen = next;
    _reload();
  }

  void _snack(String text, {bool success = true}) => showToast(context, text, success: success);

  bool _writing = false;

  Future<void> _write(String method, String url, String done, [Object? body]) async {
    if (_writing) return;
    _writing = true;
    try {
      final r = await sendJson(context.read<CookieRequest>(), method, url, body);
      if (!mounted) return;
      if (r.status >= 300) return _snack(apiError(r.data), success: false);
      _snack(done);
      _reload();
    } on Exception {
      if (mounted) _snack('Gagal menghubungi server. Coba lagi.', success: false);
    } finally {
      _writing = false;
    }
  }

  Future<void> _delete(Shelf shelf) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Hapus shelf?',
      message: 'Shelf "${shelf.name}" dan daftar produknya akan dihapus.',
      confirmLabel: 'Hapus Shelf',
    );
    if (!ok || !mounted) return;
    try {
      final r = await sendJson(context.read<CookieRequest>(), 'DELETE', _url);
      if (!mounted) return;
      if (r.status != 204) return _snack(apiError(r.data), success: false);
      _snack('Shelf "${shelf.name}" dihapus.');
      Navigator.pop(context, true);
    } on Exception {
      if (mounted) _snack('Gagal menghubungi server. Coba lagi.', success: false);
    }
  }

  Widget? _moreMenu(ShelfDetail detail, bool isOwner, bool loggedIn) {
    final items = <PopupMenuEntry<String>>[
      if (detail.compared.isNotEmpty) const PopupMenuItem(value: 'csv', child: Text('Salin tabel (CSV)')),
      if (loggedIn) const PopupMenuItem(value: 'duplicate', child: Text('Duplikat shelf')),
      if (isOwner)
        PopupMenuItem(value: 'visibility', child: Text(detail.shelf.isPrivate ? 'Jadikan publik' : 'Jadikan privat')),
    ];
    if (items.isEmpty) return null;
    return PopupMenuButton<String>(
      tooltip: 'Menu lainnya',
      itemBuilder: (_) => items,
      onSelected: (value) async {
        if (value == 'csv') {
          await Clipboard.setData(ClipboardData(text: detail.toCsv()));
          if (mounted) _snack('Tabel disalin sebagai CSV.');
        } else if (value == 'duplicate') {
          _duplicate();
        } else {
          _write('PUT', _url, detail.shelf.isPrivate ? 'Shelf sekarang publik.' : 'Shelf sekarang privat.',
              {'is_private': !detail.shelf.isPrivate});
        }
      },
    );
  }

  bool _duplicating = false;

  Future<void> _duplicate() async {
    if (_duplicating) return;
    _duplicating = true;
    try {
      final r = await sendJson(context.read<CookieRequest>(), 'POST', '${_url}duplicate/');
      if (!mounted) return;
      if (r.status != 201) return _snack(apiError(r.data), success: false);
      _snack('Salinan dibuat di Shelf Saya sebagai shelf privat.');
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ShelfDetailPage(shelfId: r.data['id'])));
    } on Exception {
      if (mounted) _snack('Gagal menghubungi server. Coba lagi.', success: false);
    } finally {
      _duplicating = false;
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<CookieRequest>().loggedIn;
    return FutureBuilder<ShelfDetail>(
      future: _detail,
      builder: (context, snapshot) {
        final detail = snapshot.data;
        final isOwner = detail?.isOwner ?? false;
        return Scaffold(
          appBar: AppBar(
            title: Text(detail?.shelf.name ?? 'Shelf'),
            actions: [
              if (detail != null && _moreMenu(detail, isOwner, loggedIn) != null) _moreMenu(detail, isOwner, loggedIn)!,
              if (isOwner) ...[
                IconButton(
                  tooltip: 'Edit shelf',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _open(ShelfFormPage(shelf: detail!.shelf)),
                ),
                IconButton(
                  tooltip: 'Hapus shelf',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(detail!.shelf),
                ),
              ],
            ],
          ),
          floatingActionButton: isOwner
              ? FloatingActionButton.extended(
                  onPressed: () => _open(ShelfCandidatesPage(shelfId: widget.shelfId)),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah produk'),
                )
              : null,
          body: RefreshIndicator(
            onRefresh: _reload,
            child: snapshot.hasError
                ? ListView(children: const [
                    Padding(padding: EdgeInsets.all(32), child: Text('Shelf tidak ditemukan atau gagal dimuat.')),
                  ])
                : detail == null
                    ? const Center(child: CircularProgressIndicator())
                    : _body(detail, loggedIn),
          ),
        );
      },
    );
  }

  Widget _body(ShelfDetail detail, bool loggedIn) {
    final shelf = detail.shelf;
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (shelf.storeContext.isNotEmpty) Text(shelf.storeContext, style: textTheme.bodySmall),
        if (shelf.description.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(shelf.description)),
        if (shelf.notes.isNotEmpty) Text('Catatan: ${shelf.notes}', style: textTheme.bodySmall),
        const SizedBox(height: 8),
        Text(
          '${shelf.itemCount} produk · ${shelf.saveCount} disimpan · oleh ${shelf.owner}'
          '${shelf.isPrivate ? ' · Privat' : ''}',
          style: textTheme.bodySmall,
        ),
        if (loggedIn && !detail.isOwner)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: Icon(detail.saved ? Icons.bookmark : Icons.bookmark_border),
              label: Text(detail.saved ? 'Tersimpan di Shelf Saya' : 'Simpan ke Shelf Saya'),
              onPressed: () => _write(detail.saved ? 'DELETE' : 'PUT', '${_url}save/',
                  detail.saved ? 'Shelf dihapus dari Shelf Saya.' : 'Shelf disimpan ke Shelf Saya.'),
            ),
          ),
        const SizedBox(height: 16),
        Text('Produk', style: textTheme.titleMedium),
        if (detail.products.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('Shelf ini belum berisi produk.')),
        for (final (index, p) in detail.products.indexed)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: detail.compared.contains(p.id),
            onChanged: (_) => _toggleCompare(detail, p.id),
            title: Text(p.name),
            subtitle: Text([p.brand, p.quantity].where((s) => s.isNotEmpty).join(' · ')),
            secondary: detail.isOwner
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Naikkan ${p.name}',
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: index == 0 ? null : () => _move(detail, index, -1),
                    ),
                    IconButton(
                      tooltip: 'Turunkan ${p.name}',
                      icon: const Icon(Icons.arrow_downward),
                      onPressed: index == detail.products.length - 1 ? null : () => _move(detail, index, 1),
                    ),
                    IconButton(
                      tooltip: 'Keluarkan ${p.name}',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => _write('DELETE', '${_url}products/${p.id}/', 'Produk dikeluarkan dari shelf.'),
                    ),
                  ])
                : null,
          ),
        if (detail.compared.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Perbandingan', style: textTheme.titleMedium),
          Text('Centang hingga $maxCompared produk. Nilai terbaik ditandai hijau.', style: textTheme.bodySmall),
          if (loggedIn)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Terapkan preferensi'),
              subtitle: const Text('Baris sesuai preferensimu tampil paling atas.'),
              value: _usePreferences,
              onChanged: (v) {
                _usePreferences = v;
                _chosen = detail.compared;
                _reload();
              },
            ),
          const SizedBox(height: 8),
          ComparisonTable(
            detail: detail,
            onChoose: loggedIn ? (product) => _choose(detail, product) : null,
            onDetail: (product) => Navigator.push(
                context, MaterialPageRoute(builder: (_) => ProductDetailPage(id: product.id))),
            onCorrect: (cell, fields) async {
              if (await openCorrectionForm(context, productId: cell.productId, fields: fields)) _reload();
            },
          ),
          if (needsData(detail.rows))
            Card(
              color: const Color(0xFFFDF3DC),
              margin: const EdgeInsets.only(top: 16),
              child: ListTile(
                title: const Text('Sebagian produk belum punya data lengkap.'),
                subtitle: const Text('Bantu lengkapi supaya semua produk bisa dibandingkan setara.'),
                trailing: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DataCorrectionPage())),
                  child: const Text('Buka Antrean Data'),
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
                Text('Cara membaca tabel ini', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('Sorotan hijau menandai nilai terbaik. Baris bertanda ★ mengikuti preferensimu.'),
                Text('"Tidak diketahui" berarti data belum tersedia, bukan nilai buruk.'),
              ]),
            ),
          ),
        ],
      ],
    );
  }

  void _move(ShelfDetail detail, int index, int step) {
    final ids = [for (final p in detail.products) p.id];
    ids.insert(index + step, ids.removeAt(index));
    _write('PUT', '${_url}products/order/', 'Urutan produk disimpan.', {'products': ids});
  }

  Future<void> _choose(ShelfDetail detail, ShelfProduct product) async {
    try {
      final r = await sendJson(context.read<CookieRequest>(), 'POST', '$baseUrl/api/v1/preferences/decisions/', {
        'product_id': product.id,
        'shelf_id': detail.shelf.id,
        'compared_product_ids': detail.compared,
      });
      if (!mounted) return;
      _snack(r.status == 201 ? '${product.name} dicatat di Riwayat Keputusan.' : apiError(r.data), success: r.status == 201);
    } on Exception {
      if (mounted) _snack('Gagal menghubungi server. Coba lagi.', success: false);
    }
  }
}

class ComparisonTable extends StatelessWidget {
  const ComparisonTable({super.key, required this.detail, this.onChoose, this.onDetail, this.onCorrect});

  final ShelfDetail detail;

  /// Records the chosen product as a decision. Null hides the "Pilih ini" row (guests).
  final void Function(ShelfProduct product)? onChoose;

  /// Opens the product page. Null hides the "Detail" button.
  final void Function(ShelfProduct product)? onDetail;

  /// Opens the correction form for an unknown cell with the given fields.
  final void Function(ComparisonCell cell, List<String> fields)? onCorrect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 16,
        headingRowHeight: 120,
        dataRowMaxHeight: 112,
        columns: [
          const DataColumn(label: Text('Kriteria')),
          for (final p in detail.comparedProducts)
            DataColumn(
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (p.imageUrl.isNotEmpty)
                    Image.network(p.imageUrl, height: 56, width: 56, fit: BoxFit.contain, semanticLabel: p.name,
                        errorBuilder: (_, _, _) => const SizedBox(height: 56)),
                  Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ),
        ],
        rows: [
          for (final row in detail.rows)
            DataRow(cells: [
              DataCell(Text(row.preferred ? '${row.label} ★' : row.label,
                  semanticsLabel: row.preferred ? '${row.label}, sesuai preferensimu' : null)),
              for (final cell in row.cells)
                DataCell(switch (row.correctionFields(cell)) {
                  final fields? when onCorrect != null => TextButton(
                      onPressed: () async {
                        if (await _showUnknownSheet(context, row.label)) onCorrect!(cell, fields);
                      },
                      child: Text('${row.display(cell)}\nBantu lengkapi', textAlign: TextAlign.center),
                    ),
                  _ when row.kind == 'nutri' && nutriColors.containsKey(cell.value) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: nutriColors[cell.value], borderRadius: BorderRadius.circular(4)),
                      child: Text(row.display(cell),
                          style: TextStyle(fontWeight: FontWeight.bold, color: cell.value == 'c' ? Colors.black : Colors.white),
                          semanticsLabel: 'Nutri-Score ${row.display(cell)}'),
                    ),
                  _ => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: cell.best
                          ? BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(4))
                          : null,
                      child: Text(
                        [row.display(cell), ?row.bestTag(cell)].join('\n'),
                        style: TextStyle(fontWeight: cell.best ? FontWeight.bold : null),
                        semanticsLabel: cell.best ? '${row.display(cell)}, terbaik' : null,
                      ),
                    ),
                }),
            ]),
          if (onChoose != null || onDetail != null)
            DataRow(cells: [
              const DataCell(Text('Aksi')),
              for (final p in detail.comparedProducts)
                DataCell(Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (onChoose != null)
                    FilledButton.tonal(
                      onPressed: () => onChoose!(p),
                      child: Text('Pilih ini', semanticsLabel: 'Pilih ${p.name}'),
                    ),
                  if (onDetail != null)
                    TextButton(
                      onPressed: () => onDetail!(p),
                      child: Text('Detail', semanticsLabel: 'Detail ${p.name}'),
                    ),
                ])),
            ]),
        ],
      ),
    );
  }
}

Future<bool> _showUnknownSheet(BuildContext context, String metric) async {
  final go = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: CorrectionColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(CorrectionSizes.inset),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(CorrectionSizes.gapMd),
            decoration: CorrectionDecorations.field,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, color: CorrectionColors.muted),
              const SizedBox(width: CorrectionSizes.gapSm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$metric \u00b7 Tidak diketahui', style: CorrectionText.itemTitle),
                  Text('Data $metric resmi belum tersedia untuk produk ini.', style: CorrectionText.bodyMuted),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: CorrectionSizes.gapMd),
          const Text(
            'Nilai yang belum tersedia tetap tampil sebagai "Tidak diketahui" agar perbandingan tetap jujur.',
            textAlign: TextAlign.center,
            style: CorrectionText.bodyMuted,
          ),
          const SizedBox(height: CorrectionSizes.gapMd),
          FilledButton.icon(
            style: CorrectionButtons.primary(background: CorrectionColors.soft, foreground: CorrectionColors.primary),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.add),
            label: const Text('Bantu lengkapi data'),
          ),
        ]),
      ),
    ),
  );
  return go == true;
}
