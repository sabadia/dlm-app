import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../add/add_dialog.dart';
import 'dropped_files_registry.dart';

/// Takes files dragged onto the page. While files are over it, it frames the
/// child like the desktop's drop target does.
class WebDropZone extends StatefulWidget {
  /// Wraps [child]; [onDrop] gets the stand-in paths of the dropped files.
  const WebDropZone({
    required this.files,
    required this.onDrop,
    required this.child,
    this.highlight = const Color(0xFF0A84FF),
    super.key,
  });

  /// Where the dropped files are kept.
  final WebDroppedFiles files;

  /// Called with the stand-in paths of what was dropped.
  final void Function(List<String> paths) onDrop;

  /// What the zone covers.
  final Widget child;

  /// The colour of the frame shown during a drag.
  final Color highlight;

  @override
  State<WebDropZone> createState() => _WebDropZoneState();
}

class _WebDropZoneState extends State<WebDropZone> {
  var _over = false;
  var _depth = 0;

  late final web.EventListener _enter = ((web.Event e) {
    if (!_hasFiles(e)) return;
    e.preventDefault();
    _depth++;
    if (!_over) setState(() => _over = true);
  }).toJS;

  late final web.EventListener _hover = ((web.Event e) {
    if (!_hasFiles(e)) return;
    // Without this the browser would open the file instead of dropping it.
    e.preventDefault();
    (e as web.DragEvent).dataTransfer?.dropEffect = 'copy';
  }).toJS;

  late final web.EventListener _leave = ((web.Event e) {
    if (!_hasFiles(e)) return;
    _depth--;
    if (_depth <= 0 && _over) setState(() => _over = false);
  }).toJS;

  late final web.EventListener _drop = ((web.Event e) {
    if (!_hasFiles(e)) return;
    e.preventDefault();
    _depth = 0;
    if (_over) setState(() => _over = false);
    final list = (e as web.DragEvent).dataTransfer?.files;
    if (list != null) unawaited(_take(list));
  }).toJS;

  static bool _hasFiles(web.Event e) {
    final types = (e as web.DragEvent).dataTransfer?.types;
    if (types == null) return false;
    return types.toDart.any((t) => t.toDart == 'Files');
  }

  Future<void> _take(web.FileList list) async {
    final paths = <String>[];
    for (var i = 0; i < list.length; i++) {
      final file = list.item(i);
      if (file == null) continue;
      final name = file.name;
      final lower = name.toLowerCase();
      // Only what the app can add is read; a big file is refused by its size
      // alone (a torrent over the limit) or skipped (anything else).
      final isTorrent = lower.endsWith('.torrent');
      final limit = isTorrent ? maxTorrentBytes : 1024 * 1024;
      Uint8List? bytes;
      if (file.size <= limit) {
        try {
          bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
        } on Object {
          continue;
        }
      } else if (!isTorrent) {
        continue;
      }
      paths.add(widget.files.add(name, file.size, bytes));
    }
    if (paths.isNotEmpty && mounted) widget.onDrop(paths);
  }

  @override
  void initState() {
    super.initState();
    web.document
      ..addEventListener('dragenter', _enter)
      ..addEventListener('dragover', _hover)
      ..addEventListener('dragleave', _leave)
      ..addEventListener('drop', _drop);
  }

  @override
  void dispose() {
    web.document
      ..removeEventListener('dragenter', _enter)
      ..removeEventListener('dragover', _hover)
      ..removeEventListener('dragleave', _leave)
      ..removeEventListener('drop', _drop);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      if (_over)
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: widget.highlight, width: 3),
                color: widget.highlight.withValues(alpha: 0.08),
              ),
            ),
          ),
        ),
    ],
  );
}
