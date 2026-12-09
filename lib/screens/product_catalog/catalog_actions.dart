part of 'product_catalog_page.dart';

class _Editor extends StatefulWidget {
  const _Editor({this.lookup = false, this.deleting = false, this.product});
  final bool lookup, deleting;
  final CatalogProduct? product;
  @override
  State<_Editor> createState() => _EditorState();
}

const _labels = {
  'product_name': 'Nama produk',
  'brand': 'Merek',
  'quantity': 'Jumlah',
  'category': 'Kategori',
  'origin': 'Asal',
  'serving_size': 'Ukuran saji',
  'ingredients_text': 'Komposisi',
  'image_url': 'URL gambar',
  'allergens': 'Alergen (pisahkan dengan koma)',
  'packaging_tags': 'Kemasan (pisahkan dengan koma)',
  'nova_group': 'Kelompok NOVA (1–4)',
  'energy_kcal_100g': 'Energi (kkal)',
  'proteins_100g': 'Protein (g)',
  'fat_100g': 'Lemak (g)',
  'saturated_fat_100g': 'Lemak jenuh (g)',
  'carbohydrates_100g': 'Karbohidrat (g)',
  'sugars_100g': 'Gula (g)',
  'fiber_100g': 'Serat (g)',
  'sodium_100g': 'Natrium (g)',
};

List<String> _gradeChoices(String field) => [
  'unknown',
  'not-applicable',
  if (field == 'environmental_grade') 'a-plus',
  'a',
  'b',
  'c',
  'd',
  'e',
  if (field == 'environmental_grade') 'f',
];

class _EditorState extends State<_Editor> {
  final key = GlobalKey<FormState>();
  final values = <String, String>{};
  bool busy = false;
  String error = '';
  bool needsLogin = false;
  late final barcode = TextEditingController();
  @override
  void dispose() {
    barcode.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final fields = widget.product?.fields ?? {};
    for (final field in _labels.keys) {
      final value = fields[field];
      values[field] = value is List
          ? value.join(', ')
          : value?.toString() ?? '';
    }
    for (final field in ['environmental_grade', 'nutrition_grade']) {
      // Keep the stored grade as is; the dropdown adds it if unsupported.
      values[field] = fields[field]?.toString() ?? 'unknown';
    }
    values['halal_labeled'] = fields['halal_labeled'] == true
        ? 'true'
        : 'false';
  }

  Future<void> submit() async {
    if (busy) return;
    if (!widget.lookup &&
        !widget.deleting &&
        values['product_name']!.trim().isEmpty) {
      setState(() => error = 'Nama produk wajib diisi.');
      return;
    }
    if (!key.currentState!.validate()) return;
    final p = widget.product;
    if (widget.deleting) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Hapus ${p!.name}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() {
      busy = true;
      error = '';
      needsLogin = false;
    });
    try {
      final api = CatalogApi(context.read<CookieRequest>());
      if (widget.deleting) {
        final data = await api.mutate('${p!.id}/delete/', {});
        if (data['deleted'] != true) throw const FormatException();
        if (mounted) Navigator.pop(context, true);
        return;
      }
      final body = {...values};
      for (final k in ['packaging_tags', 'allergens']) {
        final original = p?.fields[k];
        if (original is List && values[k] == original.join(', ')) {
          body[k] = jsonEncode(original);
          continue;
        }
        body[k] = jsonEncode(
          values[k]!
              .split(',')
              .map((v) => v.trim())
              .where((v) => v.isNotEmpty)
              .toList(),
        );
      }
      final data = await api.mutate(
        widget.lookup
            ? 'lookup/'
            : p == null
            ? 'manual/'
            : '${p.id}/edit/',
        widget.lookup ? {'barcode': barcode.text} : body,
      );
      final product = CatalogProduct.fromJson(data);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.lookup && data["created"] == false
                ? "Produk sudah ada di katalog."
                : "Produk berhasil disimpan.",
          ),
        ),
      );
      if (p != null) {
        Navigator.pop(context, product);
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => _ProductDetailPage(id: product.id)),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = catalogErrorText(e);
          needsLogin = e is CatalogFailure && e.needsLogin;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.deleting
            ? 'Hapus produk'
            : widget.lookup
            ? 'Cari lewat barcode'
            : widget.product == null
            ? 'Tambah manual'
            : 'Sunting produk',
      ),
    ),
    body: Form(
      key: key,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.deleting)
            Text(widget.product!.name)
          else if (widget.lookup) ...[
            TextFormField(
              controller: barcode,
              decoration: const InputDecoration(labelText: 'Barcode'),
              keyboardType: TextInputType.number,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Masukkan barcode.' : null,
            ),
            if (!kIsWeb &&
                [
                  TargetPlatform.android,
                  TargetPlatform.iOS,
                ].contains(defaultTargetPlatform))
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final code = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(builder: (_) => const _Scanner()),
                        );
                        if (mounted && code != null) barcode.text = code;
                      },
                child: const Text('Pindai dengan kamera'),
              ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const _Editor()),
                    ),
              child: const Text('Tambah produk manual'),
            ),
          ] else ...[
            for (final e in _labels.entries) ...[
              if (e.key == 'energy_kcal_100g')
                const Text('Informasi gizi per 100 g'),
              TextFormField(
                initialValue: values[e.key],
                decoration: InputDecoration(labelText: e.value),
                onChanged: (v) => values[e.key] = v,
                keyboardType: e.key.endsWith('100g')
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.text,
                validator: (v) {
                  if (e.key == 'product_name' && (v ?? '').trim().isEmpty) {
                    return 'Nama wajib diisi.';
                  }
                  if (e.key.endsWith('100g') && (v ?? '').isNotEmpty) {
                    final n = double.tryParse(v!);
                    if (n == null || !n.isFinite || n < 0) {
                      return 'Masukkan angka tidak negatif.';
                    }
                  }
                  return null;
                },
              ),
            ],
            for (final field in ['nutrition_grade', 'environmental_grade'])
              DropdownButtonFormField<String>(
                initialValue: values[field],
                decoration: InputDecoration(
                  labelText: field == 'nutrition_grade'
                      ? 'Nutri-Score'
                      : 'Green-Score',
                ),
                items: [
                  for (final g in _gradeChoices(field))
                    DropdownMenuItem(value: g, child: Text(_grade(g))),
                  // A stored grade outside the list stays selectable, so
                  // saving another field never overwrites it.
                  if (widget.product?.fields[field]?.toString()
                      case final stored?
                      when !_gradeChoices(field).contains(stored))
                    DropdownMenuItem(
                      value: stored,
                      child: Text('${_grade(stored)} (nilai tersimpan)'),
                    ),
                ],
                onChanged: (g) => values[field] = g!,
              ),
            SwitchListTile(
              title: const Text('Berlabel halal'),
              value: values['halal_labeled'] == 'true',
              onChanged: (v) =>
                  setState(() => values['halal_labeled'] = v.toString()),
            ),
          ],
          if (error.isNotEmpty) Text(error),
          if (needsLogin)
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
              ),
              child: const Text('Masuk'),
            ),
          FilledButton(
            onPressed: busy ? null : submit,
            child: Text(
              busy
                  ? 'Memproses…'
                  : widget.lookup
                  ? 'Cari produk'
                  : widget.deleting
                  ? 'Hapus produk'
                  : 'Simpan',
            ),
          ),
        ],
      ),
    ),
  );
}

