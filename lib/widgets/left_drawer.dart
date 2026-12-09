import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/screens/data_correction/data_correction_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart'
    show showToast;
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/screens/preferences/decision_history_page.dart';
import 'package:pilihyuk_mobile/screens/preferences/preferences_page.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendations_page.dart';
import 'package:pilihyuk_mobile/screens/register.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ink = Color(0xFF16201A);
const _text = Color(0xFF3C443E);
const _brand = Color(0xFF1E6F4C);
const _tint = Color(0xFFE1EFE6);
const _border = Color(0xFFE4E0D6);

class PilihYukBrand extends StatelessWidget {
  const PilihYukBrand({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 9,
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: _brand,
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Icon(Icons.balance, color: Colors.white, size: 18),
      ),
      const Flexible(
        child: Text(
          'PilihYuk',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _ink,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class LeftDrawer extends StatefulWidget {
  const LeftDrawer({super.key});

  @override
  State<LeftDrawer> createState() => _LeftDrawerState();
}

class _LeftDrawerState extends State<LeftDrawer> {
  bool _loggingOut = false;
  bool _requestedName = false;
  String? _fetchedName;

  Future<void> _loadName(CookieRequest request) async {
    _requestedName = true;
    try {
      final data = await request
          .get('$baseUrl/api/v1/auth/me/')
          .timeout(const Duration(seconds: 10));
      final name = data is Map ? data['display_name'] : null;
      if (mounted && name is String && name.trim().isNotEmpty) {
        setState(() => _fetchedName = name);
      }
    } on Exception {
      // The navigation remains available when account details cannot be loaded.
    }
  }

  void _open(Widget page) {
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _logout(CookieRequest request) async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      final response = await request.logout('$baseUrl/api/v1/auth/logout/');
      if (!request.loggedIn) {
        request.headers.remove('cookie');
        final storage = await SharedPreferences.getInstance();
        await storage.remove('cookies');
      }
      if (!mounted) return;
      final ok = !request.loggedIn;
      showToast(
        context,
        response['message'] ?? (ok ? 'Berhasil keluar.' : 'Gagal keluar.'),
        success: ok,
      );
      if (!request.loggedIn) _open(const BerandaPage());
    } catch (_) {
      if (mounted) {
        showToast(context, 'Tidak bisa keluar. Coba lagi.', success: false);
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = context.watch<CookieRequest>();
    final displayName = request.jsonData['display_name'];
    final name = displayName is String && displayName.trim().isNotEmpty
        ? displayName
        : _fetchedName;
    if (request.loggedIn && name == null && !_requestedName) _loadName(request);
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Drawer(
      width: screenWidth < 480 ? screenWidth : 420,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 68),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(44, 44),
                        ),
                        onPressed: _loggingOut
                            ? null
                            : () => _open(const BerandaPage()),
                        child: const Tooltip(
                          message: 'Beranda',
                          child: PilihYukBrand(),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cari produk',
                    icon: const Icon(Icons.search, color: _text, size: 20),
                    onPressed: _loggingOut
                        ? null
                        : () => _open(const ProductCatalogPage()),
                  ),
                  IconButton(
                    tooltip: 'Tutup navigasi',
                    icon: const Icon(Icons.menu, color: _text, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Menu',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup menu',
                        icon: const Icon(Icons.close, color: _text, size: 20),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (request.loggedIn) ...[
                    _AccountSummary(name: name),
                    const SizedBox(height: 12),
                  ],
                  for (final (label, page) in const <(String, Widget)>[
                    ('Katalog', ProductCatalogPage()),
                    ('Shelf', ShelvesPage()),
                    ('Rekomendasi', RecommendationsPage()),
                    ('Lengkapi Data', DataCorrectionPage()),
                    ('Preferensi', PreferencesPage()),
                    ('Riwayat', DecisionHistoryRoute()),
                  ]) ...[
                    _MenuEntry(
                      label: label,
                      onTap: _loggingOut ? null : () => _open(page),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _MenuEntry(
                    label: 'Akun',
                    onTap: _loggingOut
                        ? null
                        : () => _open(
                            request.loggedIn
                                ? _AccountPage(name: name)
                                : const LoginPage(),
                          ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _brand,
                      minimumSize: const Size(0, 48),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _loggingOut
                        ? null
                        : request.loggedIn
                        ? () => _logout(request)
                        : () => _open(const LoginPage()),
                    child: Text(
                      request.loggedIn
                          ? (_loggingOut ? 'Sedang keluar…' : 'Logout')
                          : 'Masuk',
                    ),
                  ),
                  if (!request.loggedIn) ...[
                    const SizedBox(height: 12),
                    _MenuEntry(
                      label: 'Daftar',
                      onTap: () => _open(const RegisterPage()),
                      showArrow: false,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuEntry extends StatelessWidget {
  const _MenuEntry({
    required this.label,
    required this.onTap,
    this.showArrow = true,
  });
  final String label;
  final VoidCallback? onTap;
  final bool showArrow;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    minTileHeight: 48,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    title: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: _text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (showArrow) ...[
          const SizedBox(width: 5),
          const Icon(Icons.chevron_right, size: 14, color: _text),
        ],
      ],
    ),
  );
}

class _AccountSummary extends StatelessWidget {
  const _AccountSummary({this.name});
  final String? name;

  @override
  Widget build(BuildContext context) {
    final parts = name?.trim().split(RegExp(r'\s+')) ?? const <String>[];
    final initials = parts.isEmpty
        ? ''
        : (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
              .toUpperCase();
    return Container(
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(minHeight: 48),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: _tint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        parts.isEmpty ? 'Akun PilihYuk' : '$initials \u00b7 $name',
        style: const TextStyle(color: _brand, fontSize: 13),
      ),
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage({this.name});
  final String? name;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Akun')),
    drawer: const LeftDrawer(),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: _AccountSummary(name: name),
      ),
    ),
  );
}
