import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendation_api.dart';
import 'package:pilihyuk_mobile/screens/recommendations/recommendations_page.dart';
import 'package:provider/provider.dart';

import 'data_correction_fakes.dart';

const root = '/api/v1/recommendations/';
Map<String, dynamic> product(int id, String name) => {
  'id': id,
  'name': name,
  'brand': 'Kebun',
  'category': 'Teh',
  'nutrition_grade': 'a',
  'environmental_grade': 'b',
  'nova_group': 2,
};
final source = product(14, 'Teh manis');
final alternative = product(18, 'Teh tawar');
Map<String, dynamic> rec({
  String reason = 'Lebih sedikit gula.',
  bool owner = false,
  bool canVote = false,
  int? vote,
}) => {
  'id': 7,
  'source_product': source,
  'replacement_product': alternative,
  'reason': reason,
  'is_owner': owner,
  'can_vote': canVote,
  'viewer_vote': vote,
  'agree_count': vote == 1 ? 2 : 1,
  'neutral_count': vote == 0 ? 1 : 0,
  'disagree_count': vote == -1 ? 1 : 0,
  'score': 1 + (vote ?? 0),
  'created_at': '2026-10-01T08:00:00Z',
  'updated_at': '2026-10-02T08:00:00Z',
};
Map<String, dynamic> page(
  List<dynamic> rows, {
  int number = 1,
  int pages = 1,
}) => {'results': rows, 'page': number, 'num_pages': pages};

class RecRequest extends FakeRequest {
  RecRequest(this.serve, {bool authenticated = false}) {
    loggedIn = authenticated;
  }
  final FutureOr<Object> Function(Uri) serve;
  final gets = <Uri>[];
  @override
  Future<dynamic> get(String url) async {
    final uri = Uri.parse(url);
    gets.add(uri);
    return await serve(uri);
  }
}

Future<void> start(
  WidgetTester t,
  RecRequest request, {
  double width = 320,
  RecommendationWrite? write,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, width == 320 ? 568 : 812);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    Provider<CookieRequest>.value(
      value: request,
      child: MaterialApp(
        home: RecommendationsPage(
          api: write == null ? null : RecommendationApi(request, write: write),
        ),
      ),
    ),
  );
  await t.pump();
}

