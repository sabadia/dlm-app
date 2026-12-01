import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the system lets the app show notifications, and the way to ask.
///
/// A desktop app is simply allowed. A browser asks the person, and only when
/// the request comes from something they did (a click), so the preference
/// switch asks instead of the app doing it at start-up.
abstract interface class NotificationPermission {
  /// Notifications can be shown.
  bool get granted;

  /// The person said no: asking again does nothing until they change it in the
  /// browser's site settings.
  bool get denied;

  /// Asks the person; completes with whether notifications are now allowed.
  Future<bool> request();
}

/// A permission that is always given (the desktop app).
class AlwaysGrantedPermission implements NotificationPermission {
  /// Creates it.
  const AlwaysGrantedPermission();

  @override
  bool get granted => true;

  @override
  bool get denied => false;

  @override
  Future<bool> request() async => true;
}

/// The permission of this build; the web entry point overrides it.
final notificationPermissionProvider = Provider<NotificationPermission>(
  (ref) => const AlwaysGrantedPermission(),
);
