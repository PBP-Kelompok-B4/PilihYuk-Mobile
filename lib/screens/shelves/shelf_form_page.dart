import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';

/// Creates a shelf, or edits [shelf] when given. Pops with true once saved.
class ShelfFormPage extends StatefulWidget {
  const ShelfFormPage({super.key, this.shelf});

  final Shelf? shelf;

  @override
  State<ShelfFormPage> createState() => _ShelfFormPageState();
}

class _ShelfFormPageState extends State<ShelfFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.shelf?.name);
  late final _context = TextEditingController(text: widget.shelf?.storeContext);
  late final _description = TextEditingController(text: widget.shelf?.description);
  late final _notes = TextEditingController(text: widget.shelf?.notes);
  late bool _isPrivate = widget.shelf?.isPrivate ?? false;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in [_name, _context, _description, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    final shelf = widget.shelf;
    final body = {
      'name': _name.text.trim(),
      'store_context': _context.text.trim(),
      'description': _description.text.trim(),
      'notes': _notes.text.trim(),
      'is_private': _isPrivate,
    };
    try {
      final r = await sendJson(context.read<CookieRequest>(), shelf == null ? 'POST' : 'PUT',
          shelf == null ? '$baseUrl/api/v1/shelves/' : '$baseUrl/api/v1/shelves/${shelf.id}/', body);
      if (!mounted) return;
      if (r.status == 200 || r.status == 201) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(shelf == null ? 'Shelf dibuat.' : 'Perubahan shelf disimpan.')));
        Navigator.pop(context, true);
      } else {
        _showError(apiError(r.data));
      }
    } on Exception {
      _showError('Gagal menghubungi server. Coba lagi.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showError(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.shelf == null ? 'Buat shelf' : 'Edit shelf'),
        // The edit form is only opened from the shelf's detail page, so going back shows the shelf.
        actions: [
          if (widget.shelf != null)
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Lihat Shelf ↗')),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.shelf case final shelf?)
              Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                    Text('Ringkasan', style: Theme.of(context).textTheme.titleSmall),
                    Text('Status: ${shelf.isPrivate ? 'Privat' : 'Publik'}'),
                    Text('Dibuat: ${tanggal(shelf.createdAt)}'),
                    Text('Terakhir diperbarui: ${tanggal(shelf.updatedAt)}'),
                  ]),
                ),
              ),
            _field(_name, 'Nama shelf', 'Mie instan goreng di minimarket', max: 100,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama shelf wajib diisi.' : null),
            _field(_context, 'Konteks', 'Alfamart, kopi pagi di kos, kantin kampus', max: 100),
            _field(_description, 'Deskripsi', 'Kenapa produk-produk ini saling menggantikan?', max: 280, lines: 3),
            _field(_notes, 'Catatan', 'Harganya 3 ribuan', max: 255),
            Text('Visibilitas', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            _visibility(false, 'Publik', 'Semua orang bisa melihat dan menyimpan shelf ini.'),
            _visibility(true, 'Privat', 'Hanya kamu yang bisa melihat shelf ini.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? 'Menyimpan...' : 'Simpan'),
            ),
            if (widget.shelf != null)
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batalkan perubahan')),
          ],
        ),
      ),
    );
  }

  Widget _visibility(bool value, String title, String subtitle) {
    final selected = _isPrivate == value;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? scheme.primaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
      ),
      child: ListTile(
        selected: selected,
        leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: () => setState(() => _isPrivate = value),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, String hint,
          {required int max, int lines = 1, FormFieldValidator<String>? validator}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          maxLength: max,
          maxLines: lines,
          validator: validator,
          decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
        ),
      );
}
