import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/preferences.dart';

import 'preferences_api.dart';
import 'preferences_style.dart';

class DecisionFormPage extends StatefulWidget {
  const DecisionFormPage({super.key, required this.api, this.initial});

  final PreferencesApi api;
  final Decision? initial;

  @override
  State<DecisionFormPage> createState() => _DecisionFormPageState();
}

class _DecisionFormPageState extends State<DecisionFormPage> {
  final _form = GlobalKey<FormState>();
  final _search = TextEditingController();
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late Future<DecisionOptions> _options = widget.api.options();
  Timer? _debounce;
  bool _searching = false;
  Selection? _product;
  int? _shelf;
  int _shelfCheck = 0;
  bool _checkingShelf = false;
  String? _shelfError;
  bool _saving = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _note.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _searchProducts() async {
    _debounce?.cancel();
    final query = _search.text.trim();
    final options = widget.api.options(query: query);
    setState(() {
      _searching = true;
      _options = options;
    });

    bool isCurrent() =>
        mounted && identical(_options, options) && _search.text.trim() == query;

    try {
      final result = await options;
      if (!isCurrent()) return;
      _chooseProduct(query.isEmpty ? null : _bestMatch(result.products, query));
    } catch (_) {
      if (isCurrent()) _chooseProduct(null);
      // FutureBuilder displays the search error.
    } finally {
      if (isCurrent()) setState(() => _searching = false);
    }
  }

  Selection? _bestMatch(List<Selection> choices, String query) {
    final keyword = query.toLowerCase();
    int rank(Selection item) {
      final name = item.name.trim().toLowerCase();
      final brand = item.brand.trim().toLowerCase();
      if (name == keyword) return 0;
      if (brand == keyword) return 1;
      if (name.startsWith(keyword)) return 2;
      if (brand.startsWith(keyword)) return 3;
      if (name.contains(keyword)) return 4;
      if (brand.contains(keyword)) return 5;
      return 6;
    }

    Selection? best;
    var score = 6;
    for (final item in choices) {
      final candidate = rank(item);
      if (candidate < score) {
        best = item;
        score = candidate;
      }
    }
    return best;
  }

  void _chooseProduct(Selection? product) {
    if (_product?.id == product?.id) return;
    setState(() {
      _product = product;
      _shelf = null;
      _shelfError = null;
      _checkingShelf = false;
      _shelfCheck++;
    });
  }

  Future<void> _chooseShelf(int? shelf) async {
    final check = ++_shelfCheck;
    final product = _product;
    setState(() {
      _shelf = shelf;
      _shelfError = null;
      _checkingShelf = shelf != null && product != null;
    });
    if (shelf == null || product == null) return;

    String? error;
    try {
      final options = await widget.api.options(
        shelf: shelf,
        query: product.name,
      );
      // A full result can be truncated. Let the save endpoint validate it.
      if (options.products.length < DecisionOptions.productLimit &&
          !options.products.any((item) => item.id == product.id)) {
        error = 'Produk ini tidak ada di shelf yang dipilih.';
      }
    } catch (failure) {
      error = PreferencesApi.message(failure);
    }
    if (!mounted || check != _shelfCheck) return;
    setState(() {
      _checkingShelf = false;
      _shelfError = error;
    });
  }

