import 'event_hub.dart';

/// An [SseOpener] over the browser's `fetch`, for the web app.
///
/// Only the web build has one: dio's browser adapter holds a response back until
/// it is complete, so an event stream would never deliver. Elsewhere use
/// [dioSseOpener].
SseOpener fetchSseOpener({
  String baseUrl = '',
  void Function()? onUnauthorized,
}) =>
    throw UnsupportedError('fetchSseOpener needs a browser; use dioSseOpener');
