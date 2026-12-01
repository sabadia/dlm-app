// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'web_password_state.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WebPasswordState _$WebPasswordStateFromJson(Map<String, dynamic> json) =>
    WebPasswordState(
      passwordSet: json['passwordSet'] as bool,
      sessionsRevoked: (json['sessionsRevoked'] as num).toInt(),
      schema: json[r'$schema'] as String?,
      username: json['username'] as String?,
    );

Map<String, dynamic> _$WebPasswordStateToJson(WebPasswordState instance) =>
    <String, dynamic>{
      r'$schema': ?instance.schema,
      'passwordSet': instance.passwordSet,
      'sessionsRevoked': instance.sessionsRevoked,
      'username': ?instance.username,
    };
