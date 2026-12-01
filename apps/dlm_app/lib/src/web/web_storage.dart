import 'dart:convert';

import 'package:web/web.dart' as web;

const _prefsKey = 'dlm.preferences';

/// Reads the stored preferences document from the browser's local storage, or
/// an empty map when there is none or it cannot be read (private windows and
/// blocked storage make `localStorage` throw: the app then runs on defaults).
Map<String, Object?> readStoredPreferences() {
  try {
    final raw = web.window.localStorage.getItem(_prefsKey);
    if (raw == null) return {};
    final json = jsonDecode(raw);
    final values = json is Map<String, Object?> ? json['values'] : null;
    return values is Map<String, Object?> ? Map.of(values) : {};
  } on Object {
    return {};
  }
}

/// Writes the preferences document. A full or blocked storage loses the change,
/// never the page.
Future<void> writeStoredPreferences(String json) async {
  try {
    web.window.localStorage.setItem(_prefsKey, json);
  } on Object {
    // Storage is a convenience: the page keeps working without it.
  }
}