  Future<void> _save() async {
    if (_saving || _searching || _checkingShelf || _shelfError != null) return;
    if (!_form.currentState!.validate()) return;
    final product = _product;
    if (widget.initial == null && product == null) {
      _notice('Pilih produk yang ingin dicatat.');
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.api.saveDecision(
        id: widget.initial?.id,
        product: product?.id,
        shelf: _shelf,
        note: _note.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) _notice(PreferencesApi.message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  InputDecoration _field({String? hint, String? error, Widget? suffix}) {
    final border = OutlineInputBorder(
      borderSide: const BorderSide(color: preferencesBorder),
      borderRadius: BorderRadius.circular(12),
    );
    return InputDecoration(
      hintText: hint,
      errorText: error,
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: preferencesBrand),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _choices() => FutureBuilder<DecisionOptions>(
    future: _options,
    builder: (context, snapshot) {
      final busy =
          _searching || snapshot.connectionState != ConnectionState.done;
      final options = snapshot.data;
      final products = <int, Selection>{
        ?_product?.id: ?_product,
        for (final item in options?.products ?? const <Selection>[])
          item.id: item,
      };
      final shelves = options?.shelves ?? const <Selection>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const Text('Produk', style: preferencesTitle),
          TextField(
            controller: _search,
            enabled: !_saving,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchProducts(),
            onChanged: (_) {
              _debounce?.cancel();
              setState(() => _searching = true);
              _debounce = Timer(
                const Duration(milliseconds: 350),
                _searchProducts,
              );
            },
            decoration: _field(
              hint: 'Cari nama atau merek produk',
              suffix: IconButton(
                tooltip: 'Cari produk',
                onPressed: _saving ? null : _searchProducts,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          DropdownButtonFormField<int>(
            key: ValueKey(('product', _product?.id)),
            initialValue: _product?.id,
            isExpanded: true,
            decoration: _field(),
            hint: const Text('------'),
            items: [
              for (final item in products.values)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(
                    item.brand.isEmpty
                        ? item.name
                        : '${item.name} · ${item.brand}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _saving || busy || products.isEmpty
                ? null
                : (id) => _chooseProduct(products[id]),
            validator: (_) => _product == null ? 'Pilih produk.' : null,
          ),
          if (busy) const LinearProgressIndicator(color: preferencesBrand),
          if (!busy && snapshot.hasError) ...[
            PreferencesNotice(PreferencesApi.message(snapshot.error!)),
            TextButton(
              onPressed: _searchProducts,
              child: const Text('Coba lagi'),
            ),
          ] else if (!busy && options?.products.isEmpty == true)
            const Text(
              'Tidak ada produk yang cocok dengan pencarian.',
              style: preferencesBody,
            ),
          const SizedBox(height: 6),
          const Text('Shelf asal (opsional)', style: preferencesTitle),
          DropdownButtonFormField<int>(
            key: ValueKey(('shelf', _shelf)),
            initialValue: shelves.any((item) => item.id == _shelf)
                ? _shelf
                : null,
            isExpanded: true,
            decoration: _field(error: _shelfError),
            hint: const Text('-------'),
            items: [
              const DropdownMenuItem<int>(
                child: Text('-------', semanticsLabel: 'Tanpa shelf'),
              ),
              for (final item in shelves)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _saving || busy || _product == null || options == null
                ? null
                : _chooseShelf,
          ),
          if (_checkingShelf)
            const LinearProgressIndicator(color: preferencesBrand),
          if (_shelfError != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _checkingShelf ? null : () => _chooseShelf(_shelf),
                child: const Text('Periksa shelf lagi'),
              ),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final initial = widget.initial;
    final title = initial == null ? 'Catat Keputusan Baru' : 'Ubah Catatan';
    return Scaffold(
      backgroundColor: preferencesPageColor,
      appBar: decisionDetailAppBar(title),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  PreferencesSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        if (initial == null)
                          _choices()
                        else
                          Text(initial.productName, style: preferencesTitle),
                        const Text(
                          'Catatan (opsional)',
                          style: preferencesTitle,
                        ),
                        TextFormField(
                          controller: _note,
                          enabled: !_saving,
                          maxLength: 500,
                          minLines: 3,
                          maxLines: 5,
                          decoration: _field(hint: 'Tulis alasan pilihanmu'),
                          validator: (value) => (value?.runes.length ?? 0) > 500
                              ? 'Catatan maksimal 500 karakter.'
                              : null,
                        ),
                        if (initial == null)
                          Text(
                            'Jumlah produk pembanding dicatat saat keputusan dibuat dari halaman perbandingan Shelf.',
                            style: preferencesBody.copyWith(
                              color: preferencesMuted,
                            ),
                          ),
                        if (_saving)
                          const LinearProgressIndicator(
                            color: preferencesBrand,
                          ),
                        PreferencesAction(
                          label: initial == null
                              ? 'Simpan keputusan'
                              : 'Simpan catatan',
                          primary: true,
                          onPressed:
                              _saving ||
                                  _searching ||
                                  _checkingShelf ||
                                  _shelfError != null
                              ? null
                              : _save,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
