import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Saves a finished file from the server to the machine the person is sitting
/// at, which is not the machine the daemon runs on when the app is the web app.
abstract interface class FileDownloader {
  /// Starts saving what [path] (a `/v1/...` path of the server) serves. The
  /// browser shows its own download progress and asks where to put it.
  void save(String path);
}

/// Cannot save: the desktop app opens files in place instead.
class UnsupportedFileDownloader implements FileDownloader {
  /// Creates the no-op downloader.
  const UnsupportedFileDownloader();

  @override
  void save(String path) =>
      throw UnsupportedError('this build opens files in place');
}

/// The downloader of this build; the web entry point overrides it.
final fileDownloaderProvider = Provider<FileDownloader>(
  (ref) => const UnsupportedFileDownloader(),
);

/// The server path that serves a finished file of task [taskId]: the whole
/// file of a task that is one file, or file [file] of a folder of files.
String taskContentPath(String taskId, {int? file}) =>
    '/v1/tasks/${Uri.encodeComponent(taskId)}/content'
    '${file == null ? '' : '?file=$file'}';
