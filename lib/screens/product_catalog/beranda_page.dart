part of 'product_catalog_page.dart';

// Figma "02 · Mobile Home" (node 285:5831): tokens from the mobile frame.
const _green = Color(0xFF1E6F4C);
const _greenSoft = Color(0xFFE1EFE6);
const _line = Color(0xFFE4E0D6);
const _accent = Color(0xFFDE7A33);
const _paper = Color(0xFFF7F5F0);

/// Beranda, the app's landing page (Figma 02, owned by the catalog module).
/// Shelf data comes from the Shelves API and is drawn with that module's own
/// [ComparisonTable] and [ShelfDetailPage]; without a public shelf the
/// highlight falls back to catalog products, like the web landing page.
class BerandaPage extends StatefulWidget {
  const BerandaPage({super.key});
  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _HomeData {
  const _HomeData({
    this.shelves = const [],
    this.featured,
    this.samples = const [],
    this.shelvesFailed = false,
    this.samplesFailed = false,
  });
  final List<Shelf> shelves;
  final ShelfDetail? featured;
  final List<CatalogProduct> samples;
  final bool shelvesFailed, samplesFailed;
}

class _BerandaPageState extends State<BerandaPage> {
  Future<_HomeData>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _fetch();
  }

  Future<_HomeData> _fetch() async {
    final request = context.read<CookieRequest>();
    const wait = Duration(seconds: 15);
    var shelves = <Shelf>[];
    ShelfDetail? featured;
    var shelvesFailed = false;
    try {
      final data = await request
          .get('$baseUrl/api/v1/shelves/?urutan=populer')
          .timeout(wait);
      // Same rule as the web landing and ShelvesPage: public shelves with at
      // least two products; the highlight must also have been saved.
      shelves = [for (final item in data['results']) Shelf.fromJson(item)]
          .where((s) => s.itemCount >= 2)
          .toList();
      final top = shelves.where((s) => s.saveCount > 0).firstOrNull;
      if (top != null) {
        final detail = await request
            .get('$baseUrl/api/v1/shelves/${top.id}/')
            .timeout(wait);
        if (detail is Map && detail['id'] != null) {
          featured = ShelfDetail.fromJson(Map<String, dynamic>.from(detail));
        }
      }
    } catch (_) {
      shelvesFailed = true;
    }
    var samples = <CatalogProduct>[];
    var samplesFailed = false;
    if (featured == null) {
      try {
        final page = await CatalogApi(request).list(query: '', page: 1);
        samples = page.products.take(4).toList();
      } catch (_) {
        samplesFailed = true;
      }
    }
    return _HomeData(
      shelves: shelves.take(4).toList(),
      featured: featured,
      samples: samples,
      shelvesFailed: shelvesFailed,
      samplesFailed: samplesFailed,
    );
  }

  Future<void> _reload() {
    final next = _fetch();
    setState(() => _data = next);
    return next;
  }

