// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'set_password_body.g.dart';

@JsonSerializable()
class SetPasswordBody {
  const SetPasswordBody({
    required this.newPassword,
    required this.username,
    this.schema,
    this.currentPassword,
  });

  factory SetPasswordBody.fromJson(Map<String, Object?> json) =>
      _$SetPasswordBodyFromJson(json);

  /// A URL to the JSON Schema for this object.
  /// Incorrect name has been replaced. Original name: `$schema`.
  @JsonKey(name: '\$schema')
  final String? schema;

  /// The present password. A browser session must give it to change the password; an API token need not.
  final String? currentPassword;

  /// The new password: at least 10 characters.
  final String newPassword;

  /// The web username.
  final String username;

  Map<String, Object?> toJson() => _$SetPasswordBodyToJson(this);
}
