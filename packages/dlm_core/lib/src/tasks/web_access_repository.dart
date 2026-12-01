import 'package:dlm_api/dlm_api.dart';

/// What the app asks of the daemon about who may use its web UI: whether a
/// username and password are set, setting or removing them, and the browsers
/// that are signed in.
abstract interface class WebAccessRepository {
  /// What this client must do to get into the web UI, and whether a password
  /// is set.
  Future<SessionInfo> state();

  /// Sets (or changes) the web username and password. A browser session must
  /// give [currentPassword]; a token need not. Other browser sessions end.
  Future<WebPasswordState> setPassword({
    required String username,
    required String newPassword,
    String? currentPassword,
  });

  /// Removes the web password and ends every browser session. Needs a token:
  /// a browser session may not remove its own password.
  Future<WebPasswordState> clearPassword();

  /// The browsers that are signed in.
  Future<List<WebSession>> sessions();

  /// Signs the browser session [id] out.
  Future<void> revoke(String id);
}

/// The REST implementation.
class ApiWebAccessRepository implements WebAccessRepository {
  /// Creates the repository over [api].
  ApiWebAccessRepository(this._api);

  final DlmApi _api;

  @override
  Future<SessionInfo> state() =>
      guard(() => _api.rest.webAuth.getAuthSession());

  @override
  Future<WebPasswordState> setPassword({
    required String username,
    required String newPassword,
    String? currentPassword,
  }) => guard(
    () => _api.rest.webAuth.setWebPassword(
      body: SetPasswordBody(
        username: username,
        newPassword: newPassword,
        currentPassword: currentPassword,
      ),
    ),
  );

  @override
  Future<WebPasswordState> clearPassword() =>
      guard(() => _api.rest.webAuth.clearWebPassword());

  @override
  Future<List<WebSession>> sessions() async =>
      (await guard(() => _api.rest.webAuth.listWebSessions())).sessions ??
      const <WebSession>[];

  @override
  Future<void> revoke(String id) =>
      guard(() => _api.rest.webAuth.deleteWebSession(id: id));
}
