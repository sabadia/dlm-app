// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'set_password_body.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SetPasswordBody _$SetPasswordBodyFromJson(Map<String, dynamic> json) =>
    SetPasswordBody(
      newPassword: json['newPassword'] as String,
      username: json['username'] as String,
      schema: json[r'$schema'] as String?,
      currentPassword: json['currentPassword'] as String?,
    );

Map<String, dynamic> _$SetPasswordBodyToJson(SetPasswordBody instance) =>
    <String, dynamic>{
      r'$schema': ?instance.schema,
      'currentPassword': ?instance.currentPassword,
      'newPassword': instance.newPassword,
      'username': instance.username,
    };
