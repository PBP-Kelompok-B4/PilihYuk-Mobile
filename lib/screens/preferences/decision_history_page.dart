import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pilihyuk_mobile/models/preferences.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

import 'decision_form_page.dart';
import 'preferences_api.dart';
import 'preferences_session.dart';
import 'preferences_style.dart';

class DecisionHistoryRoute extends StatelessWidget {
  const DecisionHistoryRoute({super.key});

  @override
  Widget build(BuildContext context) => PreferencesSession(
    title: 'Riwayat Keputusan',
    loginLabel: 'Masuk untuk melihat riwayat keputusan',
    builder: (api) => DecisionHistoryPage(api: api),
  );
}

class DecisionHistoryPage extends StatefulWidget {
  const DecisionHistoryPage({super.key, required this.api});
  final PreferencesApi api;

  @override
  State<DecisionHistoryPage> createState() => _DecisionHistoryPageState();
}

class _DecisionHistoryPageState extends State<DecisionHistoryPage> {
  final _search = TextEditingController();
  final _selected = <int>{};
  Map<String, String> _filters = {};
  DateTime? _startDate;
  DateTime? _endDate;
  int _page = 1;
  late Future<DecisionHistory> _history = widget.api.history(_filters, _page);
  List<Decision>? _optimisticItems;
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload({Map<String, String>? filters, int? page}) async {
    if (_busy) return;
    setState(() {
      _filters = filters ?? _filters;
      _page = page ?? _page;
      _selected.clear();
      _history = widget.api.history(_filters, _page);
    });
    try {
      await _history;
    } catch (_) {
      // FutureBuilder displays the request error.
    }
  }

  void _filter(String key, String? value) {
    final next = {..._filters}..remove(key);
    if (value != null && value.isNotEmpty) next[key] = value;
    _reload(filters: next, page: 1);
  }

