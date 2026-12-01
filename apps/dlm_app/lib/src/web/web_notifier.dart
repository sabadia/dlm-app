import 'dart:async';
import 'dart:js_interop';

import 'package:dlm_platform/dlm_platform.dart';
import 'package:web/web.dart' as web;

import '../platform/notification_permission.dart';

/// Notifications through the browser's Notification API.
///
/// They show while the page is open (also in a background tab, which is the
/// point: a download finished while another tab was in front). Buttons are not
/// available to a page without a service worker, so they are left out; a click
/// brings the tab forward.
class WebNotifier implements DesktopNotifier, NotificationPermission {
  /// Creates the notifier.
  WebNotifier({this.iconPath = 'icons/Icon-192.png'});

  /// The icon shown on a notification.
  final String iconPath;

  final _taps = StreamController<NotificationTap>.broadcast();

  static String get _state => web.Notification.permission;

  @override
  bool get granted => _state == 'granted';

  @override
  bool get denied => _state == 'denied';

  @override
  Future<bool> request() async {
    if (granted) return true;
    if (denied) return false;
    try {
      final answer = await web.Notification.requestPermission().toDart;
      return answer.toDart == 'granted';
    } on Object {
      return false;
    }
  }

  /// Never asks: permission can only be requested from a click, which is the
  /// preference switch's job. Reports what the person already allowed.
  @override
  Future<bool> init({
    Map<String, List<NotificationButton>> categories = const {},
  }) async => granted;

  @override
  Stream<NotificationTap> get taps => _taps.stream;

  @override
  Future<void> show(AppNotification notification) async {
    if (!granted) return;
    final shown = web.Notification(
      notification.title,
      web.NotificationOptions(
        body: notification.body,
        icon: iconPath,
        // The same id replaces the earlier notification instead of piling up.
        tag: '${notification.id}',
      ),
    );
    shown.onclick = ((web.Event _) {
      web.window.focus();
      shown.close();
      _taps.add(NotificationTap(payload: notification.payload));
    }).toJS;
  }
}
