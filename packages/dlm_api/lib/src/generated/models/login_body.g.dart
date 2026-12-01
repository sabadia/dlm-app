// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'login_body.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LoginBody _$LoginBodyFromJson(Map<String, dynamic> json) => LoginBody(
  schema: json[r'$schema'] as String?,
  password: json['password'] as String?,
  username: json['username'] as String?,
);

Map<String, dynamic> _$LoginBodyToJson(LoginBody instance) => <String, dynamic>{
  r'$schema': ?instance.schema,
  'password': ?instance.password,
  'username': ?instance.username,
};
