import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swara/models/song.dart';
import 'package:swara/services/spotify_service.dart';

// Guards for the v8.1 Spotify export release.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  Song song(int id, String title, String artist) => Song(
        id: id,
        filePath: '/storage/emulated/0/Music/$title.mp3',
        title: title,
        artist: artist,
        album: 'Album',
        durationMs: 200000,
      );

  test('PKCE challenge matches the RFC 7636 vector', () {
    expect(
      SpotifyService.challengeFor(
          'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
    final verifier = SpotifyService.randomUrlSafe(64);
    expect(verifier.length, 64);
    expect(RegExp(r'^[A-Za-z0-9\-._~]+$').hasMatch(verifier), isTrue);
  });

  test('CSV and JSON carry matched and unmatched rows', () {
    final matched = SpotifyMatch(
      song: song(1, 'Faded', 'Alan Walker'),
      uri: 'spotify:track:abc',
      title: 'Faded',
      artist: 'Alan Walker',
      album: 'Different World',
      durationMs: 212000,
    );
    final missing = SpotifyMatch(song: song(2, 'Local Only', 'Nobody'));
    final csv = SpotifyService.buildCsv([matched, missing]);
    expect(csv.startsWith('title,artist,album,duration_ms,spotify_uri'), isTrue);
    expect(csv.contains('spotify:track:abc'), isTrue);
    expect(csv.contains('Local Only'), isTrue);
    final json = SpotifyService.buildJson([matched, missing]);
    expect(json.contains('"spotify_uri": "spotify:track:abc"'), isTrue);
    expect(json.contains('"spotify_uri": null'), isTrue);
    expect(matched.selected, isTrue);
    expect(missing.selected, isFalse);
  });

  test('service uses current Spotify endpoints and PKCE only', () {
    final s = read('lib/services/spotify_service.dart');
    expect(s.contains("'/me/playlists'"), isTrue);
    expect(s.contains("'/playlists/\$id/items'"), isTrue);
    expect(s.contains('maxTracksPerRequest = 100'), isTrue);
    expect(s.contains("'public': false"), isTrue);
    expect(s.contains("'code_challenge_method': 'S256'"), isTrue);
    expect(s.contains('client_secret'), isFalse);
    expect(s.contains("'limit': '5'"), isTrue);
    expect(s.contains('swara://spotify-callback'), isTrue);
  });

  test('native side receives the OAuth redirect', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest.contains('android:scheme="swara"'), isTrue);
    expect(manifest.contains('android:host="spotify-callback"'), isTrue);
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'MainActivity.kt',
    );
    expect(kt.contains('swara/spotify'), isTrue);
    expect(kt.contains('collectSpotifyIntent'), isTrue);
    expect(kt.contains('pendingSpotifyCallback'), isTrue);
  });

  final pubspec = read('pubspec.yaml');
  test('crypto is a declared dependency', () {
    expect(pubspec.contains('crypto: ^3.0.0'), isTrue);
  });

  test('export is reachable from playlists and multi-select', () {
    final playlist = read('lib/screens/playlist_detail_screen.dart');
    expect(playlist.contains('SpotifyExportScreen('), isTrue);
    final library = read('lib/screens/library_screen.dart');
    expect(library.contains('SpotifyExportScreen(songs: selected)'), isTrue);
  });
}
