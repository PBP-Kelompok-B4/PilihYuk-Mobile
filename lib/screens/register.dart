import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/screens/auth_layout.dart';
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _fields = {
    'display_name': ('Nama tampilan', Icons.person_outline, TextEditingController()),
    'email': ('Email', Icons.mail_outline, TextEditingController()),
    'password1': ('Password', Icons.lock_outline, TextEditingController()),
    'password2': ('Konfirmasi password', Icons.lock_outline, TextEditingController()),
  };
  Map<String, dynamic> _errors = {};
  bool _loading = false;

  Future<void> _submit(CookieRequest request) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final response = await request.post('$baseUrl/api/v1/auth/register/',
          {for (final e in _fields.entries) e.key: e.value.$3.text});
      if (!mounted) return;
      if (response['status'] == true) {
        showToast(context, 'Akun berhasil dibuat. Silakan masuk.');
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
      } else {
        final errors = Map<String, dynamic>.from(response['errors'] ?? {});
        setState(() => _errors = errors);
        if (errors.isEmpty) showToast(context, response['message'] ?? 'Gagal mendaftar. Coba lagi.', success: false);
      }
    } catch (e) {
      if (mounted) {
        showToast(context, 'Tidak bisa mendaftar sekarang. Coba lagi nanti.', success: false);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.$3.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = context.watch<CookieRequest>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: Navigator.canPop(context) ? 104 : 56,
        leading: Builder(
          builder: (context) => Row(children: [
            if (Navigator.canPop(context)) const BackButton(),
            IconButton(
              tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ]),
        ),
        title: const Text('Daftar'),
      ),
      drawer: const LeftDrawer(),
      body: AuthLayout(
        formKey: _formKey,
        title: 'Buat Akun',
        description: 'Gratis. Tidak perlu kartu kredit. Kamu bisa langsung membuat shelf pertama.',
        children: [
          for (final MapEntry(key: name, value: (label, icon, controller)) in _fields.entries)
            AuthField(
              controller: controller,
              label: label,
              icon: icon,
              obscure: name.startsWith('password'),
              helper: name == 'password2' ? 'Minimal 8 karakter, berisi huruf dan angka.' : null,
              // Pesan validasi dari form Django, misalnya email sudah terdaftar.
              serverError: (_errors[name] as List?)?.join(' '),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi.' : null,
            ),
          if (_errors['__all__'] != null)
            Padding(
              padding: const EdgeInsets.only(bottom: CorrectionSizes.gapMd),
              child: Text((_errors['__all__'] as List).join(' '),
                  style: const TextStyle(color: CorrectionColors.error)),
            ),
          FilledButton(
            style: CorrectionButtons.primary(),
            onPressed: _loading ? null : () => _submit(request),
            child: Text(_loading ? 'Memproses...' : 'Buat Akun'),
          ),
          const SizedBox(height: CorrectionSizes.gapMd),
          AuthSwitch(question: 'Sudah punya akun?', label: 'Masuk',
              onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()))),
        ],
      ),
    );
  }
}
