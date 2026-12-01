// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'web_session.dart';

part 'web_session_list.g.dart';

@JsonSerializable()
class WebSessionList {
  const WebSessionList({required this.sessions, this.schema});

  factory WebSessionList.fromJson(Map<String, Object?> json) =>
      _$WebSessionListFromJson(json);

  /// A URL to the JSON Schema for this object.
  /// Incorrect name has been replaced. Original name: `$schema`.
  @JsonKey(name: '\$schema')
  final String? schema;

  /// The live browser sessions, oldest first.
  final List<WebSession>? sessions;

  Map<String, Object?> toJson() => _$WebSessionListToJson(this);
}
