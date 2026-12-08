import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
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

  Future<RecommendationPageData<CommunityRecommendation>> _fetch() =>
      _api.list(query: _query, sort: _sort, page: _page);

  Future<void> _load(int page) async {
    final pending = _api.list(query: _query, sort: _sort, page: page);
    setState(() {
      _page = page;
      _pending = pending;
    });
    // The FutureBuilder renders an error; pull to refresh should still end normally.
    try {
      await pending;
    } catch (_) {}
  }

  Future<void> _open(int id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RecommendationDetailPage(api: _api, id: id),
      ),
    );
    if (mounted) await _load(_page);
  }

  Future<void> _create() async {
    final item = await Navigator.of(context).push<CommunityRecommendation>(
      MaterialPageRoute(builder: (_) => RecommendationFormPage(api: _api)),
    );
    if (mounted && item != null) await _open(item.id);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rekomendasi')),
    drawer: const LeftDrawer(),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RecommendationSearch(
                  controller: _search,
                  label: 'Cari produk',
                  onSearch: () {
                    _query = _search.text.trim();
                    _load(1);
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      ('terbaru', 'Terbaru'),
                      ('skor', 'Skor tertinggi'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _sort == value,
                        onSelected: (_) {
                          if (_sort != value) {
                            _sort = value;
                            _load(1);
                          }
                        },
                      ),
                  ],
                ),
                if (context.watch<CookieRequest>().loggedIn)
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add),
                    label: const Text('Buat rekomendasi'),
                  ),
              ],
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
                return RefreshIndicator(
                  onRefresh: () => _load(page.page),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      if (page.results.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 24),
                          child: Center(child: Text('Tidak ada rekomendasi.')),
                        ),
                      for (final item in page.results)
                        Card(
                          child: ListTile(
                            title: Text(item.title),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.reason,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text('Skor bersih: ${item.score}'),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(item.id),
                          ),
                        ),
                      if (page.numPages > 1)
                        RecommendationPagination(
                          page: page.page,
                          numPages: page.numPages,
                          onPage: _load,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
