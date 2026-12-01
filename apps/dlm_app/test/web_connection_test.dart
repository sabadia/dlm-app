import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dlm_api/dlm_api.dart';
import 'package:dlm_app/src/connection/connection_controller.dart';
import 'package:dlm_app/src/web/web_connection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A stand-in for the daemon's sign-in: it answers the way the real one does
/// for each of its states.
class StubDaemon {
  StubDaemon._(this._server);

  static Future<StubDaemon> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final d = StubDaemon._(server);
    server.listen(d._handle);
    addTearDown(() => server.close(force: true));
    return d;
  }

  final HttpServer _server;

  /// Whether the request carries a valid session.
  bool signedIn = false;

  /// A web password is set (so a browser must give it).
  bool passwordSet = false;

  /// This machine is let in with no password.
  bool autoLogin = false;

  /// What the next sign-in answers (200 signs in).
  int loginStatus = 200;
  String loginCode = 'auth.invalid_credentials';

  /// The API version the daemon reports.
  int apiVersion = 1;
  int minClientApi = 1;

  /// Every request as `METHOD path`, with the body of the sign-in.
  final calls = <String>[];
  final loginBodies = <Map<String, Object?>>[];

  String get url => 'http://127.0.0.1:${_server.port}';

  void _json(HttpResponse r, int status, Object? body) {
    r
      ..statusCode = status
      ..headers.contentType = ContentType('application', 'json');
    if (body != null) r.write(jsonEncode(body));
    unawaited(r.close());
  }

  Future<void> _handle(HttpRequest r) async {
    final body = await utf8.decoder.bind(r).join();
    calls.add('${r.method} ${r.uri.path}');
    switch ('${r.method} ${r.uri.path}') {
      case 'GET /v1/health':
        _json(r.response, 200, {
          'status': 'ok',
          'version': '0.9.0',
          'apiVersion': apiVersion,
          'minClientApi': minClientApi,
          'authenticated': signedIn,
        });
      case 'GET /v1/auth/session':
        _json(r.response, 200, {
          'authenticated': signedIn,
          if (signedIn) 'method': 'session',
          if (signedIn) 'user': 'admin',
          'passwordSet': passwordSet,
          'loginRequired': !signedIn && passwordSet,
          'autoLogin': !signedIn && !passwordSet && autoLogin,
          'webEnabled': true,
          'local': true,
          'tls': false,
        });
      case 'POST /v1/auth/login':
        loginBodies.add(jsonDecode(body) as Map<String, Object?>);
        if (loginStatus != 200) {
          _json(r.response, loginStatus, {
            'status': loginStatus,
            'title': 'Problem',
            'detail': 'refused',
            'code': loginCode,
          });
          return;
        }
        signedIn = true;
        _json(r.response, 200, {
          'user': 'admin',
          'expiresAt': '2026-12-08T09:00:00Z',
        });
      case 'POST /v1/auth/logout':
        signedIn = false;
        r.response.statusCode = 204;
        unawaited(r.response.close());
      default:
        _json(r.response, 404, null);
    }
  }
}

