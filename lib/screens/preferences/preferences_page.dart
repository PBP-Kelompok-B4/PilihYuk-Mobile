import 'package:flutter/material.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';

import 'preference_form_page.dart';
import 'preferences_session.dart';
import 'preferences_style.dart';

class PreferencesPage extends StatelessWidget {
  const PreferencesPage({super.key});

  @override
  Widget build(BuildContext context) => PreferencesSession(
    title: 'Preferensi',
    loginLabel: 'Masuk untuk mengatur preferensi',
    builder: (api) => Scaffold(
      backgroundColor: preferencesPageColor,
      appBar: const PreferencesAppBar(),
      endDrawer: const LeftDrawer(),
      body: SafeArea(child: PreferenceFormPage(api: api)),
    ),
  );
}
