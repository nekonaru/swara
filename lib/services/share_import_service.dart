import 'package:flutter/services.dart';

/// Bridge for audio files shared into Swara from other apps.
class ShareImportService {
  ShareImportService._();
  static final ShareImportService instance = ShareImportService._();

  static const MethodChannel channel = MethodChannel('swara/share_import');

  Future<List<String>> getInitialImport() async {
    try {
      final raw = await channel.invokeListMethod<String>('getInitialImport');
      return raw ?? const <String>[];
    } catch (_) {
      return const <String>[];
    }
  }

  Future<List<Map<String, String>>> getInitialPlay() async {
    try {
      final raw = await channel.invokeListMethod<dynamic>('getInitialPlay');
      return <Map<String, String>>[
        for (final item in raw ?? const <dynamic>[])
          if (item is Map)
            <String, String>{
              'uri': item['uri']?.toString() ?? '',
              'path': item['path']?.toString() ?? '',
            },
      ];
    } catch (_) {
      return const <Map<String, String>>[];
    }
  }

  Future<({int imported, int skipped, int failed, List<String> paths})>
      importUris(List<String> uris) async {
    const emptyPaths = <String>[];
    if (uris.isEmpty) {
      return (imported: 0, skipped: 0, failed: 0, paths: emptyPaths);
    }
    try {
      final raw = await channel.invokeMapMethod<String, dynamic>(
        'importAudioFiles',
        uris,
      );
      if (raw == null) {
        return (imported: 0, skipped: 0, failed: uris.length, paths: emptyPaths);
      }
      final rawPaths = raw['paths'];
      return (
        imported: (raw['imported'] as num?)?.toInt() ?? 0,
        skipped: (raw['skipped'] as num?)?.toInt() ?? 0,
        failed: (raw['failed'] as num?)?.toInt() ?? 0,
        paths: rawPaths is List
            ? <String>[
                for (final path in rawPaths)
                  if (path is String && path.isNotEmpty) path,
              ]
            : emptyPaths,
      );
    } on PlatformException {
      return (imported: 0, skipped: 0, failed: uris.length, paths: emptyPaths);
    } catch (_) {
      // Missing plugin or a malformed platform reply must not become an
      // unhandled error in the OS callback.
      return (imported: 0, skipped: 0, failed: uris.length, paths: emptyPaths);
    }
  }
}