/// Brings [finder] on screen in the page's list, scrolling up to the top first if needed.
Future<void> reveal(WidgetTester t, Finder target) async {
  final finder = target.hitTestable();
  if (finder.evaluate().isNotEmpty) return;
  // Jumps instead of drags, so a drag never lands on the search field.
  final position = t
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  position.jumpTo(0);
  await t.pumpAndSettle();
  while (finder.evaluate().isEmpty &&
      position.pixels < position.maxScrollExtent) {
    position.jumpTo(
      (position.pixels + 200).clamp(0, position.maxScrollExtent).toDouble(),
    );
    await t.pumpAndSettle();
  }
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await reveal(t, finder);
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> search(WidgetTester t, String text) async {
  await reveal(t, find.byType(TextField));
  await t.enterText(find.byType(TextField), text);
  await t.testTextInput.receiveAction(TextInputAction.search);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'owner picks valid products, creates, edits and confirms deletion',
    (t) async {
      String? saved;
      final request = RecRequest((uri) {
        if (uri.path == '${root}products/') {
          final sourceId = uri.queryParameters['source_product'];
          return page(sourceId == '14' ? [alternative] : [source]);
        }
        if (uri.path == '${root}7/') return rec(reason: saved!, owner: true);
        return page([if (saved != null) rec(reason: saved!, owner: true)]);
      }, authenticated: true);
      final methods = <String>[];
      await start(
        t,
        request,
        width: 375,
        write: (_, method, url, [body]) async {
          methods.add(method);
          final path = Uri.parse(url).path;
          switch (method) {
            case 'POST':
              expect(path, root);
              expect(body, {
                'source_product': 14,
                'replacement_product': 18,
                'reason': 'Alasan baru',
              });
              saved = 'Alasan baru';
              return (status: 201, data: rec(reason: saved!, owner: true));
            case 'PATCH':
              expect(path, '${root}7/');
              expect(body, {'reason': 'Alasan revisi'});
              saved = 'Alasan revisi';
              return (status: 200, data: rec(reason: saved!, owner: true));
            case 'DELETE':
              expect(path, '${root}7/');
              saved = null;
              return (status: 204, data: null);
          }
          throw StateError('Unexpected method $method');
        },
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Usulkan Rekomendasi'));
      await tap(t, find.widgetWithText(OutlinedButton, 'Pilih produk asal'));
      await search(t, 'teh');
      expect(request.gets.last.queryParameters['q'], 'teh');
      await tap(t, find.text('Teh manis'));
      await tap(
        t,
        find.widgetWithText(OutlinedButton, 'Pilih produk pengganti'),
      );
      expect(request.gets.last.queryParameters['source_product'], '14');
      await tap(t, find.text('Teh tawar'));
      await reveal(t, find.byType(TextFormField));
      await t.enterText(find.byType(TextFormField), ' Alasan baru ');
      await tap(t, find.text('Kirim Usulan'));
      await reveal(t, find.text('Alasan baru'));
      expect(find.text('Alasan baru'), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      await reveal(t, find.text('Sunting alasan'));
      await tap(t, find.text('Sunting alasan'));
      await reveal(t, find.byType(TextFormField));
      await t.enterText(find.byType(TextFormField), 'Alasan revisi');
      await tap(t, find.text('Simpan perubahan'));
      await reveal(t, find.text('Alasan revisi'));
      expect(find.text('Alasan revisi'), findsOneWidget);
      await reveal(t, find.text('Tarik rekomendasi'));
      await tap(t, find.text('Tarik rekomendasi'));
      await tap(t, find.text('Batal'));
      expect(methods, ['POST', 'PATCH']);
      await tap(t, find.text('Tarik rekomendasi'));
      await tap(t, find.text('Tarik'));
      expect(methods, ['POST', 'PATCH', 'DELETE']);
      await reveal(t, find.text('Tidak ada rekomendasi.'));
      expect(find.text('Tidak ada rekomendasi.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'voter changes to neutral and withdraws without seeing owner controls',
    (t) async {
      int? vote;
      final request = RecRequest(
        (uri) => uri.path == root
            ? page([rec(canVote: true, vote: vote)])
            : rec(canVote: true, vote: vote),
        authenticated: true,
      );
      final methods = <String>[];
      await start(
        t,
        request,
        width: 375,
        write: (_, method, url, [body]) async {
          expect(Uri.parse(url).path, '${root}7/vote/');
          methods.add(method);
          vote = method == 'DELETE' ? null : (body as Map)['value'] as int;
          return (status: 200, data: rec(canVote: true, vote: vote));
        },
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Teh manis'));
      expect(find.text('Sunting alasan'), findsNothing);
      await tap(t, find.text('Setuju · 1'));
      expect(
        t
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Setuju · 2'))
            .selected,
        isTrue,
      );
      await tap(t, find.text('Netral · 0'));
      expect(
        t
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Netral · 1'))
            .selected,
        isTrue,
      );
      await tap(t, find.text('Netral · 1'));
      expect(
        t
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Netral · 0'))
            .selected,
        isFalse,
      );
      expect(methods, ['PUT', 'PUT', 'DELETE']);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('public list retries, searches, sorts and pages at 320px', (
    t,
  ) async {
    final pending = Completer<Object>();
    var first = true;
    final request = RecRequest((uri) {
      expect(uri.path, root);
      if (first) {
        first = false;
        return pending.future;
      }
      final q = uri.queryParameters;
      if (q['q'] == 'kosong') return page([]);
      return page(
        [rec(reason: 'Alasan halaman ${q['page']}')],
        number: int.parse(q['page']!),
        pages: 2,
      );
    });
    await start(t, request);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    pending.completeError(Exception('offline'));
    await t.pumpAndSettle();
    await tap(t, find.text('Coba lagi'));
    await reveal(t, find.text('Alasan halaman 1'));
    expect(find.text('Alasan halaman 1'), findsOneWidget);
    expect(find.text('Usulkan Rekomendasi'), findsNothing);
    await tap(t, find.text('Muat lebih banyak'));
    await reveal(t, find.text('Alasan halaman 2'));
    expect(find.text('Alasan halaman 2'), findsOneWidget);
    await tap(t, find.text('Paling banyak disetujui'));
    expect(request.gets.last.queryParameters, {
      'page': '1',
      'q': '',
      'urutan': 'skor',
    });
    await search(t, 'teh & susu');
    expect(request.gets.last.queryParameters['q'], 'teh & susu');
    await search(t, 'kosong');
    await reveal(t, find.text('Tidak ada rekomendasi.'));
    expect(find.text('Tidak ada rekomendasi.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
