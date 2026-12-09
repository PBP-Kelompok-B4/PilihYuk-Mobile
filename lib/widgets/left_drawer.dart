import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/screens/data_correction/data_correction_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/screens/register.dart';
import 'package:pilihyuk_mobile/screens/preferences/preferences_page.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendations_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';

class LeftDrawer extends StatefulWidget {
  const LeftDrawer({super.key});

  static final modules = <(String, IconData, Widget Function())>[
    ('Beranda', Icons.home_outlined, () => const BerandaPage()),
    ('Katalog Produk', Icons.inventory_2_outlined, () => const ProductCatalogPage()),
    ('Shelf', Icons.view_column_outlined, () => const ShelvesPage()),
    ('Rekomendasi', Icons.thumb_up_alt_outlined, () => const RecommendationsPage()),
    ('Lengkapi Data', Icons.fact_check_outlined, () => const DataCorrectionPage()),
    ('Preferensi', Icons.tune, () => const PreferencesPage()),
  ];

  @override
  State<LeftDrawer> createState() => _LeftDrawerState();
}

class _LeftDrawerState extends State<LeftDrawer> {
  String? _fetchedName;
  bool _fetching = false;

  void open(Widget page) {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  /// After an app restart the cookies are restored but login's JSON is gone, so ask the server once.
  Future<void> _loadName(CookieRequest request) async {
    _fetching = true;
    try {
      final data = await request.get('$baseUrl/api/v1/auth/me/');
      if (mounted && data is Map && data['display_name'] is String && (data['display_name'] as String).isNotEmpty) {
        setState(() => _fetchedName = data['display_name'] as String);
      }
    } on Exception {
      // The drawer works without a name.
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final request = context.watch<CookieRequest>();
    final loggedIn = request.loggedIn;
    final String? name = loggedIn ? (request.jsonData['display_name'] ?? _fetchedName) : null;
    if (loggedIn && name == null && !_fetching) _loadName(request);
    return Drawer(
      backgroundColor: CorrectionColors.canvas,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CorrectionSizes.inset),
          children: [
            Row(children: [
              const Expanded(child: Text('Menu', style: CorrectionText.sectionTitle)),
              IconButton(
                tooltip: 'Tutup menu',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
            const SizedBox(height: CorrectionSizes.gapSm),
            if (name != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                margin: const EdgeInsets.only(bottom: CorrectionSizes.gapSm),
                decoration: const BoxDecoration(color: CorrectionColors.soft, borderRadius: CorrectionSizes.controlRadius),
                child: Text('${_initials(name)} \u00b7 $name',
                    style: const TextStyle(color: CorrectionColors.primary, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            for (final (title, _, page) in LeftDrawer.modules)
              Padding(
                padding: const EdgeInsets.only(bottom: CorrectionSizes.gapSm),
                child: ListTile(
                  tileColor: CorrectionColors.surface,
                  shape: const RoundedRectangleBorder(
                    borderRadius: CorrectionSizes.controlRadius,
                    side: BorderSide(color: CorrectionColors.border),
                  ),
                  title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right, color: CorrectionColors.muted),
                  onTap: () => open(page()),
                ),
              ),
            const SizedBox(height: CorrectionSizes.gapSm),
            if (loggedIn)
              FilledButton(
                style: CorrectionButtons.primary(),
                onPressed: () async {
                  final response = await request.logout('$baseUrl/api/v1/auth/logout/');
                  if (!context.mounted) return;
                  final ok = response['status'] != false && !request.loggedIn;
                  showToast(context, response['message'] ?? (ok ? 'Berhasil keluar.' : 'Gagal keluar.'), success: ok);
                  open(const BerandaPage());
                },
                child: const Text('Logout'),
              )
            else ...[
              FilledButton(
                style: CorrectionButtons.primary(),
                onPressed: () => open(const LoginPage()),
                child: const Text('Masuk'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(CorrectionSizes.buttonHeight),
                  foregroundColor: CorrectionColors.ink,
                ),
                onPressed: () => open(const RegisterPage()),
                child: const Text('Daftar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
