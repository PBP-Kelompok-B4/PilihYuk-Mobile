import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/models/preferences.dart';

import 'preferences_api.dart';
import 'preferences_style.dart';

const _nutrients = {
  'protein': 'Protein',
  'fiber': 'Serat',
  'sugar': 'Gula',
  'sodium': 'Natrium',
  'saturated_fat': 'Lemak jenuh',
  'energy': 'Kalori',
};

class PreferenceFormPage extends StatefulWidget {
  const PreferenceFormPage({super.key, required this.api});

  final PreferencesApi api;

  @override
  State<PreferenceFormPage> createState() => _PreferenceFormPageState();
}

class _PreferenceFormPageState extends State<PreferenceFormPage> {
  List<PreferenceDraft>? _draft;
  List<PreferenceDraft> _saved = [];
  Object? _loadError;
  Future<CombinedPreview>? _preview;
  Timer? _debounce;
  bool _saving = false;
  bool get _dirty =>
      _draft != null &&
      _draft!.indexed.any((entry) {
        final (index, row) = entry;
        final saved = _saved[index];
        return row.active != saved.active ||
            (row.active &&
                (row.direction != saved.direction ||
                    row.weight != saved.weight));
      });

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<PreferenceDraft> _allRows(List<PreferenceDraft> rows) {
    final byNutrient = {for (final row in rows) row.nutrient: row};
    return [
      for (final key in _nutrients.keys)
        byNutrient[key] ??
            PreferenceDraft(
              nutrient: key,
              active: false,
              direction: key == 'protein' || key == 'fiber' ? 'max' : 'min',
              weight: 2,
            ),
    ];
  }

  Future<void> _load() async {
    try {
      final rows = await widget.api.preferences();
      if (!mounted) return;
      setState(() {
        _saved = _allRows(rows);
        _draft = _saved;
        _loadError = null;
      });
      _schedulePreview();
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  void _schedulePreview() {
    _debounce?.cancel();
    setState(() => _preview = null);
    if (!_draft!.any((row) => row.active)) return;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final future = widget.api.preview(_draft!);
      // The preview can finish before its panel is built by the ListView.
      unawaited(future.then<void>((_) {}, onError: (Object _) {}));
      setState(() {
        _preview = future;
      });
    });
  }

  void _change(int index, PreferenceDraft row) {
    setState(() => _draft = [..._draft!]..[index] = row);
    _schedulePreview();
  }

