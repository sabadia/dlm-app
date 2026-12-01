// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_info.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SessionInfo _$SessionInfoFromJson(Map<String, dynamic> json) => SessionInfo(
  authenticated: json['authenticated'] as bool,
  autoLogin: json['autoLogin'] as bool,
  local: json['local'] as bool,
  loginRequired: json['loginRequired'] as bool,
  passwordSet: json['passwordSet'] as bool,
  tls: json['tls'] as bool,
  webEnabled: json['webEnabled'] as bool,
  schema: json[r'$schema'] as String?,
  method: json['method'] == null
      ? null
      : SessionInfoMethod.fromJson(json['method'] as String),
  user: json['user'] as String?,
);

Map<String, dynamic> _$SessionInfoToJson(SessionInfo instance) =>
    <String, dynamic>{
      r'$schema': ?instance.schema,
      'authenticated': instance.authenticated,
      'autoLogin': instance.autoLogin,
      'local': instance.local,
      'loginRequired': instance.loginRequired,
      'method': ?_$SessionInfoMethodEnumMap[instance.method],
      'passwordSet': instance.passwordSet,
      'tls': instance.tls,
      'user': ?instance.user,
      'webEnabled': instance.webEnabled,
    };

const _$SessionInfoMethodEnumMap = {
  SessionInfoMethod.token: 'token',
  SessionInfoMethod.session: 'session',
  SessionInfoMethod.$unknown: r'$unknown',
};
