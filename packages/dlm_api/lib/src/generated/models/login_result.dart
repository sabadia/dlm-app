// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'login_result.g.dart';

@JsonSerializable()
class LoginResult {
  const LoginResult({required this.expiresAt, required this.user, this.schema});

  factory LoginResult.fromJson(Map<String, Object?> json) =>
      _$LoginResultFromJson(json);

  /// A URL to the JSON Schema for this object.
  /// Incorrect name has been replaced. Original name: `$schema`.
  @JsonKey(name: '\$schema')
  final String? schema;

  /// When the session ends if it is not used (it moves out with use).
  final DateTime expiresAt;

  /// The signed-in user.
  final String user;

  Map<String, Object?> toJson() => _$LoginResultToJson(this);
}
