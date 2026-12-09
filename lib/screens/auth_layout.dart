import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_styles.dart';

/// Shared body of the login, register and forgot password pages (Figma 285:8020).
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.formKey,
    required this.title,
    required this.description,
    required this.children,
  });

  final GlobalKey<FormState> formKey;
  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.all(CorrectionSizes.inset),
        children: [
          Text(title, style: CorrectionText.pageTitle),
          const SizedBox(height: CorrectionSizes.gapXs),
          Text(description, style: CorrectionText.bodyMuted),
          const SizedBox(height: CorrectionSizes.gapLg),
          ...children,
          const SizedBox(height: CorrectionSizes.gapLg),
          const AuthBrandPanel(),
        ],
      ),
    );
  }
}

/// A labelled, filled text field with the icon on the left and an optional server error below.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.helper,
    this.serverError,
    this.validator,
    this.hint,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final String? helper;
  final String? serverError;
  final FormFieldValidator<String>? validator;
  final String? hint;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: CorrectionText.label),
          const SizedBox(height: CorrectionSizes.gapXs),
          Semantics(
            label: label,
            child: TextFormField(
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboardType,
              autofillHints: autofillHints,
              validator: validator,
              readOnly: readOnly,
              decoration: CorrectionInputs.decoration(helper: helper, hint: hint).copyWith(
                prefixIcon: Icon(icon, size: 18, color: CorrectionColors.muted),
              ),
            ),
          ),
          if (serverError != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: CorrectionSizes.gapXs),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: const BoxDecoration(
                color: CorrectionColors.errorSoft,
                borderRadius: CorrectionSizes.controlRadius,
              ),
              child: Text(
                serverError!,
                style: const TextStyle(color: CorrectionColors.error, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Belum punya akun?" followed by a full width ghost button.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({super.key, required this.question, required this.label, required this.onPressed});

  final String question;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(question, style: CorrectionText.bodyMuted),
      TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(CorrectionSizes.touchTarget),
          foregroundColor: CorrectionColors.ink,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: Text(label),
      ),
    ]);
  }
}

/// The green panel under the form, with a fixed example table like the one in the wireframe.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  static const _rows = [('Protein', '9 g', 'Terbaik'), ('Gula', '6 g', 'Terendah'), ('Natrium', '780 mg', 'Terendah')];

  @override
  Widget build(BuildContext context) {
    const onGreen = Colors.white;
    return Container(
      padding: const EdgeInsets.all(CorrectionSizes.inset),
      decoration: const BoxDecoration(
        color: CorrectionColors.primary,
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: onGreen, borderRadius: CorrectionSizes.controlRadius),
              child: const Icon(Icons.balance, color: CorrectionColors.primary, size: 22),
            ),
            const SizedBox(width: CorrectionSizes.gapSm),
            const Text('PilihYuk', style: TextStyle(color: onGreen, fontSize: 20, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: CorrectionSizes.gapLg),
          const Text(
            'Bandingkan sebelum pilih.',
            style: TextStyle(color: onGreen, fontSize: 28, fontWeight: FontWeight.w700, height: 1.15),
          ),
          const SizedBox(height: CorrectionSizes.gapSm),
          Text(
            'Bandingkan gizi dan jejak lingkungan produk yang benar-benar sedang kamu pilih, dalam satu tabel yang mudah dipindai.',
            style: TextStyle(color: onGreen.withValues(alpha: 0.8), fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: CorrectionSizes.gapMd),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: onGreen.withValues(alpha: 0.12),
              borderRadius: const BorderRadius.all(Radius.circular(14)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(
                  child: Text('Mie instan goreng di minimarket',
                      style: TextStyle(color: onGreen, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: CorrectionSizes.gapXs),
                Text('4 produk', style: TextStyle(color: onGreen.withValues(alpha: 0.7), fontSize: 12)),
              ]),
              const SizedBox(height: CorrectionSizes.gapSm),
              Row(spacing: CorrectionSizes.gapXs, children: [
                for (var i = 0; i < 4; i++)
                  const Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFFD9D9DE),
                          borderRadius: CorrectionSizes.controlRadius,
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: CorrectionSizes.gapSm),
              for (final (label, value, tag) in _rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: Text(label, style: TextStyle(color: onGreen.withValues(alpha: 0.85)))),
                    Text(value, style: const TextStyle(color: onGreen, fontWeight: FontWeight.w700)),
                    const SizedBox(width: CorrectionSizes.gapXs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: const BoxDecoration(
                        color: Color(0xFFA8DDBA),
                        borderRadius: BorderRadius.all(Radius.circular(99)),
                      ),
                      child: Text(tag,
                          style: const TextStyle(
                              color: CorrectionColors.hover, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: CorrectionSizes.gapMd),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.verified_user_outlined, color: onGreen.withValues(alpha: 0.85), size: 18),
            const SizedBox(width: CorrectionSizes.gapXs),
            Expanded(
              child: Text(
                'Data dari Open Food Facts. PilihYuk bukan alat diagnosis atau nasihat medis.',
                style: TextStyle(color: onGreen.withValues(alpha: 0.85), fontSize: 13, height: 1.4),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
