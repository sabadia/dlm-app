import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../problem.dart';
import 'event_hub.dart';
import 'sse_parser.dart';

/// An [SseOpener] over the browser's `fetch` (`GET /v1/events`).
///
/// dio's browser adapter holds a response back until it is complete, so an
/// event stream read through it would never deliver; `fetch` hands the body
/// over as it arrives. The browser sends the session cookie itself (same
/// origin), so no token is needed. [baseUrl] is empty for the page's own
/// origin. [onUnauthorized] is called when the daemon answers 401: the session
/// ended, and the app must sign in again.
SseOpener fetchSseOpener({
  String baseUrl = '',
  void Function()? onUnauthorized,
}) {
  return (filter, lastEventId) {
    final abort = web.AbortController();
    web.ReadableStreamDefaultReader? reader;
    StreamSubscription<SseFrame>? inner;
    late StreamController<SseFrame> out;
    out = StreamController<SseFrame>(
      onListen: () async {
        try {
          final query = filter.query;
          final url =
              '$baseUrl/v1/events'
              '${query.isEmpty ? '' : '?${Uri(queryParameters: query).query}'}';
          final headers = web.Headers()..append('Accept', 'text/event-stream');
          if (lastEventId != null) {
            headers.append('Last-Event-ID', lastEventId);
          }
          final response = await web.window
              .fetch(
                url.toJS,
                web.RequestInit(
                  method: 'GET',
                  headers: headers,
                  signal: abort.signal,
                  credentials: 'same-origin',
                  cache: 'no-store',
                ),
              )
              .toDart;
          if (out.isClosed) return;
          if (!response.ok) {
            if (response.status == 401) onUnauthorized?.call();
            Object? body;
            try {
              body = jsonDecode((await response.text().toDart).toDart);
            } on Object {
              // Not a problem body: the status alone says enough.
            }
            out.addError(ApiProblem.fromJson(response.status, body));
            await out.close();
            return;
          }
          final stream = response.body;
          if (stream == null) {
            out.addError(const ApiConnectionFailure('the daemon sent no body'));
            await out.close();
            return;
          }
          // Headers arrived: the stream is up even before the first keep-alive.
          out.add(const SseComment());
          final r = stream.getReader() as web.ReadableStreamDefaultReader;
          reader = r;
          final bytes = StreamController<List<int>>();
          inner = parseSse(bytes.stream)
              .listen(out.add, onError: out.addError, onDone: out.close);
          unawaited(_pump(r, bytes, out));
        } on Object catch (e) {
          if (out.isClosed) return;
          out.addError(ApiConnectionFailure('$e'));
          await out.close();
        }
      },
      onCancel: () async {
        abort.abort();
        final r = reader;
        if (r != null) {
          try {
            await r.cancel().toDart;
          } on Object {
            // Already closed by the abort.
          }
        }
        await inner?.cancel();
      },
    );
    return out.stream;
  };
}

Future<void> _pump(
  web.ReadableStreamDefaultReader reader,
  StreamController<List<int>> bytes,
  StreamController<SseFrame> out,
) async {
  try {
    while (!bytes.isClosed) {
      final chunk = await reader.read().toDart;
      if (chunk.done) break;
      final value = chunk.value;
      if (value != null) bytes.add((value as JSUint8Array).toDart);
    }
  } on Object catch (e) {
    if (!out.isClosed) out.addError(ApiConnectionFailure('$e'));
  } finally {
    if (!bytes.isClosed) await bytes.close();
  }
}
