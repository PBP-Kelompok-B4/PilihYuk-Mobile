import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/main.dart' show rememberKey;
import 'package:pilihyuk_mobile/screens/forgot_password.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/screens/register.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _remember = false;

  Future<void> _submit(CookieRequest request) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final response = await request.login('$baseUrl/api/v1/auth/login/', {
        'username': _username.text.trim(),
        'password': _password.text,
        if (_remember) 'remember': 'on',
      });
      if (request.loggedIn) await (await SharedPreferences.getInstance()).setBool(rememberKey, _remember);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(response['message'])));
      if (request.loggedIn) {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const ShelvesPage()));
      }
    } catch (e) {
      // Server mati, tanpa internet, atau balasan bukan JSON (misalnya halaman kunci axes).
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak bisa masuk sekarang. Coba lagi nanti.')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = context.watch<CookieRequest>();
    return Scaffold(
      appBar: AppBar(title: const Text('Masuk')),
      drawer: const LeftDrawer(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Masuk', style: Theme.of(context).textTheme.headlineMedium),
            const Text('Masuk untuk membuat shelf, memberi suara, dan mencatat keputusanmu.'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _username,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email atau username', prefixIcon: Icon(Icons.person_outline)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline)),
              validator: (v) => (v == null || v.isEmpty) ? 'Wajib diisi.' : null,
            ),
            Row(children: [
              Expanded(
                child: CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _remember,
                  onChanged: (v) => setState(() => _remember = v ?? false),
                  title: const Text('Ingat saya selama 30 hari'),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordPage())),
                child: const Text('Lupa password?'),
              ),
            ]),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loading ? null : () => _submit(request),
              child: Text(_loading ? 'Memproses...' : 'Masuk'),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const RegisterPage())),
              child: const Text('Belum punya akun? Daftar sekarang'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const ProductCatalogPage())),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Kembali ke katalog'),
            ),
          ],
        ),
      ),
    );
  }
}
