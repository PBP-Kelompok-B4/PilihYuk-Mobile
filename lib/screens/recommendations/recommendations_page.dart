import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_api.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_detail_page.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_form_page.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_widgets.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

class RecommendationsPage extends StatefulWidget {
  const RecommendationsPage({super.key, this.api});
  final RecommendationApi? api;

  @override
  State<RecommendationsPage> createState() => _RecommendationsPageState();
}

class _RecommendationsPageState extends State<RecommendationsPage> {
  final _search = TextEditingController();
  String _query = '';
  String _sort = 'terbaru';
  int _page = 1;
  late final _api =
      widget.api ?? RecommendationApi(context.read<CookieRequest>());
  late Future<RecommendationPageData<CommunityRecommendation>> _pending =
      _fetch();

  /// Results of the pages above the current one, kept by "Muat lebih banyak".
  final _earlier = <CommunityRecommendation>[];

  /// Cards updated by a vote on the list, by id.
  final _voted = <int, CommunityRecommendation>{};
  int? _voting;

  Future<RecommendationPageData<CommunityRecommendation>> _fetch() =>
      _api.list(query: _query, sort: _sort, page: _page);

  Future<void> _load(int page, {bool more = false}) async {
    final pending = _api.list(query: _query, sort: _sort, page: page);
    setState(() {
      if (!more) {
        _earlier.clear();
        _voted.clear();
      }
      _page = page;
      _pending = pending;
    });
    // The FutureBuilder renders an error; pull to refresh should still end normally.
    try {
      await pending;
    } catch (_) {}
  }

  void _loadMore(RecommendationPageData<CommunityRecommendation> page) {
    _earlier.addAll(page.results);
    _load(page.page + 1, more: true);
  }

  Future<void> _open(int id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RecommendationDetailPage(api: _api, id: id),
      ),
    );
    if (mounted) await _load(1);
  }

  Future<void> _create() async {
    final item = await Navigator.of(context).push<CommunityRecommendation>(
      MaterialPageRoute(builder: (_) => RecommendationFormPage(api: _api)),
    );
    if (mounted && item != null) await _open(item.id);
  }

  Future<void> _vote(CommunityRecommendation item, int value) async {
    setState(() => _voting = item.id);
    try {
      final updated = await _api.vote(
        item.id,
        item.viewerVote == value ? null : value,
      );
      if (mounted) setState(() => _voted[item.id] = updated);
    } catch (error) {
      if (mounted) showRecommendationError(context, error);
    } finally {
      if (mounted) setState(() => _voting = null);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Widget> _header(bool loggedIn) => [
    const Text('Rekomendasi Komunitas', style: CorrectionText.pageTitle),
    const SizedBox(height: CorrectionSizes.gapSm),
    const Text(
      'Temukan usulan penggantian produk dari pengguna lain. Setiap usulan punya arah, alasan, dan suara komunitas.',
      style: CorrectionText.bodyMuted,
    ),
    const SizedBox(height: CorrectionSizes.gapMd),
    if (loggedIn) ...[
      FilledButton(
        onPressed: _create,
        style: CorrectionButtons.primary(),
        child: const Align(
          alignment: Alignment.centerLeft,
          child: Text('Usulkan Rekomendasi'),
        ),
      ),
      const SizedBox(height: CorrectionSizes.gapMd),
    ],
    const RecommendationNote(
      'Arah rekomendasi penting: "Krimer ABC → Susu UHT Ultra" berarti krimer digantikan susu. Hubungan ini tidak otomatis berlaku sebaliknya.',
    ),
    const SizedBox(height: CorrectionSizes.gapMd),
    const Text('Cari usulan', style: CorrectionText.label),
    const SizedBox(height: CorrectionSizes.gapXs),
    RecommendationSearch(
      controller: _search,
      label: 'Cari produk atau alasan...',
      onSearch: () {
        _query = _search.text.trim();
        _load(1);
      },
    ),
    const SizedBox(height: CorrectionSizes.gapSm),
    Wrap(
      spacing: CorrectionSizes.gapXs,
      runSpacing: CorrectionSizes.gapXs,
      children: [
        for (final (value, label) in [
          ('skor', 'Paling banyak disetujui'),
          ('terbaru', 'Terbaru'),
        ])
          RecommendationChip(
            label: label,
            selected: _sort == value,
            onSelected: () {
              if (_sort != value) {
                _sort = value;
                _load(1);
              }
            },
          ),
      ],
    ),
    const SizedBox(height: CorrectionSizes.gapMd),
  ];

  Widget _card(CommunityRecommendation listed) {
    final item = _voted[listed.id] ?? listed;
    return RecommendationPairCard(
      item: item,
      reasonLines: 3,
      onTap: () => _open(item.id),
      footer: [
        RecommendationCounts(item: item),
        if (item.canVote)
          RecommendationCardVotes(
            item: item,
            busy: _voting != null,
            onVote: (value) => _vote(item, value),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<CookieRequest>().loggedIn;
    return Scaffold(
      appBar: AppBar(title: const Text('Rekomendasi')),
      drawer: const LeftDrawer(),
      body: SafeArea(
        child: FutureBuilder(
          future: _pending,
          builder: (context, snapshot) {
            final done = snapshot.connectionState == ConnectionState.done;
            final page = done && !snapshot.hasError ? snapshot.data : null;
            final items = [..._earlier, ...?page?.results];
            return RefreshIndicator(
              onRefresh: () => _load(1),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(CorrectionSizes.inset),
                children: [
                  if (!done)
                    const Padding(
                      padding: EdgeInsets.only(bottom: CorrectionSizes.gapSm),
                      child: LinearProgressIndicator(
                        color: CorrectionColors.primary,
                      ),
                    ),
                  ..._header(loggedIn),
                  for (final item in items) _card(item),
                  if (!done)
                    const SizedBox.shrink()
                  else if (snapshot.hasError)
                    RecommendationLoadError(onRetry: () => _load(_page))
                  else if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Center(
                        child: Text(
                          'Tidak ada rekomendasi.',
                          style: CorrectionText.bodyMuted,
                        ),
                      ),
                    )
                  else ...[
                    Text(
                      'Menampilkan ${items.length} usulan rekomendasi.',
                      style: CorrectionText.meta,
                    ),
                    if (page!.page < page.numPages) ...[
                      const SizedBox(height: CorrectionSizes.gapSm),
                      OutlinedButton(
                        onPressed: () => _loadMore(page),
                        style: CorrectionButtons.outlined().copyWith(
                          backgroundColor: const WidgetStatePropertyAll(
                            CorrectionColors.surface,
                          ),
                          minimumSize: const WidgetStatePropertyAll(
                            Size.fromHeight(CorrectionSizes.buttonHeight),
                          ),
                        ),
                        child: const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Muat lebih banyak'),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
