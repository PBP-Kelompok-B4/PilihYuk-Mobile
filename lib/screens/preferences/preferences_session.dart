import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

import 'preferences_api.dart';
import 'preferences_style.dart';

class PreferencesSession extends StatefulWidget {
  const PreferencesSession({
    super.key,
    required this.title,
    required this.loginLabel,
    required this.builder,
  });

  final String title;
  final String loginLabel;
  final Widget Function(PreferencesApi) builder;

  @override
  State<PreferencesSession> createState() => _PreferencesSessionState();
}

class _PreferencesSessionState extends State<PreferencesSession> {
  late final _api = PreferencesApi(context.read<CookieRequest>());
  late Future<void> _session = _api.request.init();

  @override
  Widget build(BuildContext context) {
    final request = context.watch<CookieRequest>();
    return FutureBuilder<void>(
      future: _session,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done;
        if (ready && !snapshot.hasError && request.loggedIn) {
          return widget.builder(_api);
        }

        return Scaffold(
          backgroundColor: preferencesPageColor,
          appBar: AppBar(title: Text(widget.title)),
          drawer: const LeftDrawer(),
          body: SafeArea(
            child: Center(
              child: !ready
                  ? const CircularProgressIndicator(color: preferencesBrand)
                  : snapshot.hasError
                  ? OutlinedButton(
                      onPressed: () {
                        final session = request.init();
                        setState(() {
                          _session = session;
                        });
                      },
                      child: const Text('Coba muat sesi lagi'),
                    )
                  : FilledButton.icon(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                      ),
                      icon: const Icon(Icons.login),
                      label: Text(widget.loginLabel),
                    ),
            ),
          ),
        );
      },
    );
  }
}
