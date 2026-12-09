import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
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

  void _swap() => setState(() {
    final source = _source;
    _source = _replacement;
    _replacement = source;
  });

  Widget _productBox({
    required RecommendationProduct? product,
    required String empty,
    required VoidCallback? onPressed,
  }) {
    final style =
        CorrectionButtons.outlined(
          border: product == null
              ? CorrectionColors.strong
              : CorrectionColors.primary,
        ).copyWith(
          backgroundColor: const WidgetStatePropertyAll(
            CorrectionColors.surface,
          ),
          minimumSize: const WidgetStatePropertyAll(
            Size.fromHeight(CorrectionSizes.buttonHeight),
          ),
          alignment: Alignment.centerLeft,
        );
    final label = product == null
        ? empty
        : [product.title, product.brand].where((s) => s.isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: onPressed,
          style: style,
          child: Text(
            label,
            style: product == null
                ? CorrectionText.bodyMuted
                : CorrectionText.body,
          ),
        ),
        if (product != null) ...[
          const SizedBox(height: 4),
          Text(product.metrics, style: CorrectionText.caption),
        ],
      ],
    );
  }

  Widget _preview() {
    Widget name(RecommendationProduct? product, String empty) => Text(
      product?.title ?? empty,
      style: product == null
          ? CorrectionText.bodyMuted
          : CorrectionText.itemTitle,
    );
    return RecommendationSection(
      title: 'Pratinjau arah',
      intro: 'Inilah yang akan dilihat pengguna lain.',
      children: [
        name(_source, 'Produk asal belum dipilih'),
        const SizedBox(height: 6),
        const ReplacedBy(),
        const SizedBox(height: 6),
        name(_replacement, 'Produk pengganti belum dipilih'),
        const SizedBox(height: CorrectionSizes.gapSm),
        const Text(
          'Pratinjau dibaca satu arah: produk atas digantikan produk bawah.',
          style: CorrectionText.caption,
        ),
      ],
    );
  }

  static const _rules = [
    'Satu usulan mewakili satu arah penggantian.',
    'Sertakan alasan berbasis data gizi atau lingkungan.',
    'Jangan menyertakan klaim medis atau diagnosis.',
    'Pastikan kedua produk memang bisa saling menggantikan.',
  ];

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Sunting alasan' : 'Usulkan Rekomendasi'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(CorrectionSizes.inset),
          children: [
            Text(
              _editing
                  ? 'Rekomendasi › Sunting alasan'
                  : 'Rekomendasi › Usulkan Rekomendasi',
              style: CorrectionText.meta,
            ),
            const SizedBox(height: CorrectionSizes.gapSm),
            Text(
              _editing ? 'Sunting alasan' : 'Usulkan Rekomendasi',
              style: CorrectionText.pageTitle,
            ),
            const SizedBox(height: CorrectionSizes.gapSm),
            Text(
              _editing
                  ? 'Pasangan produk tidak bisa diubah. Perbarui alasanmu di bawah.'
                  : 'Ajukan produk pengganti beserta alasan yang konkret. Usulan akan ditinjau dan diberi suara oleh komunitas.',
              style: CorrectionText.bodyMuted,
            ),
            const SizedBox(height: CorrectionSizes.gapMd),
            RecommendationSection(
              title: 'Pasangan rekomendasi',
              intro: 'Tentukan arah penggantian dengan benar. Arah berpengaruh pada cara usulan ditampilkan. Produk harus sekategori.',
              children: [
                const Text(
                  'Produk asal (yang digantikan)',
                  style: CorrectionText.label,
                ),
                const SizedBox(height: 6),
                _productBox(
                  product: _source,
                  empty: 'Pilih produk asal',
                  onPressed: _editing || _saving
                      ? null
                      : () => _choose(source: true),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Produk ini akan digantikan oleh produk di bawah.',
                  style: CorrectionText.caption,
                ),
                const SizedBox(height: CorrectionSizes.gapSm),
                const ReplacedBy(),
                const SizedBox(height: CorrectionSizes.gapSm),
                const Text('Produk pengganti', style: CorrectionText.label),
                const SizedBox(height: 6),
                _productBox(
                  product: _replacement,
                  empty: 'Pilih produk pengganti',
                  onPressed: _editing || _source == null || _saving
                      ? null
                      : () => _choose(source: false),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Produk ini diusulkan sebagai pengganti.',
                  style: CorrectionText.caption,
                ),
                if (!_editing) ...[
                  const SizedBox(height: CorrectionSizes.gapSm),
                  FilledButton(
                    onPressed:
                        _source == null || _replacement == null || _saving
                        ? null
                        : _swap,
                    style: CorrectionButtons.tonal.copyWith(
                      minimumSize: const WidgetStatePropertyAll(
                        Size.fromHeight(CorrectionSizes.buttonHeight),
                      ),
                      alignment: Alignment.centerLeft,
                    ),
                    child: const Text('Tukar arah'),
                  ),
                ],
              ],
            ),
            RecommendationSection(
              title: 'Alasan',
              intro: 'Jelaskan perbedaan yang membuat produk pengganti lebih sesuai. Gunakan data, bukan klaim kesehatan.',
              children: [
                const Text('Alasan', style: CorrectionText.label),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _reason,
                  enabled: !_saving,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 1000,
                  style: CorrectionText.body,
                  decoration: CorrectionInputs.decoration(
                    hint: 'Contoh: protein lebih tinggi dan gula lebih rendah per 100 g dibanding produk asal.',
                  ),
                  buildCounter:
                      (
                        context, {
                        required currentLength,
                        required isFocused,
                        maxLength,
                      }) => Text(
                        '$currentLength / $maxLength karakter',
                        style: CorrectionText.caption,
                      ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Alasan wajib diisi.'
                      : null,
                ),
                const SizedBox(height: CorrectionSizes.gapSm),
                const RecommendationNote(
                  'Usulan tanpa alasan konkret atau berisi klaim medis akan ditolak oleh moderator.',
                  warning: true,
                ),
              ],
            ),
            if (!_editing) ...[
              _preview(),
              RecommendationSection(
                title: 'Aturan usulan',
                children: [
                  for (final rule in _rules)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('✓  $rule', style: CorrectionText.meta),
                    ),
                ],
              ),
            ],
            FilledButton(
              onPressed: _saving ? null : _submit,
              style: CorrectionButtons.primary(),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _saving
                      ? 'Menyimpan…'
                      : _editing
                      ? 'Simpan perubahan'
                      : 'Kirim Usulan',
                ),
              ),
            ),
            const SizedBox(height: CorrectionSizes.gapXs),
            TextButton(
              onPressed: _saving ? null : () => Navigator.maybePop(context),
              style: TextButton.styleFrom(
                foregroundColor: CorrectionColors.ink,
                alignment: Alignment.centerLeft,
                minimumSize: const Size.fromHeight(
                  CorrectionSizes.buttonHeight,
                ),
              ),
              child: const Text('Batal'),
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
                    Container(
                      margin: const EdgeInsets.only(
                        bottom: CorrectionSizes.gapXs,
                      ),
                      decoration: CorrectionDecorations.card,
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                          title: RecommendationProductSummary(product: product),
                          subtitle: Text(
                            product.category,
                            style: CorrectionText.caption,
                          ),
                          onTap: () => Navigator.pop(context, product),
                        ),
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
