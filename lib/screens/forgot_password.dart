import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/screens/auth_layout.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';
import 'package:pilihyuk_mobile/screens/data_correction/state_views.dart' show showToast;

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
        showToast(context, response['message']);
        Navigator.pop(context);
      } else {
        setState(() => _error = ((response['errors'] ?? {})['email'] as List?)?.join(' ') ?? response['message'] ?? 'Email tidak valid.');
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
      body: AuthLayout(
        formKey: _formKey,
        title: 'Lupa password',
        description: 'Masukkan email akunmu. Kami kirim tautan untuk membuat password baru.',
        children: [
          AuthField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            serverError: _error,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi.' : null,
          ),
          FilledButton(
            style: CorrectionButtons.primary(),
            onPressed: _loading ? null : _submit,
            child: Text(_loading ? 'Mengirim...' : 'Kirim tautan'),
          ),
          const SizedBox(height: CorrectionSizes.gapMd),
          AuthSwitch(question: 'Ingat passwordnya?', label: 'Masuk', onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
  }
}
