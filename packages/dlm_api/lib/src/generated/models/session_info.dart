// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'session_info_method.dart';

part 'session_info.g.dart';

@JsonSerializable()
class SessionInfo {
  const SessionInfo({
    required this.authenticated,
    required this.autoLogin,
    required this.local,
    required this.loginRequired,
    required this.passwordSet,
    required this.tls,
    required this.webEnabled,
    this.schema,
    this.method,
    this.user,
  });

  factory SessionInfo.fromJson(Map<String, Object?> json) =>
      _$SessionInfoFromJson(json);

  /// A URL to the JSON Schema for this object.
  /// Incorrect name has been replaced. Original name: `$schema`.
  @JsonKey(name: '\$schema')
  final String? schema;

  /// Whether the request already carries a valid token or browser session.
  final bool authenticated;

  /// login works without credentials: the request is from this machine and no password is set.
  final bool autoLogin;

  /// Whether the request came from the machine the daemon runs on, without being relayed.
  final bool local;

  /// A username and password are needed to get in.
  final bool loginRequired;

  /// How the request is signed in, when it is.
  final SessionInfoMethod? method;

  /// Whether a web username and password are set.
  final bool passwordSet;

  /// Whether the connection is encrypted.
  final bool tls;

  /// The signed-in user's name, for a browser session.
  final String? user;

  /// Whether the web UI is available to this request. It is not for another machine until a password is set.
  final bool webEnabled;

  Map<String, Object?> toJson() => _$SessionInfoToJson(this);
}
