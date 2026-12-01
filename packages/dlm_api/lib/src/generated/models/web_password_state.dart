// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'web_password_state.g.dart';

@JsonSerializable()
class WebPasswordState {
  const WebPasswordState({
    required this.passwordSet,
    required this.sessionsRevoked,
    this.schema,
    this.username,
  });

  factory WebPasswordState.fromJson(Map<String, Object?> json) =>
      _$WebPasswordStateFromJson(json);

  /// A URL to the JSON Schema for this object.
  /// Incorrect name has been replaced. Original name: `$schema`.
  @JsonKey(name: '\$schema')
  final String? schema;
  final bool passwordSet;

  /// How many other browser sessions ended.
  final int sessionsRevoked;
  final String? username;

  Map<String, Object?> toJson() => _$WebPasswordStateToJson(this);
}
