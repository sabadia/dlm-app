import 'package:dlm_core/dlm_core.dart';
import 'package:test/test.dart';

void main() {
  test(
    'a logger without files keeps lines in memory and hands them to the sink',
    () {
      final sunk = <String>[];
      final logger =
          AppLogger.inMemory(
              redactor: Redactor(),
              memoryLines: 2,
              sink: sunk.add,
              now: () => DateTime.utc(2026, 12, 1, 9),
            )
            ..info('one')
            ..warning('two', error: 'boom')
            ..info('three')
            ..debug('dropped: below the level');
      expect(logger.recent, hasLength(2));
      expect(logger.recent.first, contains('two | boom'));
      expect(sunk, hasLength(3));
      expect(sunk.first, startsWith('2026-12-01T09:00:00.000Z INFO'));
      expect(logger.files(), isEmpty);
    },
  );

  test('secrets are redacted before the sink sees them', () {
    final sunk = <String>[];
    final logger = AppLogger.inMemory(redactor: Redactor(), sink: sunk.add)
      ..info('Authorization: Bearer dlmt_abcdefghijklmnopqrstuvwxyz0123456789');
    expect(sunk.single, isNot(contains('abcdefghijklmnopqrstuvwxyz')));
    expect(logger.recent.single, isNot(contains('abcdefghijklmnopqrstuvwxyz')));
  });
}
