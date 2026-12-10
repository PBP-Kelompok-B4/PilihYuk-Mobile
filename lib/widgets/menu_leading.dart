import 'package:flutter/material.dart';

/// Leading width for [menuLeading]: room for the back arrow when the page was pushed.
double menuLeadingWidth(BuildContext context) => Navigator.canPop(context) ? 104 : 56;

/// Back arrow (only on a pushed page) and the drawer burger, for an AppBar of a page that has a drawer.
/// Use it with `automaticallyImplyLeading: false`, because Flutter shows the burger instead of the arrow.
Widget menuLeading() => Builder(
      builder: (context) => Row(children: [
        if (Navigator.canPop(context)) const BackButton(),
        IconButton(
          tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
          icon: const Icon(Icons.menu),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ]),
    );
