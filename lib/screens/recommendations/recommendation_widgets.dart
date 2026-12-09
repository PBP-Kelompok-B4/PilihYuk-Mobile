import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;
import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_api.dart';

class RecommendationSearch extends StatelessWidget {
  const RecommendationSearch({
    super.key,
    required this.controller,
    required this.label,
    required this.onSearch,
  });
  final TextEditingController controller;
  final String label;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => onSearch(),
    style: CorrectionText.body,
    decoration: CorrectionInputs.decoration(hint: label).copyWith(
      suffixIcon: IconButton(
        tooltip: 'Cari',
        icon: const Icon(Icons.search),
        onPressed: onSearch,
      ),
    ),
  );
}

class RecommendationPagination extends StatelessWidget {
  const RecommendationPagination({
    super.key,
    required this.page,
    required this.numPages,
    required this.onPage,
  });
  final int page, numPages;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Halaman sebelumnya',
        icon: const Icon(Icons.chevron_left),
        onPressed: page > 1 ? () => onPage(page - 1) : null,
      ),
      Flexible(
        child: Text(
          'Halaman $page dari $numPages',
          textAlign: TextAlign.center,
          style: CorrectionText.meta,
        ),
      ),
      IconButton(
        tooltip: 'Halaman berikutnya',
        icon: const Icon(Icons.chevron_right),
        onPressed: page < numPages ? () => onPage(page + 1) : null,
      ),
    ],
  );
}

class RecommendationLoadError extends StatelessWidget {
  const RecommendationLoadError({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Data tidak dapat dimuat.',
            textAlign: TextAlign.center,
            style: CorrectionText.bodyMuted,
          ),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

void showRecommendationError(BuildContext context, Object error) {
  showToast(
    context,
    error is RecommendationApiException
        ? error.message
        : 'Gagal menghubungi server. Coba lagi.',
    success: false,
  );
}

class RecommendationProductSummary extends StatelessWidget {
  const RecommendationProductSummary({
    super.key,
    required this.product,
    this.label,
  });
  final RecommendationProduct product;
  final String? label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (label != null) Text(label!, style: CorrectionText.label),
      Text(product.title, style: CorrectionText.itemTitle),
      if (product.brand.isNotEmpty)
        Text(product.brand, style: CorrectionText.caption),
      Text(product.metrics, style: CorrectionText.caption),
    ],
  );
}

/// White card with a title, as in the mobile Figma.
class RecommendationSection extends StatelessWidget {
  const RecommendationSection({
    super.key,
    required this.children,
    this.title,
    this.intro,
  });
  final String? title, intro;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: CorrectionSizes.gapMd),
    padding: const EdgeInsets.all(CorrectionSizes.gapMd),
    decoration: CorrectionDecorations.card,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) Text(title!, style: CorrectionText.cardTitle),
        if (intro != null) ...[
          const SizedBox(height: 6),
          Text(intro!, style: CorrectionText.meta),
        ],
        if (title != null || intro != null)
          const SizedBox(height: CorrectionSizes.gapSm),
        ...children,
      ],
    ),
  );
}

class RecommendationNote extends StatelessWidget {
  const RecommendationNote(this.text, {super.key, this.warning = false});
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: warning ? CorrectionColors.warningSoft : CorrectionColors.soft,
      borderRadius: CorrectionSizes.controlRadius,
    ),
    child: Text(
      text,
      style: TextStyle(
        color: warning ? CorrectionColors.warning : CorrectionColors.primary,
        fontSize: 13,
        height: 1.5,
      ),
    ),
  );
}

class ReplacedBy extends StatelessWidget {
  const ReplacedBy({super.key});