Future<ProviderContainer> boot(StubDaemon d) async {
  final c = ProviderContainer(
    overrides: [
      connectionProvider.overrideWith(WebConnectionController.new),
      webOriginProvider.overrideWithValue(d.url),
      activeProfileProvider.overrideWithValue(webProfile(d.url)),
      // The event stream is not what these tests are about.
      webSseOpenerProvider.overrideWithValue(
        (base, onUnauthorized) =>
            (filter, lastEventId) => const Stream<SseFrame>.empty(),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// Waits for the connection to be in a state of type [T].
Future<T> next<T extends ConnectionStatus>(ProviderContainer c) {
  final done = Completer<T>();
  final sub = c.listen<ConnectionStatus>(connectionProvider, (_, status) {
    if (status is T && !done.isCompleted) done.complete(status);
  }, fireImmediately: true);
  addTearDown(sub.close);
  return done.future.timeout(const Duration(seconds: 20));
}

void main() {
  group('opening the web app', () {
    test('this machine with no password is let in without asking', () async {
      final d = await StubDaemon.start()
        ..autoLogin = true;
      final c = await boot(d);
      final ready = await next<Ready>(c);
      expect(ready.profile.id, 'web');
      expect(ready.profile.isLocal, isFalse);
      // An empty body: no credentials were invented.
      expect(d.loginBodies, hasLength(1));
      expect(d.loginBodies.single, isEmpty);
    });

    test('a browser that already has a session goes straight in', () async {
      final d = await StubDaemon.start()
        ..signedIn = true
        ..passwordSet = true;
      final c = await boot(d);
      await next<Ready>(c);
      expect(d.calls, isNot(contains('POST /v1/auth/login')));
    });

    test('with a password set, a browser must sign in', () async {
      final d = await StubDaemon.start()
        ..passwordSet = true;
      final c = await boot(d);
      final login = await next<LoginRequiredStatus>(c);
      expect(login.sessionEnded, isFalse);
      expect(login.failure, isNull);
      expect(d.calls, isNot(contains('POST /v1/auth/login')));
    });

    test('a daemon this app cannot talk to is said so', () async {
      final d = await StubDaemon.start()
        ..minClientApi = 99
        ..apiVersion = 99;
      final c = await boot(d);
      await next<IncompatibleStatus>(c);
    });

    test('an unreachable server is a failed connection', () async {
      final dead = ProviderContainer(
        overrides: [
          connectionProvider.overrideWith(WebConnectionController.new),
          webOriginProvider.overrideWithValue('http://127.0.0.1:1'),
          activeProfileProvider.overrideWithValue(
            webProfile('http://127.0.0.1:1'),
          ),
        ],
      );
      addTearDown(dead.dispose);
      final failed = await next<ConnectionFailedStatus>(dead);
      expect(failed.failure, isA<ApiConnectionFailure>());
    });
  });

  group('signing in', () {
    Future<(StubDaemon, ProviderContainer)> atLogin() async {
      final d = await StubDaemon.start()
        ..passwordSet = true;
      final c = await boot(d);
      await next<LoginRequiredStatus>(c);
      return (d, c);
    }

    test('the right credentials open the app', () async {
      final (d, c) = await atLogin();
      final ready = next<Ready>(c);
      await c.read(connectionProvider.notifier).signIn('admin', 'a password');
      await ready;
      expect(d.loginBodies.single, {
        'username': 'admin',
        'password': 'a password',
      });
    });

    test('wrong credentials say so and stay on the sign-in', () async {
      final (d, c) = await atLogin();
      d.loginStatus = 401;
      await c.read(connectionProvider.notifier).signIn('admin', 'nope');
      final login = c.read(connectionProvider) as LoginRequiredStatus;
      expect(login.failure, WebLoginFailure.wrongCredentials);
      expect(d.signedIn, isFalse);
    });

    test('too many attempts say to wait', () async {
      final (d, c) = await atLogin();
      d
        ..loginStatus = 429
        ..loginCode = 'auth.too_many_attempts';
      await c.read(connectionProvider.notifier).signIn('admin', 'nope');
      final login = c.read(connectionProvider) as LoginRequiredStatus;
      expect(login.failure, WebLoginFailure.throttled);
    });

    test('any other refusal is a failure with the server\'s words', () async {
      final (d, c) = await atLogin();
      d.loginStatus = 503;
      await c.read(connectionProvider.notifier).signIn('admin', 'x');
      final login = c.read(connectionProvider) as LoginRequiredStatus;
      expect(login.failure, WebLoginFailure.failed);
      expect(login.reason, 'refused');
    });

    test('the desktop controller cannot sign in at all', () {
      expect(
        () => ConnectionController().signIn('a', 'b'),
        throwsUnsupportedError,
      );
    });
  });

  group('while the app runs', () {
    test(
      'a session the server ended sends the person to the sign-in',
      () async {
        final d = await StubDaemon.start()
          ..signedIn = true
          ..passwordSet = true;
        final c = await boot(d);
        final ready = await next<Ready>(c);
        // The server forgets the session (it expired, or was signed out).
        d.signedIn = false;
        final login = next<LoginRequiredStatus>(c);
        ready.session.api.onUnauthorized!();
        expect((await login).sessionEnded, isTrue);
      },
    );

    test('signing out calls the server and shows the sign-in', () async {
      final d = await StubDaemon.start()
        ..signedIn = true
        ..passwordSet = true;
      final c = await boot(d);
      await next<Ready>(c);
      final login = next<LoginRequiredStatus>(c);
      await c.read(connectionProvider.notifier).signOut();
      await login;
      expect(d.calls, contains('POST /v1/auth/logout'));
      expect(d.signedIn, isFalse);
    });

    test('the page needs no certificate decisions', () async {
      final d = await StubDaemon.start()
        ..signedIn = true;
      final c = await boot(d);
      await next<Ready>(c);
      // The browser decides about certificates; trusting changes nothing.
      await c
          .read(connectionProvider.notifier)
          .trust(
            PresentedCertificate(
              subject: 's',
              issuer: 'i',
              validUntil: DateTime.utc(2030),
              pin: 'sha256:00',
            ),
          );
      expect(c.read(connectionProvider), isA<Ready>());
    });
  });

  test('the web profile is the server that served the page', () {
    final p = webProfile('https://nas.lan:17171');
    expect(p.name, 'nas.lan');
    expect(p.url, 'https://nas.lan:17171');
    expect(p.isLocal, isFalse);
  });
}