class _Scanner extends StatefulWidget {
  const _Scanner();
  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  bool returned = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pindai barcode')),
    body: MobileScanner(
      errorBuilder: (ctx, e) => Center(
        child: TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            e.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Akses kamera ditolak. Izinkan kamera untuk PilihYuk di pengaturan, atau masukkan barcode manual.'
                : 'Kamera tidak tersedia. Masukkan barcode manual.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      onDetect: (capture) {
        for (final b in capture.barcodes) {
          if (!returned &&
              [
                BarcodeFormat.ean8,
                BarcodeFormat.ean13,
                BarcodeFormat.upcA,
                BarcodeFormat.upcE,
                BarcodeFormat.itf14,
              ].contains(b.format) &&
              b.rawValue != null) {
            returned = true;
            Navigator.pop(context, b.rawValue);
            break;
          }
        }
      },
    ),
  );
}

class _History extends StatefulWidget {
  const _History();
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  int page = 1;
  late Future<Map<String, dynamic>> result = fetch();
  Future<Map<String, dynamic>> fetch() =>
      CatalogApi(context.read<CookieRequest>()).history(page);
  void load(int n) => setState(() {
    page = n;
    result = fetch();
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Riwayat lihat')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: result,
      builder: (ctx, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!s.hasData) {
          return Center(
            child: TextButton(
              onPressed: () => load(page),
              child: Text(
                '${s.error == null ? "Riwayat gagal dimuat." : catalogErrorText(s.error!)} Coba lagi',
              ),
            ),
          );
        }
        final data = s.data!;
        return ListView(
          children: [
            if (data['count'] == 0)
              const ListTile(title: Text('Belum ada produk yang dilihat.')),
            for (final row in data['results'])
              ListTile(
                title: Text(row['product_name']),
                subtitle: Text(
                  DateTime.parse(row['viewed_at'])
                      .toLocal()
                      .toString()
                      .split('.')
                      .first,
                ),
                enabled: row['is_active'] == true,
                onTap: () async {
                  await Navigator.push(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => _ProductDetailPage(id: row['product_id']),
                    ),
                  );
                  if (mounted) load(1);
                },
              ),
            if (page > 1)
              TextButton(
                onPressed: () => load(page - 1),
                child: const Text('Sebelumnya'),
              ),
            if (page * data['page_size'] < data['count'])
              TextButton(
                onPressed: () => load(page + 1),
                child: const Text('Berikutnya'),
              ),
          ],
        );
      },
    ),
  );
}
