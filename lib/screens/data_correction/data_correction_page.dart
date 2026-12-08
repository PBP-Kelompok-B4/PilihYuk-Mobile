import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/data_correction.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_api.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_form_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_widgets.dart';
import 'package:pilihyuk_mobile/screens/data_correction/moderation_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/module_navigation.dart';
import 'package:pilihyuk_mobile/screens/data_correction/my_corrections_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/queue_widgets.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

/// Antrean kontribusi: produk yang datanya belum lengkap, dari GET /api/v1/corrections/queue/.
/// Halaman publik, jadi bisa dibuka tanpa masuk.
class DataCorrectionPage extends StatefulWidget {
  const DataCorrectionPage({super.key});

  @override
  State<DataCorrectionPage> createState() => _DataCorrectionPageState();
}

class _DataCorrectionPageState extends State<DataCorrectionPage> {
  String? _sort; // null = urutan bawaan server
  String? _missing; // null = semua jenis data
  int _page = 1;
  late Future<CorrectionQueue> _queue;
  Viewer? _viewer; // hasil me/ terakhir; null = belum ada jawaban atau gagal
  late final CookieRequest _request;
  late final ModuleSession _session;

  // Future dibuat sekali di sini (Tutorial 10), bukan di build.
  @override
  void initState() {
    super.initState();
    _request = context.read<CookieRequest>();
    _session = ModuleSession(_sessionEnded)..attach(_request);
    _queue = _fetch();
    _loadViewer();
  }

  @override
  void dispose() {
    _session.detach(_request);
    super.dispose();
  }

  /// Sesi habis di halaman modul mana pun: sheet login di atas halaman itu. me/ dimuat ulang, masuk lagi atau
  /// tidak, supaya tombol dan gerbang ikut keadaan baru; bila masuk lagi, CorrectionApi mengulang permintaannya.
  Future<bool> _sessionEnded() async {
    final relogged = await handleSessionEnded(context);
    if (mounted) {
      await _loadViewer();
    }
    return relogged;
  }

  /// Status login dan kurator dari GET me/ (KEPUTUSAN F.a), untuk tombol AppBar dan gerbang login.
  Future<void> _loadViewer() async {
    final viewer = await loadViewer(_request);
    if (mounted) {
      setState(() {
        _viewer = viewer;
      });
    }
  }

  Future<CorrectionQueue> _fetch() async {
    final request = context.read<CookieRequest>();
    final url = CorrectionQueue.uri(
      baseUrl,
      sort: _sort,
      missing: _missing,
      page: _page,
    );
    final data = await request.get(url.toString());
    return CorrectionQueue.fromJson(data);
  }

  // Galatnya sudah ditampilkan FutureBuilder, jadi tarik-untuk-muat-ulang cukup menunggu selesai.
  Future<void> _reload() {
    // Kurung kurawal, bukan =>: closure setState tidak boleh mengembalikan Future.
    setState(() {
      _queue = _fetch();
    });
    return _queue.then<void>((_) {}, onError: (Object _) {});
  }

  // Tarik-untuk-muat-ulang juga menanyakan me/ lagi.
  Future<void> _refresh() async {
    await Future.wait([_reload(), _loadViewer()]);
  }

  // Chip, tombol halaman, dan "Bersihkan filter" memakai sort dan missing dari balasan terakhir.
  void _show({required String sort, String? missing, int page = 1}) {
    _sort = sort;
    _missing = missing;
    _page = page;
    _reload();
  }

  /// Gerbang login memakai hasil me/ terakhir. me/ yang gagal ditanyakan lagi saat tombol ditekan;
  /// sesudah masuk lewat sheet, me/ dimuat ulang supaya tombol kurator ikut muncul.
  Future<bool> _ensureLoggedIn() async {
    if (_viewer == null) {
      await _loadViewer();
      if (!mounted) {
        return false;
      }
    }
    final wasLoggedIn = _viewer?.loggedIn ?? false;
    final allowed = await ensureLoggedIn(context, viewer: _viewer);
    if (allowed && !wasLoggedIn && mounted) {
      await _loadViewer();
    }
    return allowed;
  }

  /// Membuka halaman modul. Kalau di sana ada data yang berubah (kirim, tarik, tinjau), antrean dimuat ulang
  /// sekali; untuk form, saat form diganti halaman sukses.
  Future<void> _open(String name, Widget page) async {
    await pushModulePage<Object?>(context, name, page);
    if (mounted && _session.takeChanges()) {
      await _reload();
    }
  }

  Future<void> _contribute(QueueProduct product) async {
    if (!await _ensureLoggedIn()) {
      return;
    }
    if (!mounted) {
      return;
    }
    final focus = [
      for (final entry in product.missing)
        if (entry.correctable) ...entry.fields,
    ];
    await _open(
      'form',
      CorrectionFormPage(productId: product.id, focus: focus),
    );
  }

  Future<void> _openMine() async {
    if (!await _ensureLoggedIn()) {
      return;
    }
    if (!mounted) {
      return;
    }
    await _open('saya', const MyCorrectionsPage());
  }

