import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/services/permission_service.dart';

// Behavior test for the startup permission prompt: the media prompt is a
// one-time intro, but a denied notification must stay askable later.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  // Permission.notification has the same value on every platform.
  const notificationGroup = 17;
  const denied = 0;
  const granted = 1;

  late List<List<int>> requests;

  setUp(() {
    requests = <List<int>>[];
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'checkPermissionStatus':
          // Only notifications are denied; every other group is granted.
          return call.arguments == notificationGroup ? denied : granted;
        case 'requestPermissions':
          final ids = (call.arguments as List).cast<int>();
          requests.add(ids);
          return <int, int>{for (final id in ids) id: denied};
        case 'shouldShowRequestPermissionRationale':
          return false;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('a denied notification stays askable after the one-time prompt',
      () async {
    // First run: the notification is asked and the one-time flag is written.
    await PermissionService.ensureEssentialPermissions();
    expect(requests.any((ids) => ids.contains(notificationGroup)), isTrue,
        reason: 'the notification is asked on the first run');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(PermissionService.askedKey), isTrue);

    // Second run with the flag already set and the notification still
    // denied: only the notification may be asked again.
    requests.clear();
    await PermissionService.ensureEssentialPermissions();
    expect(requests, isNotEmpty,
        reason: 'the one-time flag must not swallow the notification prompt');
    expect(requests.every((ids) => ids.length == 1 && ids.single == notificationGroup),
        isTrue,
        reason: 'only the notification is re-asked, never audio or photos');
  });
}
