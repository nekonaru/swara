import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swara/services/extra_features_service.dart';

// Guard: uncaught errors must reach a local, bounded log and the global
// handlers must stay installed, so a crash report can be shared from Settings
// without ever growing without limit.
void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('swara_diag'));
  tearDown(() => temp.deleteSync(recursive: true));

  test('the log file is capped and keeps the newest entries', () async {
    final file = File('${temp.path}/diagnostics.log');
    for (var i = 0; i < 200; i++) {
      await DiagnosticsService.appendCapped(
          file, 'entry $i ${'x' * 40}', maxBytes: 2048);
    }
    final text = await file.readAsString();
    expect(await file.length(), lessThanOrEqualTo(2048));
    expect(text.contains('entry 199'), isTrue,
        reason: 'the newest entry must survive the trim');
    expect(text.contains('entry 0 '), isFalse,
        reason: 'the oldest entries are dropped first');
    // Never starts mid-line.
    expect(text.startsWith('entry '), isTrue);
  });

  test('one oversized entry is trimmed to the cap', () async {
    final file = File('${temp.path}/diagnostics.log');
    await DiagnosticsService.appendCapped(
        file, 'first line\n${'y' * 5000}', maxBytes: 1024);
    expect(await file.length(), lessThanOrEqualTo(1024));
  });

  test('global error handlers are installed and idempotent', () {
    final previousFlutter = FlutterError.onError;
    final previousPlatform = PlatformDispatcher.instance.onError;
    try {
      DiagnosticsService.resetErrorHandlersForTest();
      DiagnosticsService.installErrorHandlers();
      expect(DiagnosticsService.errorHandlersInstalled, isTrue);
      expect(FlutterError.onError, isNot(same(previousFlutter)));
      expect(PlatformDispatcher.instance.onError, isNotNull);
      expect(PlatformDispatcher.instance.onError, isNot(same(previousPlatform)));
      final installedFlutter = FlutterError.onError;
      DiagnosticsService.installErrorHandlers();
      expect(FlutterError.onError, same(installedFlutter),
          reason: 'installing twice must not chain the hook onto itself');
    } finally {
      FlutterError.onError = previousFlutter;
      PlatformDispatcher.instance.onError = previousPlatform;
      DiagnosticsService.resetErrorHandlersForTest();
    }
  });

  test('main wires the zone and the handlers before startup', () {
    final main =
        File('lib/main.dart').readAsStringSync().replaceAll('\r\n', '\n');
    expect(main.contains('runZonedGuarded(_startApp'), isTrue,
        reason: 'uncaught async errors need a zone handler');
    final install = main.indexOf('DiagnosticsService.installErrorHandlers();');
    final firstFrame = main.indexOf('PaintingBinding.instance.imageCache');
    expect(install, greaterThanOrEqualTo(0));
    expect(install, lessThan(firstFrame),
        reason: 'handlers must be up before any startup work runs');
    expect(main.contains("source: 'zone'"), isTrue);
  });

  test('log redaction removes storage paths and content URIs', () {
    final redacted = DiagnosticsService.redact(
        'failed /storage/emulated/0/Music/Secret Song.mp3 '
        'and /data/user/0/com.example.swara/cache/art.jpg '
        'and content://media/external/audio/media/42');
    expect(redacted, contains('<storage>'));
    expect(redacted, contains('<app-data>'));
    expect(redacted, contains('<content-uri>'));
    expect(redacted, isNot(contains('/storage/emulated/0')));
    expect(redacted, isNot(contains('Secret Song')));
    expect(redacted, isNot(contains('content://media')));
  });

  test('settings offers sharing the on-disk log', () {
    final extras = File('lib/screens/v5_extras_screen.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(extras.contains('DiagnosticsService.instance.redactedLogFile()'),
        isTrue);
    expect(extras.contains('ShareParams(files: [XFile(file.path)])'), isTrue);
  });
}