  // Tombolnya hanya tampil untuk kurator menurut me/; server tetap memeriksa lagi (403 forbidden).
  Future<void> _openModeration() => _open('moderasi', const ModerationPage());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Antrean Data'),
        actions: [
          // Tamu juga melihat tombol ini; menekannya membuka sheet login.
          IconButton(
            tooltip: 'Pengajuan Saya',
            icon: const Icon(Icons.history),
            onPressed: _openMine,
          ),
          if (_viewer?.isStaff ?? false)
            IconButton(
              tooltip: 'Moderasi Data',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: _openModeration,
            ),
        ],
      ),
      drawer: const LeftDrawer(),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<CorrectionQueue>(
          future: _queue,
          builder: (context, snapshot) {
            final loading = snapshot.connectionState != ConnectionState.done;
            // Saat memuat ulang, FutureBuilder masih menyimpan data lama: tampilkan dengan
            // garis progres supaya chip dan daftar tidak hilang.
            if (loading && !snapshot.hasData) {
              return const LoadingView();
            }
            if (snapshot.hasError) {
              return ErrorView(
                message: 'Gagal memuat antrean.',
                onRetry: _reload,
              );
            }
            return _queueView(snapshot.data!, loading);
          },
        ),
      ),
    );
  }

  Widget _queueView(CorrectionQueue queue, bool loading) {
    final previous = queue.previousPage;
    final next = queue.nextPage;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(CorrectionSizes.inset),
      children: [
        if (loading)
          const LinearProgressIndicator(color: CorrectionColors.primary),
        const Text('Antrean Kelengkapan Data', style: CorrectionText.pageTitle),
        const SizedBox(height: CorrectionSizes.gapSm),
        const Text(
          'Bantu lengkapi data produk yang sering muncul di shelf. Nama pengaju tidak ditampilkan.',
          style: CorrectionText.bodyMuted,
        ),
        const SizedBox(height: CorrectionSizes.gapMd),
        const _ContributionGuide(),
        const SizedBox(height: CorrectionSizes.gapMd),
        QueueStatsGrid(
          stats: queue.stats,
          shelfAvailable: queue.shelfAvailable,
        ),
        const SizedBox(height: CorrectionSizes.gapSm),
        const Text('Urutkan:', style: CorrectionText.label),
        const SizedBox(height: CorrectionSizes.gapXs),
        Wrap(
          spacing: CorrectionSizes.gapXs,
          runSpacing: CorrectionSizes.gapXs,
          children: [
            for (final option in queue.sortOptions)
              FilterChoice(
                label: option.label,
                selected: option.key == queue.sort,
                onSelected: () =>
                    _show(sort: option.key, missing: queue.missing),
              ),
          ],
        ),
        const SizedBox(height: CorrectionSizes.gapMd),
        const Text('Data yang kurang', style: CorrectionText.label),
        const SizedBox(height: CorrectionSizes.gapXs),
        Wrap(
          spacing: CorrectionSizes.gapXs,
          runSpacing: CorrectionSizes.gapXs,
          children: [
            FilterChoice(
              label: 'Semua',
              selected: queue.missing == null,
              onSelected: () => _show(sort: queue.sort),
            ),
            for (final option in queue.missingOptions)
              FilterChoice(
                label: option.label,
                selected: option.key == queue.missing,
                onSelected: () => _show(sort: queue.sort, missing: option.key),
              ),
          ],
        ),
        const SizedBox(height: CorrectionSizes.gapMd),
        Text(
          '${formatThousands(queue.count)} produk',
          style: CorrectionText.caption,
        ),
        const SizedBox(height: CorrectionSizes.gapXs),
        if (queue.results.isEmpty)
          _emptyView(queue)
        else ...[
          for (final product in queue.results)
            QueueProductCard(
              product: product,
              maxShelfCount: queue.results
                  .map((p) => p.shelfCount ?? 0)
                  .fold<int>(0, (a, b) => a > b ? a : b),
              onContribute: () => _contribute(product),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: CorrectionSizes.gapXs,
            ),
            child: Text(
              'Menampilkan ${queue.results.length} dari ${formatThousands(queue.count)} produk yang perlu dilengkapi.',
              style: CorrectionText.meta,
            ),
          ),
          PageNav(
            page: queue.page,
            numPages: queue.numPages,
            onPrevious: previous == null
                ? null
                : () => _show(
                    sort: queue.sort,
                    missing: queue.missing,
                    page: previous,
                  ),
            onNext: next == null
                ? null
                : () => _show(
                    sort: queue.sort,
                    missing: queue.missing,
                    page: next,
                  ),
          ),
        ],
      ],
    );
  }

  /// Teks sama dengan web. Filter aktif: "Bersihkan filter" membuang filter jenis data, urutan tetap
  /// (seperti clear_url di web).
  Widget _emptyView(CorrectionQueue queue) {
    if (queue.missing == null) {
      return const EmptyState(
        icon: Icons.check_circle_outline,
        title: 'Semua data produk sudah lengkap.',
        text: 'Terima kasih! Saat ini tidak ada produk aktif yang datanya kosong.',
      );
    }
    return EmptyState(
      icon: Icons.search,
      title: 'Tidak ada produk yang cocok.',
      text: 'Tidak ada produk yang kekurangan data jenis ini. Coba jenis data lain.',
      actionLabel: 'Bersihkan filter',
      onAction: () => _show(sort: queue.sort),
    );
  }
}

/// "Panduan kontribusi" from the Figma queue page: what can be filled in and how.
class _ContributionGuide extends StatelessWidget {
  const _ContributionGuide();

  static const _rules = [
    'Isi sesuai kemasan atau sumber tepercaya seperti Open Food Facts.',
    'Angka gizi ditulis per 100 g; natrium dalam mg.',
    'NOVA diisi 1 sampai 4.',
    'Satu pengajuan bisa berisi beberapa field. Kurator meninjau tiap field sebelum data berubah.',
    'Nama pengaju tidak ditampilkan di antrean.',
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CorrectionColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: CorrectionSizes.cardRadius,
        side: BorderSide(color: CorrectionColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: const Text('Panduan kontribusi', style: CorrectionText.label),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final rule in _rules)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('•  $rule', style: CorrectionText.meta),
              ),
          ],
        ),
      ),
    );
  }
}
