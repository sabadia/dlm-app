// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'login_body.g.dart';

@JsonSerializable()
class LoginBody {
  const LoginBody({this.schema, this.password, this.username});

  factory LoginBody.fromJson(Map<String, Object?> json) =>
      _$LoginBodyFromJson(json);

  /// A URL to the JSON Schema for this object.
  /// Incorrect name has been replaced. Original name: `$schema`.
  @JsonKey(name: '\$schema')
  final String? schema;

  /// The web password.
  final String? password;

  /// The web username. Leave it out only on this machine while no password is set.
  final String? username;

  Map<String, Object?> toJson() => _$LoginBodyToJson(this);
}
