import 'dart:async';

import 'package:dlm_api/dlm_api.dart';
import 'package:dlm_core/dlm_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connection/connection_controller.dart';

/// The address the page was loaded from: the daemon that serves the web UI is
/// the one it talks to, so no CORS, no certificate pinning and no mixed content.
final webOriginProvider = Provider<String>((ref) => Uri.base.origin);

/// Builds the client of the web UI. The browser sends the session cookie by
/// itself, so there is no token and no `User-Agent` (a browser forbids it).
final webApiFactoryProvider = Provider<DlmApi Function(String baseUrl)>(
  (ref) =>
      (baseUrl) => DlmApi(DlmEndpoint(baseUrl: baseUrl, userAgent: '')),
);

/// Builds the reader of the event stream. In a browser dio cannot stream, so
/// the web app reads it with `fetch` (tests use dio).
final webSseOpenerProvider =
    Provider<
      SseOpener Function(String baseUrl, void Function() onUnauthorized)
    >(
      (ref) =>
          (baseUrl, onUnauthorized) =>
              fetchSseOpener(baseUrl: baseUrl, onUnauthorized: onUnauthorized),
    );

/// The one profile of the web UI: the server that served the page.
ConnectionProfile webProfile(String origin) => ConnectionProfile(
  id: 'web',
  name: Uri.tryParse(origin)?.host ?? 'dlm',
  kind: ProfileKind.remote,
  url: origin,
);

/// What the server says about the sign-in of this browser: who is signed in,
/// and whether there is a password at all (without one there is nothing to
/// sign out of).
final webSessionInfoProvider = FutureProvider<SessionInfo>((ref) async {
  final status = ref.watch(connectionProvider);
  if (status is! Ready) throw StateError('not connected');
  return status.session.api.rest.webAuth.getAuthSession();
});

/// Connects the web UI to the server it came from, signing in as needed:
/// straight away when the server lets this machine in without a password,
/// with a password otherwise.
class WebConnectionController extends ConnectionController {
  var _attempt = 0;
  DlmApi? _api;
  DlmSession? _session;

  @override
  ConnectionStatus build() {
    ref.onDispose(() {
      _attempt++;
      _session?.api.close(force: true);
      _api?.close(force: true);
      _session = null;
      _api = null;
    });
    final profile = ref.watch(activeProfileProvider);
    unawaited(Future<void>.microtask(connect));
    return Connecting(profile);
  }

  /// (Re)connects. [sessionEnded] says why the sign-in screen is shown, when it
  /// is.
  @override
  Future<void> connect({bool sessionEnded = false}) async {
    final attempt = ++_attempt;
    final profile = ref.read(activeProfileProvider);
    _session?.api.close(force: true);
    _api?.close(force: true);
    _session = null;
    state = Connecting(profile);
    ConnectionStatus result;
    try {
      result = await _open(profile, sessionEnded: sessionEnded);
    } on Object catch (e) {
      result = ConnectionFailedStatus(profile, reason: '$e');
    }
    if (attempt != _attempt || !ref.mounted) {
      if (result is Ready) result.session.api.close(force: true);
      return;
    }
    if (result is Ready) {
      final session = result.session;
      _session = session;
      session.api.onUnauthorized = () => _ended(session);
    }
    state = result;
  }

  Future<ConnectionStatus> _open(
    ConnectionProfile profile, {
    required bool sessionEnded,
  }) async {
    final origin = ref.read(webOriginProvider);
    final api = ref.read(webApiFactoryProvider)(origin);
    _api = api;
    try {
      final health = await guard(() => api.rest.system.getHealth());
      final compatibility = checkCompatibility(health);
      if (compatibility is! Compatible) {
        return IncompatibleStatus(profile, compatibility);
      }
      var info = await guard(() => api.rest.webAuth.getAuthSession());
      if (!info.authenticated && info.autoLogin) {
        // This machine, and no password set: the server lets it in.
        await guard(() => api.rest.webAuth.webLogin(body: const LoginBody()));
        info = await guard(() => api.rest.webAuth.getAuthSession());
      }
      if (!info.authenticated) {
        return LoginRequiredStatus(profile, sessionEnded: sessionEnded);
      }
      final authed = await guard(() => api.rest.system.getHealth());
      final session = DlmSession.open(
        api,
        opener: ref.read(webSseOpenerProvider)(origin, () => _ended(_session)),
      );
      return Ready(profile, session, authed);
    } on ApiFailure catch (e) {
      return ConnectionFailedStatus(profile, failure: e);
    }
  }

  /// The server answered 401 to the signed-in session: it ended (it expired, was
  /// revoked, or the password changed). The sign-in screen says so.
  void _ended(DlmSession? session) {
    if (!ref.mounted || session == null || !identical(_session, session)) {
      return;
    }
    unawaited(connect(sessionEnded: true));
  }

  @override
  Future<void> signIn(String username, String password) async {
    final api = _api;
    final profile = ref.read(activeProfileProvider);
    if (api == null) {
      await connect();
      return;
    }
    try {
      await guard(
        () => api.rest.webAuth.webLogin(
          body: LoginBody(username: username, password: password),
        ),
      );
    } on ApiProblem catch (e) {
      state = LoginRequiredStatus(
        profile,
        failure: switch (e.status) {
          401 => WebLoginFailure.wrongCredentials,
          429 => WebLoginFailure.throttled,
          _ => WebLoginFailure.failed,
        },
        reason: e.detail.isEmpty ? e.title : e.detail,
      );
      return;
    } on ApiFailure catch (e) {
      state = LoginRequiredStatus(
        profile,
        failure: WebLoginFailure.failed,
        reason: '$e',
      );
      return;
    }
    await connect();
  }

  @override
  Future<void> signOut() async {
    final session = _session;
    if (session == null) return;
    try {
      await guard(() => session.api.rest.webAuth.webLogout());
    } on ApiFailure {
      // The cookie is the server's to clear; a failure leaves the session
      // valid, and the next connect shows it.
    }
    await connect();
  }

  @override
  Future<void> trust(PresentedCertificate certificate) async {
    // The browser decides about certificates; there is nothing to pin.
  }
}
