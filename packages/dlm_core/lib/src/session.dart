import 'package:dlm_api/dlm_api.dart';

/// One live connection to a daemon: its API client and its event stream.
class DlmSession {
  /// Creates a session.
  const DlmSession({required this.api, required this.hub});

  /// Opens a session on [api]: the hub reads the event stream through the
  /// same client (same token, same pinned certificate).
  ///
  /// [opener] reads the event stream; by default through [DlmApi.dio]. The web
  /// app passes [fetchSseOpener], because the browser adapter of dio cannot
  /// stream.
  factory DlmSession.open(
    DlmApi api, {
    EventFilter filter = const EventFilter(),
    SseOpener? opener,
  }) {
    return DlmSession(
      api: api,
      hub: EventHub(open: opener ?? dioSseOpener(api.dio), filter: filter),
    );
  }

  /// The REST client.
  final DlmApi api;

  /// The event stream (not started until the sync engine starts it).
  final EventHub hub;
}
