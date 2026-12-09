import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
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
            padding: const EdgeInsets.all(CorrectionSizes.inset),
            children: [
              const Text('Rekomendasi › Detail', style: CorrectionText.meta),
              const SizedBox(height: CorrectionSizes.gapSm),
              Text(item.title, style: CorrectionText.pageTitle),
              const SizedBox(height: CorrectionSizes.gapMd),
              RecommendationPairCard(
                item: item,
                showMetrics: true,
                footer: [RecommendationCounts(item: item)],
              ),
              RecommendationSection(
                title: 'Suara komunitas',
                intro: item.canVote
                    ? 'Ketuk pilihan yang aktif untuk menarik suaramu.'
                    : null,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (value, label, count) in labels)
                        if (item.canVote)
                          FilterChip(
                            label: Text('$label · $count'),
                            selected: item.viewerVote == value,
                            showCheckmark: false,
                            backgroundColor: CorrectionColors.surface,
                            selectedColor: CorrectionColors.primary,
                            side: const BorderSide(
                              color: CorrectionColors.border,
                            ),
                            shape: const StadiumBorder(),
                            labelStyle: TextStyle(
                              color: item.viewerVote == value
                                  ? Colors.white
                                  : CorrectionColors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: _saving
                                ? null
                                : (_) => _vote(item, value),
                          )
                        else
                          Chip(
                            label: Text('$label · $count'),
                            backgroundColor: CorrectionColors.secondary,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                          ),
                    ],
                  ),
                  if (item.isOwner) ...[
                    const SizedBox(height: CorrectionSizes.gapSm),
                    const Text(
                      'Kamu tidak dapat memberi suara pada usulanmu sendiri.',
                      style: CorrectionText.meta,
                    ),
                  ] else if (!item.canVote) ...[
                    const SizedBox(height: CorrectionSizes.gapSm),
                    const Text(
                      'Masuk untuk memberi suara.',
                      style: CorrectionText.meta,
                    ),
                  ],
                ],
              ),
              if (item.isOwner) ...[
                OutlinedButton(
                  onPressed: _saving ? null : () => _edit(item),
                  style: CorrectionButtons.outlined().copyWith(
                    backgroundColor: const WidgetStatePropertyAll(
                      CorrectionColors.surface,
                    ),
                    minimumSize: const WidgetStatePropertyAll(
                      Size.fromHeight(CorrectionSizes.buttonHeight),
                    ),
                  ),
                  child: const Text('Sunting alasan'),
                ),
                const SizedBox(height: CorrectionSizes.gapXs),
                TextButton(
                  onPressed: _saving ? null : () => _delete(item),
                  style: TextButton.styleFrom(
                    foregroundColor: CorrectionColors.error,
                    minimumSize: const Size.fromHeight(
                      CorrectionSizes.buttonHeight,
                    ),
                  ),
                  child: const Text('Tarik rekomendasi'),
                ),
              ],
              if (_saving) const LinearProgressIndicator(),
            ],
          );
        },
      ),
    ),
  );
}