  void _openCatalog() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ProductCatalogPage()),
  );

  void _openShelves() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ShelvesPage()),
  ).then((_) => _refreshAfterReturn());

  /// Saves and logins on the pages above change what Beranda shows.
  void _refreshAfterReturn() {
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _paper,
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      toolbarHeight: 68,
      automaticallyImplyLeading: false,
      titleSpacing: 8,
      shape: const Border(bottom: BorderSide(color: _line)),
      title: Row(
        children: [
          Builder(
            builder: (context) => IconButton(
              tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
              icon: const Icon(Icons.menu, color: _ink),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          IconButton(
            tooltip: 'Cari produk',
            icon: const Icon(Icons.search, color: _ink),
            onPressed: _openCatalog,
          ),
          const Spacer(),
          const _Logo(),
          const SizedBox(width: 12),
        ],
      ),
    ),
    drawer: const LeftDrawer(),
    body: RefreshIndicator(
      onRefresh: _reload,
      child: FutureBuilder<_HomeData>(
        future: _data,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final loading = snapshot.connectionState != ConnectionState.done;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
            children: _gap([
              _Hero(onCatalog: _openCatalog, onShelves: _openShelves),
              if (loading) const _CatalogSkeleton() else ..._highlight(data!),
              const _Eyebrow('Cara kerja'),
              const _Heading(
                'Empat langkah menuju keputusan yang lebih sadar.',
              ),
              for (final (n, title, text) in _steps)
                _InfoCard(mark: n, title: title, text: text),
              const _Eyebrow('Shelf pilihan'),
              const _Heading(
                'Shelf yang dibuat komunitas dan siap dibandingkan.',
              ),
              if (loading)
                const Text(
                  'Memuat shelf...',
                  style: TextStyle(color: _muted, fontSize: 13),
                )
              else if (data!.shelvesFailed)
                _MessageCard(
                  title: 'Shelf pilihan gagal dimuat.',
                  message: 'Periksa koneksi lalu coba lagi.',
                  button: 'Coba lagi',
                  onPressed: _reload,
                )
              else if (data.shelves.isEmpty)
                const Text(
                  'Belum ada shelf publik dengan minimal dua produk.',
                  style: TextStyle(color: _muted, fontSize: 14),
                )
              else
                for (final shelf in data.shelves) _ShelfCard(shelf: shelf),
              _HomeButton(
                label: 'Lihat semua shelf',
                outline: true,
                onPressed: _openShelves,
              ),
              const _Eyebrow('Kenapa PilihYuk'),
              const _Heading('Berbeda dari katalog produk biasa.'),
              for (final (title, text) in _benefits)
                _InfoCard(mark: '✦', title: title, text: text),
              _CallToAction(onCatalog: _openCatalog, onShelves: _openShelves),
              const _Footer(),
            ]),
          );
        },
      ),
    ),
  );

  /// The pinned comparison of the featured shelf, or catalog samples.
  List<Widget> _highlight(_HomeData data) {
    if (data.featured case final detail?) {
      return [
        Text(
          detail.shelf.name,
          style: const TextStyle(
            fontSize: 18,
            height: 1.18,
            fontWeight: FontWeight.bold,
            color: _ink,
          ),
        ),
        Text(
          'Shelf publik · ${detail.shelf.itemCount} produk',
          style: const TextStyle(fontSize: 13, color: _ink),
        ),
        const Text(
          'Geser untuk melihat alternatif →',
          style: TextStyle(fontSize: 13, color: _green),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(18),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: ComparisonTable(detail: detail),
          ),
        ),
        _HomeButton(
          label: 'Buka shelf',
          outline: true,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ShelfDetailPage(shelfId: detail.shelf.id),
            ),
          ).then((_) => _refreshAfterReturn()),
        ),
      ];
    }
    if (data.samplesFailed) {
      return [
        _MessageCard(
          title: 'Data produk gagal dimuat.',
          message: 'Periksa koneksi lalu coba lagi.',
          button: 'Coba lagi',
          onPressed: _reload,
        ),
      ];
    }
    if (data.samples.isEmpty) return const [];
    return [
      const Text(
        'Contoh dari katalog',
        style: TextStyle(
          fontSize: 18,
          height: 1.18,
          fontWeight: FontWeight.bold,
          color: _ink,
        ),
      ),
      Text(
        'Belum ada shelf publik · ${data.samples.length} produk ditampilkan',
        style: const TextStyle(fontSize: 13, color: _ink),
      ),
      for (final product in data.samples)
        _SampleRow(
          product: product,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetailPage(id: product.id),
            ),
          ),
        ),
    ];
  }
}

const _steps = [
  (
    '01',
    'Cari produk',
    'Telusuri produk makanan dan minuman dari katalog Open Food Facts.',
  ),
  (
    '02',
    'Buat atau pilih shelf',
    'Susun kumpulan produk yang benar-benar saling menggantikan.',
  ),
  (
    '03',
    'Bandingkan',
    'Lihat gizi, skor, dan dampak lingkungan berdampingan dalam satu tabel.',
  ),
  ('04', 'Pilih', 'Simpan keputusan beserta alasannya ke riwayat pribadimu.'),
];