  Future<void> _save() async {
    if (_saving || !_dirty) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.api.saveDraft(_draft!);
      if (!mounted) return;
      setState(() {
        _saved = _allRows(saved);
        _draft = _saved;
      });
      _schedulePreview();
      _notice('Preferensi disimpan.');
    } catch (error) {
      if (mounted) _notice(PreferencesApi.message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _draft;
    final active = rows?.where((row) => row.active).toList() ?? [];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          children: [
            const Text('Profil › Preferensi Nutrisi', style: preferencesBody),
            const SizedBox(height: 24),
            const Text('Preferensi Nutrisi', style: preferencesHeading),
            const SizedBox(height: 24),
            const Text(
              'Atur nutrien mana yang ingin kamu prioritaskan atau batasi. '
              'Preferensi ini mengurutkan tabel pembanding dan menandai nilai terbaik per baris.',
              style: preferencesDescription,
            ),
            const SizedBox(height: 24),
            const PreferencesNotice(
              'Setiap nutrien punya dua arah: Maksimalkan (nilai lebih tinggi lebih baik) '
              'atau Batasi (nilai lebih rendah lebih baik). Bobot menentukan seberapa kuat pengaruhnya pada urutan tabel.',
            ),
            const SizedBox(height: 24),
            const Text('Nutrien yang dibandingkan', style: preferencesTitle),
            const SizedBox(height: 24),
            const Text(
              'Pilih arah dan bobot untuk setiap nutrien yang ingin kamu pakai.',
              style: preferencesBody,
            ),
            const SizedBox(height: 24),
            if (_loadError case final error?) ...[
              PreferencesNotice(PreferencesApi.message(error)),
              TextButton(
                onPressed: () {
                  setState(() => _loadError = null);
                  _load();
                },
                child: const Text('Coba lagi'),
              ),
            ] else if (rows == null)
              const LinearProgressIndicator(color: preferencesBrand)
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 16.0;
                  final columns = constraints.maxWidth >= 720 ? 2 : 1;
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 24,
                    children: [
                      for (final (index, row) in rows.indexed)
                        SizedBox(
                          width: width,
                          child: _NutrientCard(
                            row: row,
                            onChanged: _saving
                                ? null
                                : (changed) => _change(index, changed),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _ActivePreferences(rows: active),
              const SizedBox(height: 24),
              _PreviewPanel(
                active: active.isNotEmpty,
                future: _preview,
                retry: _schedulePreview,
              ),
              const SizedBox(height: 24),
              const PreferencesSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    Text('Bukan nasihat medis', style: preferencesTitle),
                    Text(
                      'Preferensi hanya mengubah cara PilihYuk mengurutkan dan menyorot data. '
                      'PilihYuk tidak memberikan diagnosis atau rekomendasi kesehatan.',
                      style: preferencesBody,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (_saving)
                const LinearProgressIndicator(color: preferencesBrand),
              PreferencesAction(
                label: 'Simpan Preferensi',
                primary: true,
                onPressed: _saving || !_dirty ? null : _save,
              ),
              const SizedBox(height: 24),
              PreferencesAction(
                label: 'Reset',
                onPressed: _saving || active.isEmpty
                    ? null
                    : () {
                        setState(() => _draft = _allRows([]));
                        _schedulePreview();
                      },
              ),
              if (_dirty)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () {
                          setState(() => _draft = _saved);
                          _schedulePreview();
                        },
                  child: const Text('Batalkan perubahan'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

const _nutrientIcons = {
  'protein': Icons.restaurant_outlined,
  'fiber': Icons.grass_outlined,
  'sugar': Icons.cookie_outlined,
  'sodium': Icons.water_drop_outlined,
  'saturated_fat': Icons.opacity_outlined,
  'energy': Icons.local_fire_department_outlined,
};
const _directionOptions = {'max': 'Maksimalkan ↑', 'min': 'Batasi ↓'};
const _weightOptions = {1: 'Rendah', 2: 'Sedang', 3: 'Tinggi'};

class _NutrientCard extends StatelessWidget {
  const _NutrientCard({required this.row, required this.onChanged});
  final PreferenceDraft row;
  final ValueChanged<PreferenceDraft>? onChanged;

  @override
  Widget build(BuildContext context) {
    final label = _nutrients[row.nutrient]!;
    final editable = row.active ? onChanged : null;
    return PreferencesSurface(
      child: Column(
        spacing: 8,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: row.active ? preferencesTint : preferencesNeutral,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    _nutrientIcons[row.nutrient],
                    size: 16,
                    color: row.active ? preferencesBrand : preferencesMuted,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: row.active ? preferencesInk : preferencesMuted,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _PreferenceChoices<String>(
            label: 'Arah $label',
            options: _directionOptions,
            value: row.active ? row.direction : null,
            onChanged: editable == null
                ? null
                : (value) => editable(row.copyWith(direction: value)),
          ),
          _PreferenceChoices<int>(
            label: 'Bobot $label',
            options: _weightOptions,
            value: row.active ? row.weight : null,
            onChanged: editable == null
                ? null
                : (value) => editable(row.copyWith(weight: value)),
          ),
          Semantics(
            label: 'Aktifkan $label',
            child: Switch(
              value: row.active,
              activeThumbColor: Colors.white,
              activeTrackColor: preferencesBrand,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: preferencesBorder,
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              onChanged: onChanged == null
                  ? null
                  : (value) => onChanged!(row.copyWith(active: value)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreferenceChoices<T> extends StatelessWidget {
  const _PreferenceChoices({
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    container: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: preferencesNeutral,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Wrap(
          spacing: 2,
          runSpacing: 2,
          children: [
            for (final option in options.entries)
              Semantics(
                selected: value == option.key,
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: value == option.key ? Colors.white : null,
                    foregroundColor: value == option.key
                        ? preferencesInk
                        : preferencesMuted,
                    disabledForegroundColor: preferencesMuted,
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: value == option.key
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  onPressed: onChanged == null
                      ? null
                      : () => onChanged!(option.key),
                  child: Text(option.value),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ActivePreferences extends StatelessWidget {
  const _ActivePreferences({required this.rows});
  final List<PreferenceDraft> rows;

  @override
  Widget build(BuildContext context) => PreferencesSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        const Text('Preferensi aktif', style: preferencesTitle),
        const Text(
          'Ringkasan yang dipakai untuk mengurutkan tabel.',
          style: preferencesBody,
        ),
        if (rows.isEmpty)
          const Text('Belum ada nutrien yang aktif.', style: preferencesBody)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final row in rows)
                Tooltip(
                  message: 'Bobot ${_weightOptions[row.weight]!.toLowerCase()}',
                  child: Chip(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: preferencesBorder),
                    shape: const StadiumBorder(),
                    label: Text(
                      '${_nutrients[row.nutrient]} ${row.direction == 'max' ? '↑' : '↓'}',
                      style: preferencesBody,
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.active,
    required this.future,
    required this.retry,
  });
  final bool active;
  final Future<CombinedPreview>? future;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => PreferencesSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        const Text('Pratinjau hasil', style: preferencesTitle),
        const Text(
          'Begini tabel pembanding akan diurutkan.',
          style: preferencesBody,
        ),
        if (!active)
          const PreferencesNotice('Aktifkan nutrien untuk melihat pratinjau.')
        else
          FutureBuilder<CombinedPreview>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator(color: preferencesBrand);
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PreferencesNotice(PreferencesApi.message(snapshot.error!)),
                    TextButton(
                      onPressed: retry,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              }
              final preview = snapshot.data!;
              if (preview.state != 'ready') {
                return const PreferencesNotice(
                  'Produk dengan data nutrisi yang sesuai belum tersedia.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  PreferencesNotice(
                    '${preview.rankedCount} dari ${preview.totalActive} produk dapat diurutkan.',
                  ),
                  for (final (index, item) in preview.samples.indexed) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            '${index + 1} · ${item.name}',
                            style: preferencesBody,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.values
                                .map((row) {
                                  final value = row.value;
                                  return '${row.label} ${value == null ? 'tidak diketahui' : '$value ${row.unit}'}';
                                })
                                .join('\n'),
                            textAlign: TextAlign.end,
                            style: preferencesBody.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 1, color: preferencesBorder),
                  ],
                ],
              );
            },
          ),
        Text(
          'Pratinjau bersifat perkiraan. Urutan sebenarnya juga mempertimbangkan kelengkapan data.',
          style: preferencesBody.copyWith(color: preferencesMuted),
        ),
      ],
    ),
  );
}
