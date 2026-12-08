import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';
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
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      prefixIcon: const Icon(Icons.search),
      suffixIcon: IconButton(
        tooltip: 'Cari',
        icon: const Icon(Icons.arrow_forward),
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
          const Text('Data tidak dapat dimuat.', textAlign: TextAlign.center),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

void showRecommendationError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        error is RecommendationApiException
            ? error.message
            : 'Gagal menghubungi server. Coba lagi.',
      ),
    ),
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
      if (label != null)
        Text(label!, style: Theme.of(context).textTheme.labelMedium),
      Text(product.title, style: Theme.of(context).textTheme.titleMedium),
      if (product.brand.isNotEmpty) Text(product.brand),
      Text(product.metrics),
    ],
  );
}
