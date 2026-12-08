import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_api.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_widgets.dart';

class RecommendationFormPage extends StatefulWidget {
  const RecommendationFormPage({super.key, required this.api, this.item});
  final RecommendationApi api;
  final CommunityRecommendation? item;

  @override
  State<RecommendationFormPage> createState() => _RecommendationFormPageState();
}

class _RecommendationFormPageState extends State<RecommendationFormPage> {
  final _form = GlobalKey<FormState>();
  late final _reason = TextEditingController(text: widget.item?.reason);
  late RecommendationProduct? _source = widget.item?.source;
  late RecommendationProduct? _replacement = widget.item?.replacement;
  bool _saving = false;
  bool get _editing => widget.item != null;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _choose({required bool source}) async {
    final product = await Navigator.of(context).push<RecommendationProduct>(
      MaterialPageRoute(
        builder: (_) =>
            _ProductPicker(api: widget.api, source: source ? null : _source),
      ),
    );
    if (!mounted || product == null) return;
    setState(() {
      if (source) {
        if (_source?.id != product.id) _replacement = null;
        _source = product;
      } else {
        _replacement = product;
      }
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final source = _source;
    final replacement = _replacement;
    if (source == null || replacement == null) {
      showRecommendationError(
        context,
        const RecommendationApiException('Pilih produk asal dan pengganti.'),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final result = _editing
          ? await widget.api.edit(widget.item!.id, _reason.text.trim())
          : await widget.api.create(
              source.id,
              replacement.id,
              _reason.text.trim(),
            );
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted) showRecommendationError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Sunting alasan' : 'Buat rekomendasi'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!_editing)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                  'Pilih produk asal, lalu pilih produk yang bisa menggantikannya. Produk harus sekategori.',
                ),
              ),
            if (_source case final product?)
              RecommendationProductSummary(
                product: product,
                label: 'Produk asal',
              ),
            if (!_editing)
              OutlinedButton(
                onPressed: _saving ? null : () => _choose(source: true),
                child: Text(
                  _source == null ? 'Pilih produk asal' : 'Ganti produk asal',
                ),
              ),
            const SizedBox(height: 12),
            if (_replacement case final product?)
              RecommendationProductSummary(
                product: product,
                label: 'Produk pengganti',
              ),
            if (!_editing)
              OutlinedButton(
                onPressed: _source == null || _saving
                    ? null
                    : () => _choose(source: false),
                child: Text(
                  _replacement == null
                      ? 'Pilih produk pengganti'
                      : 'Ganti produk pengganti',
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _reason,
              enabled: !_saving,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Alasan',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Alasan wajib diisi.'
                  : null,
            ),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({required this.api, this.source});
  final RecommendationApi api;
  final RecommendationProduct? source;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  final _search = TextEditingController();
  String _query = '';
  int _page = 1;
  late Future<RecommendationPageData<RecommendationProduct>> _pending =
      _fetch();

  Future<RecommendationPageData<RecommendationProduct>> _fetch() => widget.api
      .products(query: _query, page: _page, sourceId: widget.source?.id);

  void _load(int page) => setState(() {
    _page = page;
    _pending = _fetch();
  });

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.source == null ? 'Pilih produk asal' : 'Pilih produk pengganti',
      ),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: RecommendationSearch(
            controller: _search,
            label: 'Cari nama atau merek',
            onSearch: () {
              _query = _search.text.trim();
              _load(1);
            },
          ),
        ),
        Expanded(
          child: FutureBuilder(
            future: _pending,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return RecommendationLoadError(onRetry: () => _load(_page));
              }
              final page = snapshot.requireData;
              if (page.results.isEmpty) {
                return const Center(
                  child: Text('Tidak ada produk yang cocok.'),
                );
              }
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final product in page.results)
                    Card(
                      child: ListTile(
                        title: RecommendationProductSummary(product: product),
                        subtitle: Text(product.category),
                        onTap: () => Navigator.pop(context, product),
                      ),
                    ),
                  if (page.numPages > 1)
                    RecommendationPagination(
                      page: page.page,
                      numPages: page.numPages,
                      onPage: _load,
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
