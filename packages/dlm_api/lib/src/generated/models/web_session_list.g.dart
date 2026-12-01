// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'web_session_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WebSessionList _$WebSessionListFromJson(Map<String, dynamic> json) =>
    WebSessionList(
      sessions: (json['sessions'] as List<dynamic>?)
          ?.map((e) => WebSession.fromJson(e as Map<String, dynamic>))
          .toList(),
      schema: json[r'$schema'] as String?,
    );

Map<String, dynamic> _$WebSessionListToJson(WebSessionList instance) =>
    <String, dynamic>{
      r'$schema': ?instance.schema,
      'sessions': ?instance.sessions,
    };