  String _isoDay(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _chooseDate({required bool start}) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final firstDate = start ? DateTime(2000) : _startDate ?? DateTime(2000);
    final lastDate = start ? _endDate ?? today : today;
    final selected = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: start ? _startDate ?? lastDate : _endDate ?? lastDate,
      helpText: start ? 'Pilih tanggal mulai' : 'Pilih tanggal berakhir',
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (start) {
        _startDate = selected;
      } else {
        _endDate = selected;
      }
    });
  }

  Future<void> _edit([Decision? item]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DecisionFormPage(api: widget.api, initial: item),
      ),
    );
    if (!mounted || saved != true) return;
    _notice(item == null ? 'Keputusan dicatat.' : 'Catatan diperbarui.');
    await _reload(page: item == null ? 1 : _page);
  }

  Future<void> _delete(List<Decision> items, {Decision? single}) async {
    final ids = single == null ? {..._selected} : {single.id};
    if (_busy || ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Hapus keputusan?'),
        content: Text('${ids.length} keputusan akan dihapus dari riwayat.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() {
      _busy = true;
      _optimisticItems = items.where((row) => !ids.contains(row.id)).toList();
    });
    var deleted = false;
    try {
      if (single != null) {
        await widget.api.removeDecision(single.id);
      } else {
        await widget.api.removeDecisions(ids);
      }
      deleted = true;
      if (mounted) _notice('${ids.length} keputusan dihapus.');
    } catch (error) {
      if (mounted) _notice(PreferencesApi.message(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _optimisticItems = null;
        });
      }
    }
    if (mounted && deleted) await _reload();
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final csv = await widget.api.export(_filters);
      if (!mounted) return;
      final file = await FilePicker.saveFile(
        dialogTitle: 'Simpan riwayat keputusan',
        fileName: 'riwayat-keputusan.csv',
        bytes: Uint8List.fromList(utf8.encode(csv)),
        mimeType: 'text/csv',
      );
      if (mounted && file != null) {
        _notice('File riwayat-keputusan.csv tersimpan.');
      }
    } catch (error) {
      if (mounted) _notice(PreferencesApi.message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _clearFilters() {
    _search.clear();
    _startDate = null;
    _endDate = null;
    _reload(filters: {}, page: 1);
  }

  void _applyFilters() {
    FocusScope.of(context).unfocus();
    final query = _search.text.trim();
    final start = _startDate;
    final end = _endDate;
    final next = {..._filters}
      ..remove('q')
      ..remove('dari')
      ..remove('sampai');
    if (query.isNotEmpty) next['q'] = query;
    if (start != null) next['dari'] = _isoDay(start);
    if (end != null) next['sampai'] = _isoDay(end);
    if (start != null || end != null) next.remove('bulan');
    _reload(filters: next, page: 1);
  }

  void _toggleThisMonth() {
    _startDate = null;
    _endDate = null;
    final next = {..._filters}
      ..remove('dari')
      ..remove('sampai');
    if (next.remove('bulan') == null) next['bulan'] = 'ini';
    _reload(filters: next, page: 1);
  }

  Widget _quickFilters(List<Selection> shelves) {
    final shelfId = _filters['shelf'];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Tampilkan:',
          style: preferencesBody.copyWith(color: preferencesMuted),
        ),
        _HistoryFilterPill(
          label: 'Semua',
          selected: _filters.isEmpty,
          onTap: _busy ? null : _clearFilters,
        ),
        _HistoryFilterPill(
          label: 'Bulan ini',
          selected: _filters['bulan'] == 'ini',
          onTap: _busy ? null : _toggleThisMonth,
        ),
        for (final shelf in shelves)
          _HistoryFilterPill(
            key: ValueKey(shelf.id),
            label: shelf.name,
            selected: shelfId == shelf.id.toString(),
            onTap: _busy
                ? null
                : () => _filter(
                    'shelf',
                    shelfId == shelf.id.toString() ? null : shelf.id.toString(),
                  ),
          ),
      ],
    );
  }

  InputDecoration _filterField({String? hint, Widget? prefix, Widget? suffix}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: preferencesBorder),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: preferencesBody.copyWith(
        color: preferencesMuted,
        fontSize: 14,
      ),
      prefixIcon: prefix,
      prefixIconColor: preferencesBrand,
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFFCFBF8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: preferencesBrand),
      ),
    );
  }

  Widget _dateFilterField({required bool start}) {
    final date = start ? _startDate : _endDate;
    final text = date == null
        ? 'Pilih tanggal'
        : MaterialLocalizations.of(context).formatCompactDate(date);
    final label = start ? 'Tanggal mulai' : 'Tanggal berakhir';
    return _HistoryFilterField(
      label: label,
      child: OutlinedButton.icon(
        onPressed: _busy ? null : () => _chooseDate(start: start),
        icon: const Icon(Icons.calendar_today_outlined, size: 17),
        label: Text(text, semanticsLabel: '$label, $text'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          backgroundColor: const Color(0xFFFCFBF8),
          foregroundColor: preferencesInk,
          side: const BorderSide(color: preferencesBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _filterPanel(List<Selection> shelves) {
    final shelfId = int.tryParse(_filters['shelf'] ?? '');
    final selectedShelf = shelves.any((shelf) => shelf.id == shelfId)
        ? shelfId
        : null;
    final fields = [
      _HistoryFilterField(
        label: 'Nama produk atau merek',
        child: TextField(
          // Keep the text scroll offset separate from the tile's expanded flag.
          key: const PageStorageKey('decision-history-search'),
          controller: _search,
          enabled: !_busy,
          style: preferencesBody.copyWith(fontSize: 14),
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _applyFilters(),
          decoration: _filterField(
            hint: 'Cari produk atau merek',
            prefix: const Icon(Icons.search, size: 20),
            suffix: IconButton(
              tooltip: 'Cari',
              onPressed: _busy ? null : _applyFilters,
              icon: const Icon(
                Icons.arrow_forward,
                size: 18,
                color: preferencesBrand,
              ),
            ),
          ),
        ),
      ),
      _HistoryFilterField(
        label: 'Shelf',
        child: InputDecorator(
          decoration:
              _filterField(
                prefix: const Icon(Icons.view_column_outlined, size: 19),
              ).copyWith(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: selectedShelf,
              isExpanded: true,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(Icons.expand_more, color: preferencesBrand),
              style: preferencesBody.copyWith(fontSize: 14),
              hint: const Text('Semua shelf'),
              disabledHint: const Text('Semua shelf'),
              items: [
                const DropdownMenuItem<int>(child: Text('Semua shelf')),
                for (final shelf in shelves)
                  DropdownMenuItem(
                    value: shelf.id,
                    child: Text(
                      shelf.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _busy || shelves.isEmpty
                  ? null
                  : (id) => _filter('shelf', id?.toString()),
            ),
          ),
        ),
      ),
      _dateFilterField(start: true),
      _dateFilterField(start: false),
    ];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: preferencesBorder),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ExpansionTile(
        key: const PageStorageKey('decision-history-filters'),
        initiallyExpanded: true,
        maintainState: true,
        controlAffinity: ListTileControlAffinity.leading,
        minTileHeight: 54,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: preferencesBrand,
        collapsedIconColor: preferencesBrand,
        title: Text(
          'Cari dan filter tanggal',
          style: preferencesTitle.copyWith(fontSize: 16),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 12.0;
              final columns = switch (constraints.maxWidth) {
                >= 820 => 4,
                >= 420 => 2,
                _ => 1,
              };
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final field in fields)
                    SizedBox(width: width, child: field),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: preferencesBrand,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _busy ? null : _applyFilters,
                  child: const Text('Terapkan filter'),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _clearFilters,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Bersihkan filter'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: preferencesPageColor,
    appBar: const PreferencesAppBar(),
    endDrawer: const LeftDrawer(),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<DecisionHistory>(
          future: _history,
          builder: (context, snapshot) {
            final history = snapshot.data;
            final items =
                _optimisticItems ?? history?.items ?? const <Decision>[];
            final waiting = snapshot.connectionState != ConnectionState.done;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1060),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text('Riwayat Keputusan', style: preferencesHeading),
                    const SizedBox(height: 24),
                    const Text(
                      'Catatan produk yang pernah kamu pilih beserta alasannya. '
                      'Riwayat ini bersifat pribadi dan hanya terlihat olehmu.',
                      style: preferencesDescription,
                    ),
                    const SizedBox(height: 24),
                    const PreferencesNotice(
                      'Riwayat bersifat pribadi. Hanya kamu yang dapat melihat produk atau alasan yang kamu pilih.',
                    ),
                    const SizedBox(height: 24),
                    PreferencesAction(
                      label: 'Catat Keputusan Baru',
                      primary: true,
                      onPressed: _busy ? null : _edit,
                    ),
                    const SizedBox(height: 16),
                    PreferencesAction(
                      label: 'Ekspor CSV',
                      onPressed: _busy || waiting || snapshot.hasError
                          ? null
                          : _export,
                    ),
                    const SizedBox(height: 24),
                    _quickFilters(history?.shelves ?? const []),
                    const SizedBox(height: 12),
                    _filterPanel(history?.shelves ?? const []),
                    const SizedBox(height: 16),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _selected.isEmpty
                          ? const SizedBox.shrink()
                          : Padding(
                              key: const ValueKey('selection'),
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FilledButton.icon(
                                  onPressed: _busy || waiting
                                      ? null
                                      : () => _delete(items),
                                  icon: const Icon(Icons.delete_outline),
                                  label: Text(
                                    'Hapus ${_selected.length} pilihan',
                                  ),
                                ),
                              ),
                            ),
                    ),
                    if (waiting || _busy) const LinearProgressIndicator(),
                    if (!waiting && snapshot.hasError) ...[
                      Text(PreferencesApi.message(snapshot.error!)),
                      TextButton(
                        onPressed: () => _reload(),
                        child: const Text('Coba lagi'),
                      ),
                    ] else if (!waiting && history != null) ...[
                      for (final notice in history.notices) Text(notice),
                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            history.total == 0
                                ? 'Belum ada keputusan tersimpan.'
                                : 'Tidak ada keputusan yang cocok dengan filter.',
                          ),
                        ),
                      for (final item in items)
                        Padding(
                          key: ValueKey(item.id),
                          padding: const EdgeInsets.only(bottom: 24),
                          child: _DecisionCard(
                            item: item,
                            selected: _selected.contains(item.id),
                            onSelect: _busy
                                ? null
                                : (value) => setState(() {
                                    if (value == true) {
                                      _selected.add(item.id);
                                    } else {
                                      _selected.remove(item.id);
                                    }
                                  }),
                            onEdit: _busy ? null : () => _edit(item),
                            onDelete: _busy
                                ? null
                                : () => _delete(items, single: item),
                          ),
                        ),
                      _HistorySummary(history: history),
                      if (history.pages > 1)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Halaman sebelumnya',
                              onPressed: _busy || history.page <= 1
                                  ? null
                                  : () => _reload(page: history.page - 1),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text('${history.page} / ${history.pages}'),
                            IconButton(
                              tooltip: 'Halaman berikutnya',
                              onPressed: _busy || history.page >= history.pages
                                  ? null
                                  : () => _reload(page: history.page + 1),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _HistoryFilterField extends StatelessWidget {
  const _HistoryFilterField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(label, style: preferencesBody.copyWith(fontWeight: FontWeight.w600)),
      child,
    ],
  );
}

class _HistoryFilterPill extends StatelessWidget {
  const _HistoryFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 164),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
    selected: selected,
    onSelected: onTap == null ? null : (_) => onTap!(),
    showCheckmark: false,
    backgroundColor: Colors.white,
    selectedColor: preferencesInk,
    disabledColor: selected ? preferencesInk : preferencesNeutral,
    labelStyle: TextStyle(
      color: selected ? Colors.white : preferencesInk,
      fontWeight: FontWeight.w600,
    ),
    shape: const StadiumBorder(),
    side: BorderSide(color: selected ? preferencesInk : preferencesBorder),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
  );
}

class _DecisionCard extends StatelessWidget {
  const _DecisionCard({
    required this.item,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final Decision item;
  final bool selected;
  final ValueChanged<bool?>? onSelect;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final date = item.createdAt;
    final localized = MaterialLocalizations.of(context);
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MEI',
      'JUN',
      'JUL',
      'AGU',
      'SEP',
      'OKT',
      'NOV',
      'DES',
    ];
    final shelfId = item.shelfId;
    final productId = item.productId;
    return PreferencesSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: preferencesNeutral,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      date.day.toString().padLeft(2, '0'),
                      style: preferencesTitle.copyWith(fontSize: 20),
                    ),
                    Text(
                      months[date.month - 1],
                      style: preferencesBody.copyWith(
                        fontSize: 10,
                        color: preferencesMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  shelfId == null || item.shelfName.trim().isEmpty
                      ? 'Tidak diketahui'
                      : item.shelfName,
                  style: preferencesTitle.copyWith(fontSize: 15),
                ),
              ),
              Checkbox(
                semanticLabel: 'Pilih ${item.productName} untuk dihapus',
                value: selected,
                onChanged: onSelect,
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (item.comparedCount case final count?)
                DecoratedBox(
                  decoration: const ShapeDecoration(
                    color: preferencesNeutral,
                    shape: StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      '$count produk dibandingkan',
                      style: preferencesBody.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              Text(
                'Diputuskan ${localized.formatMediumDate(date)}',
                style: preferencesBody.copyWith(
                  color: preferencesMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: preferencesTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ColoredBox(
                    color: const Color(0xFFD9D9DE),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: item.imageUrl.isEmpty
                          ? null
                          : Image.network(
                              item.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.image_not_supported_outlined,
                                size: 18,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DIPILIH',
                        style: preferencesBody.copyWith(
                          color: preferencesBrand,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .4,
                        ),
                      ),
                      Text(
                        item.productName,
                        style: preferencesTitle.copyWith(fontSize: 15),
                      ),
                      if (item.brand.isNotEmpty || item.quantity.isNotEmpty)
                        Text(
                          [
                            item.brand,
                            item.quantity,
                          ].where((value) => value.isNotEmpty).join(' · '),
                          style: preferencesBody.copyWith(
                            color: preferencesMuted,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (item.note.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.format_quote_outlined,
                  color: preferencesMuted,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(item.note, style: preferencesBody)),
              ],
            ),
          if (shelfId != null)
            PreferencesAction(
              label: 'Lihat Shelf',
              onPressed: onEdit == null
                  ? null
                  : () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ShelfDetailPage(shelfId: shelfId),
                      ),
                    ),
            ),
          if (productId != null)
            PreferencesAction(
              label: 'Lihat Produk',
              tonal: true,
              onPressed: onEdit == null
                  ? null
                  : () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProductDetailPage(id: productId),
                      ),
                    ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: onEdit,
                  child: const Text('Ubah catatan'),
                ),
                TextButton(onPressed: onDelete, child: const Text('Hapus')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistorySummary extends StatelessWidget {
  const _HistorySummary({required this.history});
  final DecisionHistory history;

  @override
  Widget build(BuildContext context) => PreferencesSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const Text('Ringkasan', style: preferencesTitle),
        for (final (label, value) in [
          ('Keputusan tercatat', history.total),
          ('Shelf digunakan', history.shelfCount),
          ('Produk berbeda dipilih', history.productCount),
        ]) ...[
          Row(
            children: [
              Expanded(child: Text(label, style: preferencesBody)),
              Text(
                '$value',
                style: preferencesBody.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const Divider(height: 1, color: preferencesBorder),
        ],
      ],
    ),
  );
}
