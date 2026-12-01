import 'package:web/web.dart' as web;

import '../platform/file_downloader.dart';

/// Saves a file by following a link the browser is told to download. The link
/// is the page's own origin, so the session cookie goes along; the answer is an
/// attachment, so the browser saves it and never shows it.
class AnchorFileDownloader implements FileDownloader {
  /// Creates the downloader.
  const AnchorFileDownloader();

  @override
  void save(String path) {
    final link = web.HTMLAnchorElement()
      ..href = path
      ..download = ''
      ..style.display = 'none';
    web.document.body?.append(link);
    link
      ..click()
      ..remove();
  }
}
