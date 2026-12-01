// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'web_session.g.dart';

@JsonSerializable()
class WebSession {
  const WebSession({
    required this.createdAt,
    required this.current,
    required this.expiresAt,
    required this.id,
    required this.lastSeenAt,
    required this.username,
    this.remoteAddr,
    this.userAgent,
  });

  factory WebSession.fromJson(Map<String, Object?> json) =>
      _$WebSessionFromJson(json);

  final DateTime createdAt;

  /// Whether this is the session of the request.
  final bool current;
  final DateTime expiresAt;
  final String id;
  final DateTime lastSeenAt;
  final String? remoteAddr;
  final String? userAgent;
  final String username;

  Map<String, Object?> toJson() => _$WebSessionToJson(this);
}
