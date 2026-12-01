import 'dart:convert';
import 'dart:typed_data';

import 'package:dlm_app/src/add/add_dialog.dart';
import 'package:dlm_app/src/platform/dropped_files.dart';
import 'package:dlm_app/src/web/dropped_files_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late WebDroppedFiles files;
  setUp(() => files = WebDroppedFiles());

  test('a dropped file is opened by a stand-in path that keeps its name', () {
    final a = files.add('one.torrent', 3, Uint8List.fromList([1, 2, 3]));
    final b = files.add('one.torrent', 3, Uint8List.fromList([4, 5, 6]));
    expect(a, startsWith('web-drop:'));
    expect(a, endsWith('/one.torrent'));
    // Two drops of the same name are two files.
    expect(a, isNot(b));
  });

  test(
    'a stand-in path is read as a torrent, with its bytes and name',
    () async {
      final path = files.add('movie.torrent', 3, Uint8List.fromList([1, 2, 3]));
      final opened = await files.readTorrent(path);
      expect(opened, isA<OpenedTorrentReady>());
      final ready = opened as OpenedTorrentReady;
      expect(ready.name, 'movie.torrent');
      expect(ready.bytes, [1, 2, 3]);
    },
  );

  test('a torrent over the limit is refused by its size, unread', () async {
    final path = files.add('huge.torrent', maxTorrentBytes + 1, null);
    expect(await files.readTorrent(path), isA<OpenedTorrentTooBig>());
    // The limit is the caller's too (a test can lower it).
    final small = files.add('a.torrent', 10, Uint8List(10));
    expect(
      await files.readTorrent(small, maxBytes: 5),
      isA<OpenedTorrentTooBig>(),
    );
  });

  test('a path nobody dropped is missing', () async {
    expect(
      await files.readTorrent('web-drop:99/x.torrent'),
      isA<OpenedTorrentMissing>(),
    );
    expect(await files.readList('web-drop:99/x.txt'), isNull);
  });

  test('a dropped list of links is read as text', () async {
    const text = 'https://example.test/a\nhttps://example.test/b\n';
    final path = files.add('links.txt', text.length, utf8.encode(text));
    expect(await files.readList(path), text);
  });

  test('a list that was too big to read is skipped, not guessed at', () async {
    final path = files.add('big.txt', 5 << 20, null);
    expect(await files.readList(path), isNull);
  });

  test(
    'what the shell does with a drop: torrents by path, links by text',
    () async {
      final torrent = files.add('x.torrent', 3, Uint8List(3));
      final list = files.add(
        'links.txt',
        30,
        utf8.encode('https://example.test/file.zip\n'),
      );
      final other = files.add('photo.png', 3, Uint8List(3));
      final open = await openFromDrop([
        torrent,
        list,
        other,
      ], read: files.readList);
      expect(open.torrents, [torrent]);
      expect(open.links, ['https://example.test/file.zip']);
    },
  );
}