const _benefits = [
  (
    'Perbandingan berbasis shelf',
    'Produk dibandingkan dengan alternatif nyata dalam satu keputusan '
        'pembelian, bukan per kategori.',
  ),
  (
    'Preferensi nutrisi dua arah',
    'Maksimalkan protein, batasi gula, atau atur bobotnya. Tabel mengikuti '
        'preferensimu.',
  ),
  (
    'Rekomendasi dari komunitas',
    'Usulan penggantian dari pengguna lain lengkap dengan alasan dan voting.',
  ),
  (
    'Transparansi data',
    'Nilai resmi, estimasi, dan data yang belum tersedia selalu dibedakan.',
  ),
];

/// Figma "Page content" stacks every block with a 24 px gap.
List<Widget> _gap(List<Widget> children) => [
  for (final (i, child) in children.indexed) ...[
    if (i > 0) const SizedBox(height: 24),
    child,
  ],
];

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: _green,
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Icon(Icons.balance, size: 18, color: Colors.white),
      ),
      const SizedBox(width: 9),
      const Text(
        'PilihYuk',
        style: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: _ink,
        ),
      ),
    ],
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onCatalog, required this.onShelves});
  final VoidCallback onCatalog, onShelves;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Sustainable food & diet — data Open Food Facts',
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            fontWeight: FontWeight.bold,
            color: _green,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Bandingkan sebelum pilih.',
          style: TextStyle(
            fontSize: 40,
            height: 1.18,
            fontWeight: FontWeight.bold,
            color: _ink,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Bandingkan gizi dan jejak lingkungan produk yang benar-benar sedang '
          'kamu pilih. Satu shelf, beberapa pilihan, satu keputusan.',
          style: TextStyle(fontSize: 15, height: 1.5, color: _muted),
        ),
        const SizedBox(height: 20),
        _HomeButton(label: 'Cari Produk', onPressed: onCatalog),
        const SizedBox(height: 20),
        _HomeButton(
          label: 'Jelajahi Shelf',
          outline: true,
          onPressed: onShelves,
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final label in [
              'Nutri-Score',
              'Green-Score',
              'NOVA',
              'Data terbuka',
            ])
              _Chip(label),
          ],
        ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 44),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: Color(0xFF3C443E),
      ),
    ),
  );
}

/// Figma "Components / Button": 48 px, radius 10, label at the start.
class _HomeButton extends StatelessWidget {
  const _HomeButton({
    required this.label,
    required this.onPressed,
    this.outline = false,
    this.tonal = false,
  });
  final String label;
  final VoidCallback onPressed;
  final bool outline, tonal;
  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
      alignment: Alignment.centerLeft,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
    if (outline) {
      return OutlinedButton(
        onPressed: onPressed,
        style: style.copyWith(
          backgroundColor: const WidgetStatePropertyAll(Colors.white),
          foregroundColor: const WidgetStatePropertyAll(_ink),
          side: const WidgetStatePropertyAll(BorderSide(color: _line)),
        ),
        child: Text(label),
      );
    }
    return FilledButton(
      onPressed: onPressed,
      style: style.copyWith(
        backgroundColor: WidgetStatePropertyAll(tonal ? _greenSoft : _green),
        foregroundColor: WidgetStatePropertyAll(tonal ? _green : Colors.white),
      ),
      child: Text(label),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 13,
      height: 1.5,
      fontWeight: FontWeight.bold,
      color: _green,
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 24,
      height: 1.18,
      fontWeight: FontWeight.bold,
      color: _ink,
    ),
  );
}

BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  border: Border.all(color: _line),
  borderRadius: BorderRadius.circular(18),
);

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.mark,
    required this.title,
    required this.text,
  });
  final String mark, title, text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: _cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mark,
          style: const TextStyle(
            fontSize: 15,
            height: 1.5,
            fontWeight: FontWeight.bold,
            color: _accent,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            height: 1.18,
            fontWeight: FontWeight.bold,
            color: _ink,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          text,
          style: const TextStyle(fontSize: 14, height: 1.5, color: _muted),
        ),
      ],
    ),
  );
}

