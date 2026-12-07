import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/config.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  String? _error;
  bool _loading = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await context
          .read<CookieRequest>()
          .post('$baseUrl/api/v1/auth/password-reset/', {'email': _email.text.trim()});
      if (!mounted) return;
      if (response['status'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(response['message'])));
        Navigator.pop(context);
      } else {
        setState(() => _error = ((response['errors'] ?? {})['email'] as List?)?.join(' ') ?? 'Email tidak valid.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa mengirim tautan sekarang. Coba lagi nanti.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa password')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Lupa password', style: Theme.of(context).textTheme.headlineMedium),
            const Text('Masukkan email akunmu. Kami kirim tautan untuk membuat password baru.'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(labelText: 'Email', prefixIcon: const Icon(Icons.mail_outline), errorText: _error),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi.' : null,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _loading ? null : _submit, child: Text(_loading ? 'Mengirim...' : 'Kirim tautan')),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ingat passwordnya? Masuk')),
          ],
        ),
      ),
    );
  }
}
