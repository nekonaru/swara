import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:swara/screens/playlist_detail_screen.dart';
import 'package:swara/services/playlist_art_service.dart';

// Guards the playlist header art: a playlist with no stored cover shows its
// initial letter and song count on a gradient, and a collage that appears
// after the first lookup is picked up when the revision bumps.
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
    tempDir = await Directory.systemTemp.createTemp('swara_header_art');
    PlaylistArtService.debugSetDocsPath(tempDir.path);
  });

  tearDown(() async {
    PlaylistArtService.debugSetDocsPath(null);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> pumpHeader(
    WidgetTester tester, {
    required int playlistId,
    required String name,
    required int songCount,
    int revision = 0,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PlaylistHeaderArt(
          playlistId: playlistId,
          playlistName: name,
          songCount: songCount,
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

  testWidgets('no art shows the initial letter and count, not a music note',
      (tester) async {
    await pumpHeader(tester,
        playlistId: 7101, name: 'Most Played', songCount: 12);

    expect(tester.takeException(), isNull);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsNothing);
    expect(find.byIcon(Icons.queue_music), findsNothing);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('fallback initial and count fit the tile at 2.3x text',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2.3),
          ),
          child: child!,
        ),
        home: const Scaffold(
          body: PlaylistHeaderArt(
            playlistId: 7105,
            playlistName: 'Most Played',
            songCount: 12,
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('an emoji name shows the whole emoji, not a broken half',
      (tester) async {
    await pumpHeader(tester,
        playlistId: 7104, name: '🎵Mix', songCount: 3);

    expect(tester.takeException(), isNull);
    expect(find.text('🎵'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('an existing collage file is shown instead of the fallback',
      (tester) async {
    final artDir = Directory(p.join(tempDir.path, 'playlist_art'))
      ..createSync(recursive: true);
    File(p.join(artDir.path, 'playlist_art_7102.jpg'))
        .writeAsBytesSync(png1x1);

    await pumpHeader(tester,
        playlistId: 7102, name: 'Daily Mix', songCount: 25);

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('D'), findsNothing);
    expect(find.byIcon(Icons.music_note), findsNothing);
  });

  testWidgets('a revision bump re-resolves art that appeared later',
      (tester) async {
    await pumpHeader(tester,
        playlistId: 7103, name: 'Most Played', songCount: 12);
    expect(find.text('M'), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    // The collage build finishes after the header first looked: the file
    // appears on disk and the parent bumps the revision.
    final artDir = Directory(p.join(tempDir.path, 'playlist_art'))
      ..createSync(recursive: true);
    File(p.join(artDir.path, 'playlist_art_7103.jpg'))
        .writeAsBytesSync(png1x1);

    await pumpHeader(tester,
        playlistId: 7103,
        name: 'Most Played',
        songCount: 12,
        revision: 1);

    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('M'), findsNothing);
  });
}
