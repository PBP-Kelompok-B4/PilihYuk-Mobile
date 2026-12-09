import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';

const tokenA =
    'Ab3dEf6hIj9lMn2pQr5tUv8xYz1bCd4fGh7jKl0nOp3rSt6vWx9zAb2dEf5hIj8l';
const tokenB =
    'Zz9yXx8wVv7uTt6sRr5qPp4oNn3mMl2kKj1iIh0gGf9eEd8cCb7aAz6yYx5wWv4u';

/// Session double: scripted GET replies, records call order, forbids post().
class FakeSession extends CookieRequest {
  FakeSession(this.replies) {
    headers['cookie'] = 'sessionid=s3ss;csrftoken=c00k';
    loggedIn = true;
  }
  final List<dynamic> replies;
  final log = <String>[];
  @override
  Future<dynamic> get(String url) async {
    log.add('GET ${Uri.parse(url).path}');
    return replies.removeAt(0);
  }

  @override
  Future<dynamic> post(String url, dynamic data) async =>
      fail('catalog write used CookieRequest.post');
}

void main() {
  // Same setup as tool/local_session_test.dart: real sockets, mocked prefs.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);
  tearDown(() => CatalogApi.debugSender = null);

  group('buildCatalogWrite', () {
    CatalogWrite build(String root, {String path = 'manual/'}) =>
        buildCatalogWrite(FakeSession([]), root, path, {
          'product_name': 'Susu',
        }, tokenA);

    test('default HTTPS base: same-origin Referer, token header and field', () {
      final write = build(baseUrl);
      final origin = Uri.parse(baseUrl).origin;
      expect(write.uri.toString(), '$origin/api/v1/products/manual/');
      expect(write.headers, {
        'cookie': 'sessionid=s3ss;csrftoken=c00k',
        'referer': '$origin/',
        'x-csrftoken': tokenA,
      });
      expect(write.fields, {
        'product_name': 'Susu',
        'csrfmiddlewaretoken': tokenA,
      });
    });

    for (final (root, origin) in [
      ('http://10.0.2.2:8000', 'http://10.0.2.2:8000'),
      ('http://10.0.2.2:8000/', 'http://10.0.2.2:8000'),
      ('http://127.0.0.1:8000//', 'http://127.0.0.1:8000'),
      ('https://example.test:8443/', 'https://example.test:8443'),
      ('https://example.test:443', 'https://example.test'),
    ]) {
      test('derives Referer and URL from $root', () {
        final write = build(root, path: '7/edit/');
        expect(write.uri.toString(), '$origin/api/v1/products/7/edit/');
        expect(write.headers['referer'], '$origin/');
      });
    }

    test('copies only the cookie header, never transient shared headers', () {
      final session = FakeSession([])
        ..headers['Content-Type'] = 'application/json; charset=UTF-8';
      final write = buildCatalogWrite(session, baseUrl, 'lookup/', {}, tokenA);
      expect(
        write.headers.keys,
        unorderedEquals(['cookie', 'referer', 'x-csrftoken']),
      );
    });

    test('omits an absent or empty cookie header', () {
      for (final cookie in [null, '']) {
        final session = FakeSession([])..headers.remove('cookie');
        if (cookie != null) session.headers['cookie'] = cookie;
        final write = buildCatalogWrite(
          session,
          baseUrl,
          'lookup/',
          {},
          tokenA,
        );
        expect(write.headers.containsKey('cookie'), isFalse);
      }
    });
  });

  group('CatalogApi.mutate', () {
    late FakeSession session;
    late List<CatalogWrite> sent;
    CatalogReply reply = (status: 201, data: {'id': 1});

    setUp(() {
      sent = [];
      reply = (status: 201, data: {'id': 1});
      CatalogApi.debugSender = (request, write) async {
        expect(request, same(session));
        session.log.add('POST ${write.uri.path}');
        sent.add(write);
        return reply;
      };
    });

    test(
      'every catalog write fetches a fresh token first, then posts',
      () async {
        session = FakeSession([
          for (final t in [tokenA, tokenB, tokenA, tokenB]) {'token': t},
        ]);
        final api = CatalogApi(session, root: 'https://example.test/');
        final before = Map.of(session.headers);
        await api.mutate('lookup/', {'barcode': '0123456789012'});
        await api.mutate('manual/', {'sodium_100g': '0'});
        await api.mutate('42/edit/', {'product_name': 'B'});
        await api.mutate('42/delete/', {});
        expect(session.log, [
          for (final p in ['lookup/', 'manual/', '42/edit/', '42/delete/']) ...[
            'GET /api/v1/products/csrf/',
            'POST /api/v1/products/$p',
          ],
        ]);
        expect(
          [for (final w in sent) w.headers['x-csrftoken']],
          [tokenA, tokenB, tokenA, tokenB],
        );
        expect(
          [for (final w in sent) w.fields['csrfmiddlewaretoken']],
          [tokenA, tokenB, tokenA, tokenB],
        );
        expect(sent.map((w) => w.headers['referer']).toSet(), {
          'https://example.test/',
        });
        expect(sent[0].fields['barcode'], '0123456789012');
        expect(sent[1].fields['sodium_100g'], '0');
        expect(session.headers, before);
      },
    );

    for (final csrf in <dynamic>[
      null,
      'not json map',
      <String, dynamic>{},
      {'token': 42},
      {'token': 'masked'},
      {'token': '${tokenA.substring(0, 63)}\n'},
      {'token': '$tokenA\r\nX-Evil: 1'},
      {'detail': 'Authentication credentials were not provided.'},
    ]) {
      test('rejects CSRF reply $csrf before sending', () async {
        session = FakeSession([csrf]);
        await expectLater(
          CatalogApi(session).mutate('manual/', {}),
          throwsA(isA<FormatException>()),
        );
        expect(sent, isEmpty);
      });
    }

    for (final (status, data, matcher) in <(int?, dynamic, Matcher)>[
      (
        403,
        {'detail': 'CSRF Failed: Referer checking failed - no Referer.'},
        isA<CatalogFailure>(),
      ),
      (
        400,
        {
          'error': {'message': 'Barcode tidak valid.'},
        },
        isA<CatalogFailure>(),
      ),
      (500, <String, dynamic>{}, isA<CatalogFailure>()),
      (404, {'id': 1}, isA<CatalogFailure>()),
      (302, null, isA<FormatException>()),
      (201, 'Created', isA<FormatException>()),
      (null, {'detail': 'Forbidden'}, isA<CatalogFailure>()),
    ]) {
      test('HTTP $status with $data is a failure', () async {
        session = FakeSession([
          {'token': tokenA},
        ]);
        reply = (status: status, data: data);
        await expectLater(
          CatalogApi(session).mutate('manual/', {}),
          throwsA(matcher),
        );
      });
    }

    test(
      '2xx JSON object and status-less (Web) success are returned',
      () async {
        for (final status in [200, 201, null]) {
          session = FakeSession([
            {'token': tokenA},
          ]);
          reply = (status: status, data: {'id': 9, 'created': true});
          expect(await CatalogApi(session).mutate('lookup/', {}), {
            'id': 9,
            'created': true,
          });
        }
      },
    );
  });

  group('native transport over a real loopback server', () {
    late HttpServer server;
    late HttpServer other;
    late List<({String method, String path, HttpHeaders headers, String body})>
    seen;
    late int otherHits;
    late Future<void> Function(HttpRequest) onPost;

    setUp(() async {
      seen = [];
      otherHits = 0;
      other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      other.listen((r) {
        otherHits++;
        r.response.close();
      });
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) async {
        final body = await utf8.decoder.bind(r).join();
        seen.add((
          method: r.method,
          path: r.uri.path,
          headers: r.headers,
          body: body,
        ));
        r.response.headers.contentType = ContentType.json;
        if (r.method == 'GET') {
          // Token refresh arrives on the GET, which CookieRequest itself handles.
          r.response.headers.add(
            'set-cookie',
            'csrftoken=fr3sh; Max-Age=31449600; Path=/',
          );
          r.response.write(jsonEncode({'token': tokenA}));
          await r.response.close();
        } else {
          await onPost(r);
        }
      });
      final cookies = jsonEncode({
        'sessionid': {
          'name': 'sessionid',
          'value': 's3ss',
          'expireTimestamp': null,
        },
        'csrftoken': {
          'name': 'csrftoken',
          'value': 'old',
          'expireTimestamp': null,
        },
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/shared_preferences'),
            (call) async => call.method.startsWith('getAll')
                ? <String, Object>{'flutter.cookies': cookies}
                : true,
          );
    });

    tearDown(() async {
      await server.close(force: true);
      await other.close(force: true);
    });

    test('sends session cookie, Referer, X-CSRFToken and form body', () async {
      onPost = (r) async {
        r.response
          ..statusCode = 201
          ..headers.add('set-cookie', 'messages=abc; Path=/')
          ..write(jsonEncode({'id': 5, 'product_name': 'Susu Kedelai'}));
        await r.response.close();
      };
      final request = CookieRequest();
      await request.init();
      expect(request.loggedIn, isTrue);
      final root = 'http://127.0.0.1:${server.port}/';
      final data = await CatalogApi(request, root: root).mutate('lookup/', {
        'barcode': '0012345678905',
        'product_name': 'Susu & Kedelai = ü',
        'sodium_100g': '0',
      });
      expect(data, {'id': 5, 'product_name': 'Susu Kedelai'});

      expect(seen.map((s) => '${s.method} ${s.path}'), [
        'GET /api/v1/products/csrf/',
        'POST /api/v1/products/lookup/',
      ]);
      final post = seen.last;
      expect(post.headers.value('cookie'), 'sessionid=s3ss;csrftoken=fr3sh');
      expect(post.headers.value('referer'), 'http://127.0.0.1:${server.port}/');
      expect(post.headers.value('x-csrftoken'), tokenA);
      expect(
        post.headers.contentType?.mimeType,
        'application/x-www-form-urlencoded',
      );
      expect(post.headers.contentType?.charset, 'utf-8');
      expect(Uri.splitQueryString(post.body), {
        'barcode': '0012345678905',
        'product_name': 'Susu & Kedelai = ü',
        'sodium_100g': '0',
        'csrfmiddlewaretoken': tokenA,
      });

      // Shared session state is exactly what CookieRequest's own GET left.
      expect(request.headers, {'cookie': 'sessionid=s3ss;csrftoken=fr3sh'});
      expect(request.loggedIn, isTrue);
      expect(request.cookies.keys, unorderedEquals(['sessionid', 'csrftoken']));
    });

    test('real 403 CSRF rejection is a failure, not success', () async {
      onPost = (r) async {
        r.response
          ..statusCode = 403
          ..write(jsonEncode({'detail': 'CSRF Failed: CSRF token incorrect.'}));
        await r.response.close();
      };
      final request = CookieRequest();
      await expectLater(
        CatalogApi(
          request,
          root: 'http://127.0.0.1:${server.port}',
        ).mutate('42/delete/', {}),
        throwsA(isA<CatalogFailure>()),
      );
    });

    test('does not follow redirects to another host', () async {
      onPost = (r) async {
        r.response
          ..statusCode = 307
          ..headers.set('location', 'http://127.0.0.1:${other.port}/steal');
        await r.response.close();
      };
      final request = CookieRequest();
      await expectLater(
        CatalogApi(
          request,
          root: 'http://127.0.0.1:${server.port}',
        ).mutate('manual/', {'product_name': 'A'}),
        throwsA(isA<FormatException>()),
      );
      expect(otherHits, 0);
    });

    test('non-JSON server error keeps its status as a failure', () async {
      onPost = (r) async {
        r.response
          ..statusCode = 500
          ..headers.contentType = ContentType.html
          ..write('<h1>Server Error</h1>');
        await r.response.close();
      };
      await expectLater(
        CatalogApi(
          CookieRequest(),
          root: 'http://127.0.0.1:${server.port}',
        ).mutate('7/edit/', {}),
        throwsA(isA<CatalogFailure>().having((e) => e.status, 'status', 500)),
      );
    });
  });
}