  @override
  Widget build(BuildContext context) => const Text(
    '↓ digantikan oleh',
    style: TextStyle(
      color: CorrectionColors.primary,
      fontSize: 13,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// Source and replacement stacked with "digantikan oleh" between, the replacement on green.
class RecommendationPairCard extends StatelessWidget {
  const RecommendationPairCard({
    super.key,
    required this.item,
    this.onTap,
    this.footer = const [],
    this.showMetrics = false,
    this.reasonLines,
  });
  final CommunityRecommendation item;
  final VoidCallback? onTap;
  final List<Widget> footer;
  final bool showMetrics;
  final int? reasonLines;

  Widget _product(RecommendationProduct product, {bool replacement = false}) =>
      Container(
        width: double.infinity,
        color: replacement ? CorrectionColors.soft : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(product.title, style: CorrectionText.itemTitle),
            if (product.brand.isNotEmpty)
              Text(product.brand, style: CorrectionText.caption),
            if (showMetrics)
              Text(product.metrics, style: CorrectionText.caption),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    const line = Divider(height: 1, color: CorrectionColors.border);
    return Container(
      margin: const EdgeInsets.only(bottom: CorrectionSizes.gapMd),
      decoration: CorrectionDecorations.card,
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _product(item.source),
              line,
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ReplacedBy(),
              ),
              line,
              _product(item.replacement, replacement: true),
              line,
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  item.reason,
                  maxLines: reasonLines,
                  overflow: reasonLines == null ? null : TextOverflow.ellipsis,
                  style: CorrectionText.body,
                ),
              ),
              for (final widget in footer) ...[line, widget],
            ],
          ),
        ),
      ),
    );
  }
}

/// Agree and disagree counts, as on the Figma cards.
class RecommendationCounts extends StatelessWidget {
  const RecommendationCounts({super.key, required this.item});
  final CommunityRecommendation item;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        const Icon(
          Icons.thumb_up_outlined,
          size: 18,
          color: CorrectionColors.primary,
        ),
        const SizedBox(width: 4),
        Text(
          '${item.agreeCount}',
          style: const TextStyle(
            color: CorrectionColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 12),
        const Icon(
          Icons.thumb_down_outlined,
          size: 18,
          color: CorrectionColors.muted,
        ),
        const SizedBox(width: 4),
        Text('${item.disagreeCount}', style: CorrectionText.meta),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Skor bersih: ${item.score}',
            textAlign: TextAlign.end,
            style: CorrectionText.caption,
          ),
        ),
      ],
    ),
  );
}

/// "Setuju" and "Tidak setuju" on a card. Tapping the active one withdraws the vote.
class RecommendationCardVotes extends StatelessWidget {
  const RecommendationCardVotes({
    super.key,
    required this.item,
    required this.onVote,
    this.busy = false,
  });
  final CommunityRecommendation item;
  final ValueChanged<int> onVote;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final agreed = item.viewerVote == 1;
    final disagreed = item.viewerVote == -1;
    const shape = RoundedRectangleBorder(
      borderRadius: CorrectionSizes.controlRadius,
    );
    const text = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: busy ? null : () => onVote(1),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, CorrectionSizes.touchTarget),
              backgroundColor: agreed
                  ? CorrectionColors.primary
                  : CorrectionColors.soft,
              foregroundColor: agreed ? Colors.white : CorrectionColors.primary,
              textStyle: text,
              shape: shape,
            ),
            icon: Icon(
              agreed ? Icons.thumb_up : Icons.thumb_up_outlined,
              size: 18,
            ),
            label: const Text('Setuju'),
          ),
          TextButton(
            onPressed: busy ? null : () => onVote(-1),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, CorrectionSizes.touchTarget),
              foregroundColor: disagreed
                  ? CorrectionColors.rejectedText
                  : CorrectionColors.ink,
              backgroundColor: disagreed ? CorrectionColors.rejectedSoft : null,
              textStyle: text,
              shape: shape,
            ),
            child: const Text('Tidak setuju'),
          ),
        ],
      ),
    );
  }
}

/// Dark pill when selected, like the sort chips in Figma.
class RecommendationChip extends StatelessWidget {
  const RecommendationChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onSelected(),
    showCheckmark: false,
    backgroundColor: CorrectionColors.surface,
    selectedColor: CorrectionColors.ink,
    side: BorderSide(
      color: selected ? CorrectionColors.ink : CorrectionColors.border,
    ),
    shape: const StadiumBorder(),
    labelStyle: TextStyle(
      color: selected ? Colors.white : CorrectionColors.ink,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
  );
}
