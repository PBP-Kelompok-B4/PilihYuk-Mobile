import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_api.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_form_page.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_widgets.dart';

class RecommendationDetailPage extends StatefulWidget {
  const RecommendationDetailPage({
    super.key,
    required this.api,
    required this.id,
  });
  final RecommendationApi api;
  final int id;

  @override
  State<RecommendationDetailPage> createState() =>
      _RecommendationDetailPageState();
}

class _RecommendationDetailPageState extends State<RecommendationDetailPage> {
  late Future<CommunityRecommendation> _pending = widget.api.detail(widget.id);
  bool _saving = false;

  void _reload() => setState(() {
    _pending = widget.api.detail(widget.id);
  });

  Future<void> _vote(CommunityRecommendation item, int value) async {
    setState(() => _saving = true);
    try {
      final updated = await widget.api.vote(
        item.id,
        item.viewerVote == value ? null : value,
      );
      if (mounted) {
        setState(() {
          _pending = Future.value(updated);
        });
      }
    } catch (error) {
      if (mounted) showRecommendationError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit(CommunityRecommendation item) async {
    final result = await Navigator.of(context).push<CommunityRecommendation>(
      MaterialPageRoute(
        builder: (_) => RecommendationFormPage(api: widget.api, item: item),
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _pending = Future.value(result);
      });
    }
  }

  Future<void> _delete(CommunityRecommendation item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tarik rekomendasi?'),
        content: const Text('Rekomendasi dan semua suaranya akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tarik'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.api.delete(item.id);
      if (mounted) Navigator.pop(context);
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
      appBar: AppBar(title: const Text('Detail rekomendasi')),
      body: FutureBuilder(
        future: _pending,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError) {
              return RecommendationLoadError(onRetry: _reload);
            }
            return const Center(child: CircularProgressIndicator());
          }
          final item = snapshot.requireData;
          final labels = [
            (1, 'Setuju', item.agreeCount),
            (0, 'Netral', item.neutralCount),
            (-1, 'Tidak setuju', item.disagreeCount),
          ];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                item.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              for (final (label, product) in [
                ('Produk asal', item.source),
                ('Produk pengganti', item.replacement),
              ])
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: RecommendationProductSummary(
                      product: product,
                      label: label,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                'Alasan penggantian',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(item.reason),
              const Divider(height: 32),
              Text(
                'Skor bersih: ${item.score}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (item.canVote)
                const Text('Ketuk pilihan yang aktif untuk menarik suaramu.'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (value, label, count) in labels)
                    if (item.canVote)
                      FilterChip(
                        label: Text('$label · $count'),
                        selected: item.viewerVote == value,
                        onSelected: _saving ? null : (_) => _vote(item, value),
                      )
                    else
                      Chip(label: Text('$label · $count')),
                ],
              ),
              const SizedBox(height: 8),
              if (item.isOwner) ...[
                const Text(
                  'Kamu tidak dapat memberi suara pada usulanmu sendiri.',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _saving ? null : () => _edit(item),
                      child: const Text('Sunting alasan'),
                    ),
                    TextButton(
                      onPressed: _saving ? null : () => _delete(item),
                      child: const Text('Tarik rekomendasi'),
                    ),
                  ],
                ),
              ] else if (!item.canVote)
                const Text('Masuk untuk memberi suara.'),
              if (_saving) const LinearProgressIndicator(),
            ],
          );
        },
      ),
    ),
  );
}