class _SampleRow extends StatelessWidget {
  const _SampleRow({required this.product, required this.onTap});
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
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: _line),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 70,
                  height: 70,
                  child: _ProductImage(url: product.imageUrl),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name.isEmpty
                          ? 'Nama tidak tersedia'
                          : product.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    const SizedBox(height: 6),
                    _Pill(
                      text: 'Nutri-Score ${_grade(product.nutritionGrade)}',
                      color: _gradeColor(product.nutritionGrade),
                      foreground: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({required this.shelf});
  final Shelf shelf;
  @override
  Widget build(BuildContext context) {
    void open() => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ShelfDetailPage(shelfId: shelf.id)),
    );
    final meta = [
      shelf.storeContext,
      '${shelf.itemCount} produk',
      shelf.owner,
    ].where((v) => v.trim().isNotEmpty).join(' · ');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      height: 90,
                      child: _ProductImage(
                        url: i < shelf.images.length ? shelf.images[i] : '',
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            meta,
            style: const TextStyle(fontSize: 12, height: 1.5, color: _muted),
          ),
          const SizedBox(height: 14),
          Text(
            shelf.name,
            style: const TextStyle(
              fontSize: 18,
              height: 1.18,
              fontWeight: FontWeight.bold,
              color: _ink,
            ),
          ),
          if (shelf.description.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              shelf.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, height: 1.5, color: _muted),
            ),
          ],
          const SizedBox(height: 14),
          _HomeButton(label: 'Bandingkan', tonal: true, onPressed: open),
        ],
      ),
    );
  }
}

class _CallToAction extends StatelessWidget {
  const _CallToAction({required this.onCatalog, required this.onShelves});
  final VoidCallback onCatalog, onShelves;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _ink,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Siap membandingkan pilihanmu?',
          style: TextStyle(
            fontSize: 24,
            height: 1.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Buat shelf pertamamu, atau mulai dari shelf yang sudah dibuat '
          'komunitas. Tidak perlu akun untuk melihat perbandingan.',
          style: TextStyle(fontSize: 14, height: 1.5, color: Color(0xFFA9B3AB)),
        ),
        const SizedBox(height: 14),
        _HomeButton(label: 'Cari Produk', onPressed: onCatalog),
        const SizedBox(height: 14),
        _HomeButton(
          label: 'Jelajahi Shelf',
          outline: true,
          onPressed: onShelves,
        ),
      ],
    ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer();
  static const _soft = Color(0xFF9BA69C);
  @override
  // Material, not a decorated box: the accordions draw their ink on it.
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF10160F),
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'PilihYuk',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Bandingkan gizi dan jejak lingkungan sebelum pilih satu.',
              style: TextStyle(fontSize: 13, height: 1.5, color: _soft),
            ),
            const SizedBox(height: 22),
            const Text(
              'Proyek Tengah Semester — Pemrograman Berbasis Platform, Fasilkom UI.',
              style: TextStyle(fontSize: 12, height: 1.5, color: _soft),
            ),
            for (final (title, text) in [
              ('Produk', 'Katalog · Shelf · Rekomendasi · Lengkapi Data'),
              (
                'Sumber Data',
                'Open Food Facts · Nutri-Score · Green-Score · NOVA',
              ),
              (
                'Tentang',
                'Tentang PilihYuk · Panduan shelf · Kebijakan data · Kontak',
              ),
            ])
              ExpansionTile(
                title: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                initiallyExpanded: true,
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                expandedAlignment: Alignment.centerLeft,
                textColor: Colors.white,
                collapsedTextColor: Colors.white,
                iconColor: Colors.white,
                collapsedIconColor: Colors.white,
                children: [
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: _soft,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            const Text(
              '© 2026 PilihYuk · Data produk berasal dari Open Food Facts.',
              style: TextStyle(fontSize: 12, height: 1.5, color: _soft),
            ),
            const SizedBox(height: 22),
            const Text(
              'PilihYuk bukan alat diagnosis atau nasihat medis.',
              style: TextStyle(fontSize: 12, height: 1.5, color: _soft),
            ),
          ],
        ),
      ),
    ),
  );
}
