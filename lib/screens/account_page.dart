import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/auth_layout.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/data_correction/moderation_page.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast, LoadingView, ErrorView;
import 'package:pilihyuk_mobile/screens/preferences/decision_history_page.dart';
import 'package:pilihyuk_mobile/screens/preferences/preferences_page.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  String _savedName = '';
  String _savedEmail = '';
  final _current = TextEditingController();
  final _old = TextEditingController();
  final _new1 = TextEditingController();
  final _new2 = TextEditingController();
  late Future<void> _load;
  bool _staff = false;
  bool _busy = false;
  Map<String, dynamic> _profileErrors = {};
  Map<String, dynamic> _passwordErrors = {};

  @override
  void initState() {
    super.initState();
    _load = _fetch();
  }

  Future<void> _fetch() async {
    final request = context.read<CookieRequest>();
    final data = await request.get('$baseUrl/api/v1/auth/profile/');
    if (!mounted) return;
    if (data is Map && data['username'] == null && data['detail'] != null) {
      request.loggedIn = false;
      request.headers.remove('cookie');
      await (await SharedPreferences.getInstance()).remove('cookies');
      if (!mounted) return;
      showToast(context, 'Sesi berakhir. Silakan masuk lagi.', success: false);
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false);
      return;
    }
    if (data is! Map || data['username'] == null) throw StateError('Balasan profil tidak dikenali.');
    _fill(data);
  }

  void _fill(dynamic data) {
    _name.text = data['display_name'] ?? '';
    _email.text = data['email'] ?? '';
    _username.text = data['username'] ?? '';
    _savedName = _name.text;
    _savedEmail = _email.text;
    _staff = data['is_staff'] == true;
  }

  String? _err(Map<String, dynamic> errors, String key) => (errors[key] as List?)?.join(' ');

  Future<void> _send(String method, String path, Map<String, String> body, void Function(Map<String, dynamic>) onErrors,
      void Function(dynamic) onOk, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await sendJson(context.read<CookieRequest>(), method, '$baseUrl/api/v1/auth/$path/', body);
      if (!mounted) return;
      if (r.status < 300) {
        onErrors({});
        onOk(r.data);
        showToast(context, done);
      } else {
        final errors = r.data is Map && r.data['errors'] is Map ? Map<String, dynamic>.from(r.data['errors']) : <String, dynamic>{};
        onErrors(errors);
        if (errors.isEmpty) showToast(context, apiError(r.data), success: false);
      }
    } on Exception {
      if (mounted) showToast(context, 'Gagal menghubungi server. Coba lagi.', success: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile() => _send(
        'PATCH',
        'profile',
        {'display_name': _name.text.trim(), 'email': _email.text.trim(), 'current_password': _current.text},
        (e) => setState(() => _profileErrors = e),
        (data) {
          _fill(data);
          _current.clear();
          final request = context.read<CookieRequest>();
          request.jsonData['display_name'] = data['display_name'];
        },
        'Data akun diperbarui.',
      );

  Future<void> _changePassword() => _send(
        'POST',
        'password',
        {'old_password': _old.text, 'new_password1': _new1.text, 'new_password2': _new2.text},
        (e) => setState(() => _passwordErrors = e),
        (_) {
          _old.clear();
          _new1.clear();
          _new2.clear();
        },
        'Password diganti.',
      );

  Future<void> _logout() async {
    if (_busy) return;
    setState(() => _busy = true);
    final request = context.read<CookieRequest>();
    try {
      final response = await request.logout('$baseUrl/api/v1/auth/logout/');
      if (!request.loggedIn) {
        request.headers.remove('cookie');
        await (await SharedPreferences.getInstance()).remove('cookies');
      }
      if (!mounted) return;
      showToast(context, response['message'] ?? 'Berhasil keluar.', success: !request.loggedIn);
      if (!request.loggedIn) {
        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const BerandaPage()), (_) => false);
      }
    } catch (_) {
      if (mounted) showToast(context, 'Tidak bisa keluar. Coba lagi.', success: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _link(String title, String text, Widget page) => Padding(
        padding: const EdgeInsets.only(bottom: CorrectionSizes.gapSm),
        child: ListTile(
          tileColor: CorrectionColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: CorrectionSizes.controlRadius,
            side: BorderSide(color: CorrectionColors.border),
          ),
          title: Text(title, style: CorrectionText.itemTitle),
          subtitle: Text(text, style: CorrectionText.meta),
          trailing: const Icon(Icons.chevron_right, color: CorrectionColors.muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
        ),
      );

  @override
  void dispose() {
    for (final c in [_name, _email, _username, _current, _old, _new1, _new2]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Akun')),
      drawer: const LeftDrawer(),
      body: FutureBuilder<void>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LoadingView();
          if (snapshot.hasError) {
            return ErrorView(message: 'Data akun gagal dimuat.', onRetry: () => setState(() => _load = _fetch()));
          }
          return ListView(
            padding: const EdgeInsets.all(CorrectionSizes.inset),
            children: [
              Text(_name.text.isEmpty ? 'Akun PilihYuk' : _name.text, style: CorrectionText.pageTitle),
              const SizedBox(height: CorrectionSizes.gapLg),
              const Text('Data akun', style: CorrectionText.sectionTitle),
              const SizedBox(height: CorrectionSizes.gapMd),
              AuthField(
                  controller: _username,
                  label: 'Username',
                  icon: Icons.badge_outlined,
                  readOnly: true,
                  helper: 'Dipakai untuk masuk. Ikut berubah bila email diganti.'),
              AuthField(
                  controller: _name,
                  hint: _savedName,
                  label: 'Nama tampilan',
                  icon: Icons.person_outline,
                  serverError: _err(_profileErrors, 'display_name')),
              AuthField(
                  controller: _email,
                  hint: _savedEmail,
                  label: 'Email',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  serverError: _err(_profileErrors, 'email')),
              AuthField(
                  controller: _current,
                  label: 'Password saat ini',
                  icon: Icons.lock_outline,
                  obscure: true,
                  helper: 'Wajib diisi hanya bila kamu mengganti email.',
                  serverError: _err(_profileErrors, 'current_password')),
              FilledButton(
                style: CorrectionButtons.primary(),
                onPressed: _busy ? null : _saveProfile,
                child: const Text('Simpan perubahan'),
              ),
              const SizedBox(height: CorrectionSizes.gapXl),
              const Text('Ganti password', style: CorrectionText.sectionTitle),
              const SizedBox(height: CorrectionSizes.gapMd),
              AuthField(
                  controller: _old,
                  label: 'Password lama',
                  icon: Icons.lock_outline,
                  obscure: true,
                  serverError: _err(_passwordErrors, 'old_password')),
              AuthField(
                  controller: _new1,
                  label: 'Password baru',
                  icon: Icons.lock_outline,
                  obscure: true,
                  helper: 'Minimal 8 karakter, berisi huruf dan angka.',
                  serverError: _err(_passwordErrors, 'new_password1')),
              AuthField(
                  controller: _new2,
                  label: 'Konfirmasi password baru',
                  icon: Icons.lock_outline,
                  obscure: true,
                  serverError: _err(_passwordErrors, 'new_password2')),
              FilledButton(
                style: CorrectionButtons.primary(),
                onPressed: _busy ? null : _changePassword,
                child: const Text('Ganti password'),
              ),
              const SizedBox(height: CorrectionSizes.gapXl),
              const Text('Aktivitasmu', style: CorrectionText.sectionTitle),
              const SizedBox(height: CorrectionSizes.gapMd),
              _link('Preferensi Nutrisi', 'Atur nutrien yang ingin kamu prioritaskan.', const PreferencesPage()),
              _link('Riwayat Keputusan', 'Produk yang pernah kamu pilih beserta alasannya.', const DecisionHistoryRoute()),
              _link('Shelf Saya', 'Shelf buatanmu dan shelf publik yang kamu simpan.', const ShelvesPage(initialTab: 1)),
              if (_staff) _link('Moderasi Data', 'Tinjau pengajuan koreksi data produk.', const ModerationPage()),
              const SizedBox(height: CorrectionSizes.gapMd),
              OutlinedButton(
                style: CorrectionButtons.outlined(),
                onPressed: _logout,
                child: const Text('Logout'),
              ),
            ],
          );
        },
      ),
    );
  }
}
