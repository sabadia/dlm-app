// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/login_body.dart';
import '../models/login_result.dart';
import '../models/session_info.dart';
import '../models/set_password_body.dart';
import '../models/web_password_state.dart';
import '../models/web_session_list.dart';

part 'web_auth_client.g.dart';

@RestApi()
abstract class WebAuthClient {
  factory WebAuthClient(Dio dio, {String? baseUrl}) = _WebAuthClient;

  /// Sign in to the web UI.
  ///
  /// Checks the web username and password and starts a browser session, carried by an HttpOnly, SameSite=Strict cookie. On this machine, while no password is set, an empty body signs in without one. After five wrong attempts from one address, further attempts wait longer and longer (429 with Retry-After). The API itself keeps accepting bearer tokens whether or not a password is set.
  @POST('/v1/auth/login')
  Future<LoginResult> webLogin({@Body() required LoginBody body});

  /// Sign out of the web UI.
  ///
  /// Ends the browser session of the request, if it has one, and clears the cookie.
  @POST('/v1/auth/logout')
  Future<void> webLogout();

  /// Remove the web password.
  ///
  /// Removes the web username and password and ends every browser session. Bearer tokens keep working. From then on only this machine may use the web UI, without a password. Needs an admin token: a browser session may not remove its own password.
  @DELETE('/v1/auth/password')
  Future<WebPasswordState> clearWebPassword();

  /// Set the web username and password.
  ///
  /// Sets or changes the web username and password. The change applies at once and ends every other browser session. A browser session must give the current password; an admin token need not. Needs an admin token or session.
  @PUT('/v1/auth/password')
  Future<WebPasswordState> setWebPassword({
    @Body() required SetPasswordBody body,
  });

  /// Sign-in state of the web UI.
  ///
  /// Tells a browser whether it is signed in and what it must do to get in: log in with a password, or (on this machine, with no password set) with none. Another machine is not served the web UI until a password is set. Does not require authentication.
  @GET('/v1/auth/session')
  Future<SessionInfo> getAuthSession();

  /// List browser sessions.
  ///
  /// The live web UI sessions with who, from where and when. Needs an admin token or session.
  @GET('/v1/auth/sessions')
  Future<WebSessionList> listWebSessions();

  /// End a browser session.
  ///
  /// Ends the session at once. Needs an admin token or session.
  @DELETE('/v1/auth/sessions/{id}')
  Future<void> deleteWebSession({@Path('id') required String id});
}
