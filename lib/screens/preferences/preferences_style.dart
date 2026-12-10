import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

const preferencesPageColor = Color(0xFFF7F5F0);
const preferencesInk = Color(0xFF16201A);
const preferencesMuted = Color(0xFF6E756E);
const preferencesBrand = Color(0xFF1E6F4C);
const preferencesTint = Color(0xFFE1EFE6);
const preferencesBorder = Color(0xFFE4E0D6);
const preferencesNeutral = Color(0xFFF1EEE7);

const preferencesHeading = TextStyle(
  color: preferencesInk,
  fontWeight: FontWeight.w700,
  fontSize: 28,
  height: 1.18,
);
const preferencesTitle = TextStyle(
  color: preferencesInk,
  fontWeight: FontWeight.w700,
  fontSize: 18,
  height: 1.18,
);
const preferencesBody = TextStyle(
  color: preferencesInk,
  fontSize: 13,
  height: 1.5,
);
const preferencesDescription = TextStyle(
  color: preferencesMuted,
  fontSize: 15,
  height: 1.5,
);

AppBar decisionDetailAppBar(String title) =>
    AppBar(leading: const BackButton(), title: Text(title));

class PreferencesAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PreferencesAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 68,
    automaticallyImplyLeading: false,
    automaticallyImplyActions: false,
    titleSpacing: 8,
    backgroundColor: Colors.white,
    foregroundColor: preferencesInk,
    surfaceTintColor: Colors.transparent,
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: ColoredBox(
        color: preferencesBorder,
        child: SizedBox(height: 1, width: double.infinity),
      ),
    ),
    title: Row(
      children: [
        Builder(
          builder: (context) => IconButton(
            tooltip: 'Buka menu',
            icon: const Icon(Icons.menu, size: 20),
            onPressed: () => Scaffold.of(context).openEndDrawer(),
          ),
        ),
        IconButton(
          tooltip: 'Cari produk',
          icon: const Icon(Icons.search, size: 20),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(builder: (_) => const ProductCatalogPage()),
          ),
        ),
        const Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(fit: BoxFit.scaleDown, child: PilihYukBrand()),
          ),
        ),
        const SizedBox(width: 12),
      ],
    ),
  );
}

class PreferencesSurface extends StatelessWidget {
  const PreferencesSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: preferencesBorder),
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );
}

class PreferencesNotice extends StatelessWidget {
  const PreferencesNotice(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: preferencesTint,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: preferencesBody.copyWith(color: preferencesBrand)),
  );
}

class PreferencesAction extends StatelessWidget {
  const PreferencesAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.tonal = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      ),
      alignment: Alignment.centerLeft,
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
    return primary
        ? FilledButton(
            style: style.copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? preferencesTint
                    : preferencesBrand,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? preferencesMuted
                    : Colors.white,
              ),
            ),
            onPressed: onPressed,
            child: Text(label),
          )
        : OutlinedButton(
            style: style.copyWith(
              backgroundColor: WidgetStatePropertyAll(
                tonal ? preferencesTint : Colors.white,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? preferencesMuted
                    : tonal
                    ? preferencesBrand
                    : preferencesInk,
              ),
              side: WidgetStatePropertyAll(
                tonal
                    ? BorderSide.none
                    : const BorderSide(color: preferencesBorder),
              ),
            ),
            onPressed: onPressed,
            child: Text(label),
          );
  }
}
