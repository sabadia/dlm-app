import 'dart:convert';

import 'package:dlm_core/dlm_core.dart';
import 'package:test/test.dart';

void main() {
  const theme = Pref<String>.plain('ui.theme', 'system');
  const profileScoped = Pref<int>.plain('table.rows', 10);

  test('a store with its own storage reads what was stored', () {
    final store = PreferencesStore.withStorage(
      values: const {'ui.theme': 'dark', 'profiles.web.table.rows': 25},
      save: (_) async {},
    );
    expect(store.get(theme), 'dark');
    expect(store.get(profileScoped, profile: 'web'), 25);
    expect(store.get(profileScoped), 10);
  });

  test('every change is saved as one JSON document with the version', () async {
    final saved = <String>[];
    final store = PreferencesStore.withStorage(
      values: const {},
      save: (json) async => saved.add(json),
    );
    await store.set(theme, 'light');
    await store.set(profileScoped, 50, profile: 'web');
    expect(saved, hasLength(2));
    expect(jsonDecode(saved.last), {
      'version': 1,
      'values': {'ui.theme': 'light', 'profiles.web.table.rows': 50},
    });
    final announced = <String>[];
    store.changes.listen(announced.add);
    await store.reset(theme);
    expect(announced, ['ui.theme']);
    expect(store.get(theme), 'system');
    expect((jsonDecode(saved.last) as Map<String, Object?>)['values'], {
      'profiles.web.table.rows': 50,
    });
  });

  test('a failed save does not stop the next one', () async {
    var calls = 0;
    final store = PreferencesStore.withStorage(
      values: const {},
      save: (_) async {
        if (++calls == 1) throw StateError('storage is full');
      },
    );
    await expectLater(store.set(theme, 'a'), throwsStateError);
    await store.set(theme, 'b');
    expect(calls, 2);
    expect(store.get(theme), 'b');
  });

  test('the values passed in are copied, not shared', () async {
    final initial = <String, Object?>{'ui.theme': 'dark'};
    final store = PreferencesStore.withStorage(
      values: initial,
      save: (_) async {},
    );
    await store.set(theme, 'light');
    expect(initial['ui.theme'], 'dark');
  });
}
