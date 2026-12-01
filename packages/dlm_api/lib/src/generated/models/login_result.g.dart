// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'login_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LoginResult _$LoginResultFromJson(Map<String, dynamic> json) => LoginResult(
  expiresAt: DateTime.parse(json['expiresAt'] as String),
  user: json['user'] as String,
  schema: json[r'$schema'] as String?,
);

Map<String, dynamic> _$LoginResultToJson(LoginResult instance) =>
    <String, dynamic>{
      r'$schema': ?instance.schema,
      'expiresAt': instance.expiresAt.toIso8601String(),
      'user': instance.user,
    };
