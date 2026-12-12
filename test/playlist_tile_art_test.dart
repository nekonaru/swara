import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:swara/screens/collections_screen.dart';
import 'package:swara/services/playlist_art_service.dart';

// Guards the collection tile art: a playlist with no stored art shows the
// fallback icon, and a collage that appears after the first lookup is
// picked up when the revision bumps.
void main() {
  // Smallest valid transparent PNG, enough for Image.file to decode.
  const png1x1 = <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ];

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('swara_tile_art');
    PlaylistArtService.debugSetDocsPath(tempDir.path);
  });

  tearDown(() async {
    PlaylistArtService.debugSetDocsPath(null);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  void seedArt(int playlistId, String fileName) {
    final artDir = Directory(p.join(tempDir.path, 'playlist_art'))
      ..createSync(recursive: true);
    File(p.join(artDir.path, fileName)).writeAsBytesSync(png1x1);
  }

  Future<void> pumpTile(
    WidgetTester tester, {
    required int playlistId,
    bool isAuto = false,
    int revision = 0,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PlaylistTileArt(
          playlistId: playlistId,
          isAuto: isAuto,
          revision: revision,
        ),
      ),
    ));
    // The art lookup does real file IO, so let it finish off the fake clock.
    // A few rounds: the lookup chains several stats, and Windows file IO in
    // a test can take longer than a single delay to come back.
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump();
      if (find.byType(Image).evaluate().isNotEmpty) break;
    }
  }

  testWidgets('no art shows the fallback icon', (tester) async {
    await pumpTile(tester, playlistId: 7201);

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.queue_music), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('an existing collage file is shown instead of the fallback',
      (tester) async {
    seedArt(7202, 'playlist_art_7202.jpg');

    await pumpTile(tester, playlistId: 7202);

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.queue_music), findsNothing);
  });

  testWidgets('a revision bump re-resolves art that appeared later',
      (tester) async {
    await pumpTile(tester, playlistId: 7203);
    expect(find.byIcon(Icons.queue_music), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    // The collage build finishes after the tile first looked: the file
    // appears on disk and the parent bumps the revision.
    seedArt(7203, 'playlist_art_7203.jpg');

    await pumpTile(tester, playlistId: 7203, revision: 1);

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.queue_music), findsNothing);
  });

  testWidgets('a manual cover wins over the collage after a refresh',
      (tester) async {
    seedArt(7204, 'playlist_art_7204.jpg');
    seedArt(7204, 'playlist_art_7204_manual.jpg');

    await pumpTile(tester, playlistId: 7204, revision: 1);

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    // cacheWidth wraps the file provider in a ResizeImage.
    dynamic provider = image.image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    final fileImage = provider as FileImage;
    expect(
        p.basename(fileImage.file.path), 'playlist_art_7204_manual.jpg');
  });
}
