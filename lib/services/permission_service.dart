import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One-time audio/notification permission prompt, shared by the onboarding
/// finish action and the home screen for returning users. Asking during the
/// intro animation would pause the splash and make the handoff stutter.
class PermissionService {
  PermissionService._();

  static const String askedKey = 'essential_permissions_asked';

  static Future<void> ensureEssentialPermissions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // The one-time flag wraps only the media prompts. Notification stays
      // outside it: a denial there must remain askable on a later start.
      if (!(prefs.getBool(askedKey) ?? false)) {
        if (!await Permission.audio.isGranted) {
          await Permission.audio.request();
        }
        // Folder cover art reads sibling images. On Android 13+ that needs
        // READ_MEDIA_IMAGES; on older versions this call is a no-op because
        // READ_EXTERNAL_STORAGE already covers images.
        if (!await Permission.photos.isGranted) {
          await Permission.photos.request();
        }
        // Audio is a one-time intro prompt. Notification is intentionally
        // not part of this flag so a denial can be fixed later.
        await prefs.setBool(askedKey, true);
      }
    } catch (e) {
      // Permission prompts are best effort; the app stays usable without.
      debugPrint('Essential permission prompt failed: $e');
    }
    await ensureNotificationPermission();
  }

  /// Ask for notifications while the OS can still show the dialog. After a
  /// denial the system stops prompting on its own, and the Settings entry
  /// that opens the OS app settings covers the rest.
  static Future<void> ensureNotificationPermission() async {
    try {
      final notifications = await Permission.notification.status;
      if (!notifications.isGranted && !notifications.isPermanentlyDenied) {
        await Permission.notification.request();
      }
    } catch (e) {
      // Best effort, same as the media prompts.
      debugPrint('Notification permission prompt failed: $e');
    }
  }
}
