// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'web_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WebSession _$WebSessionFromJson(Map<String, dynamic> json) => WebSession(
  createdAt: DateTime.parse(json['createdAt'] as String),
  current: json['current'] as bool,
  expiresAt: DateTime.parse(json['expiresAt'] as String),
  id: json['id'] as String,
  lastSeenAt: DateTime.parse(json['lastSeenAt'] as String),
  username: json['username'] as String,
  remoteAddr: json['remoteAddr'] as String?,
  userAgent: json['userAgent'] as String?,
);

Map<String, dynamic> _$WebSessionToJson(WebSession instance) =>
    <String, dynamic>{
      'createdAt': instance.createdAt.toIso8601String(),
      'current': instance.current,
      'expiresAt': instance.expiresAt.toIso8601String(),
      'id': instance.id,
      'lastSeenAt': instance.lastSeenAt.toIso8601String(),
      'remoteAddr': ?instance.remoteAddr,
      'userAgent': ?instance.userAgent,
      'username': instance.username,
    };
