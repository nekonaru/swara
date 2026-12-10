import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.6.0 chosen playlist cover.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('a chosen cover wins over the collage and is never rebuilt over', () {
    final art = read('lib/services/playlist_art_service.dart');
    expect(art.contains('_manualFileName'), isTrue);
    expect(art.contains('setManualCover'), isTrue);
    expect(art.contains('clearManualCover'), isTrue);
    // Existing-art resolution checks the manual file first.
    final existing = art.substring(
        art.indexOf('static Future<File?> existingArt('),
        art.indexOf('// Build (or reuse) the collage'));
    final manualAt = existing.indexOf('_manualFileName');
    final collageAt = existing.indexOf('_fileName(playlistId)');
    expect(manualAt, greaterThan(-1));
    expect(manualAt < collageAt, isTrue);
    // The build path must bail out when a manual cover exists.
    final build = art.substring(
        art.indexOf('static Future<File?> buildPlaylistArt('),
        art.indexOf('// Build the collage bytes'));
    expect(build.contains('_manualFileName'), isTrue);
  });

  test('the playlist menu offers and refreshes the cover', () {
    final screen = read('lib/screens/playlist_detail_screen.dart');
    expect(screen.contains("value: 'cover'"), isTrue);
    expect(screen.contains("value: 'coverReset'"), isTrue);
    expect(screen.contains('setManualCover(widget.playlistId'), isTrue);
    expect(screen.contains('clearManualCover(widget.playlistId)'), isTrue);
    // The header resolves its file once, so a key change must force a rebuild.
    expect(screen.contains('_coverRevision'), isTrue);
  });
}
