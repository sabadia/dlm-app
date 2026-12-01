import 'dart:convert';
import 'dart:io';

import 'package:dlm_api/dlm_api.dart';
import 'package:dlm_core/dlm_core.dart';
import 'package:test/test.dart';

typedef Seen = ({String method, String path, String body});

/// A stand-in daemon that records what it is asked and answers from [answers]
/// (keyed `METHOD /path`).
Future<(WebAccessRepository, List<Seen>)> repo(
  Map<String, (int, Object?)> answers,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final seen = <Seen>[];
  server.listen((r) async {
    final body = await utf8.decoder.bind(r).join();
    seen.add((method: r.method, path: r.uri.path, body: body));
    final (status, json) = answers['${r.method} ${r.uri.path}'] ?? (404, null);
    r.response
      ..statusCode = status
      ..headers.contentType = ContentType('application', 'json');
    if (json != null) r.response.write(jsonEncode(json));
    await r.response.close();
  });
  addTearDown(() => server.close(force: true));
  final api = DlmApi(
    DlmEndpoint(baseUrl: 'http://127.0.0.1:${server.port}', userAgent: ''),
  );
  addTearDown(() => api.close(force: true));
  return (ApiWebAccessRepository(api), seen);
}

Map<String, Object?> session({bool passwordSet = true}) => {
  'authenticated': true,
  'method': 'token',
  'passwordSet': passwordSet,
  'loginRequired': false,
  'autoLogin': false,
  'webEnabled': true,
  'local': true,
  'tls': false,
};

Map<String, Object?> webSession(String id, {bool current = false}) => {
  'id': id,
  'username': 'admin',
  'createdAt': '2026-12-01T09:00:00Z',
  'lastSeenAt': '2026-12-01T09:05:00Z',
  'expiresAt': '2026-12-08T09:05:00Z',
  'remoteAddr': '192.168.1.20',
  'userAgent': 'Firefox/130',
  'current': current,
};

void main() {
  test('reads whether a password is set', () async {
    final (r, seen) = await repo({'GET /v1/auth/session': (200, session())});
    final s = await r.state();
    expect(s.passwordSet, isTrue);
    expect(s.webEnabled, isTrue);
    expect(seen.single.method, 'GET');
  });

  test('sets the password with the body the daemon expects', () async {
    final (r, seen) = await repo({
      'PUT /v1/auth/password': (
        200,
        {'passwordSet': true, 'username': 'admin', 'sessionsRevoked': 2},
      ),
    });
    final out = await r.setPassword(
      username: 'admin',
      newPassword: 'a long enough password',
      currentPassword: 'the old one',
    );
    expect(out.passwordSet, isTrue);
    expect(out.sessionsRevoked, 2);
    expect(jsonDecode(seen.single.body), {
      'username': 'admin',
      'newPassword': 'a long enough password',
      'currentPassword': 'the old one',
    });
  });

  test('leaves the current password out when there is none', () async {
    final (r, seen) = await repo({
      'PUT /v1/auth/password': (
        200,
        {'passwordSet': true, 'username': 'admin', 'sessionsRevoked': 0},
      ),
    });
    await r.setPassword(
      username: 'admin',
      newPassword: 'a long enough password',
    );
    expect(jsonDecode(seen.single.body), isNot(contains('currentPassword')));
  });

  test('a refused password is the daemon\'s problem, with its code', () async {
    final (r, _) = await repo({
      'PUT /v1/auth/password': (
        403,
        {'status': 403, 'title': 'Forbidden', 'code': 'auth.wrong_password'},
      ),
    });
    await expectLater(
      r.setPassword(
        username: 'admin',
        newPassword: 'a long enough password',
        currentPassword: 'nope',
      ),
      throwsA(
        isA<ApiProblem>()
            .having((p) => p.status, 'status', 403)
            .having((p) => p.code, 'code', 'auth.wrong_password'),
      ),
    );
  });

  test('removes the password', () async {
    final (r, seen) = await repo({
      'DELETE /v1/auth/password': (
        200,
        {'passwordSet': false, 'sessionsRevoked': 3},
      ),
    });
    final out = await r.clearPassword();
    expect(out.passwordSet, isFalse);
    expect(out.sessionsRevoked, 3);
    expect(seen.single.method, 'DELETE');
  });

  test('lists the signed-in browsers and signs one out', () async {
    final (r, seen) = await repo({
      'GET /v1/auth/sessions': (
        200,
        {
          'sessions': [webSession('a', current: true), webSession('b')],
        },
      ),
      'DELETE /v1/auth/sessions/b': (204, null),
    });
    final list = await r.sessions();
    expect(list.map((s) => s.id), ['a', 'b']);
    expect(list.first.current, isTrue);
    expect(list.last.userAgent, 'Firefox/130');
    await r.revoke('b');
    expect(seen.last.path, '/v1/auth/sessions/b');
    expect(seen.last.method, 'DELETE');
  });
}
