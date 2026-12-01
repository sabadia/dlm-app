import 'dart:typed_data';

import '../add/add_dialog.dart';

/// Files dropped on the page, held in memory.
///
/// A browser gives a page the contents of a dropped file, not its path, but the
/// rest of the app opens files by path. Each dropped file is therefore given a
/// stand-in path (`web-drop:3/name.torrent`) that this registry resolves.
class WebDroppedFiles {
  final _files = <String, ({int size, Uint8List? bytes})>{};
  var _count = 0;

  /// Keeps a dropped file and returns the stand-in path to open it by. A file
  /// larger than [maxBytes] is remembered by size only, so it can be refused
  /// with a reason instead of being read.
  String add(String name, int size, Uint8List? bytes) {
    final path = 'web-drop:${_count++}/$name';
    _files[path] = (size: size, bytes: bytes);
    return path;
  }

  /// Reads a dropped `.torrent` for the add dialog.
  Future<OpenedTorrent> readTorrent(
    String path, {
    int maxBytes = maxTorrentBytes,
  }) async {
    final file = _files[path];
    if (file == null) return const OpenedTorrentMissing();
    if (file.size > maxBytes || file.bytes == null) {
      return const OpenedTorrentTooBig();
    }
    return OpenedTorrentReady(path.split('/').last, file.bytes!);
  }

  /// Reads a dropped list of links, or null when it is not there or too big.
  Future<String?> readList(String path) async {
    final bytes = _files[path]?.bytes;
    if (bytes == null) return null;
    try {
      return String.fromCharCodes(bytes);
    } on Object {
      return null;
    }
  }
}
