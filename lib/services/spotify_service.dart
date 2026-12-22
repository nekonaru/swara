import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/song.dart';

/// One local song paired with the best Spotify catalog match, if any.
class SpotifyMatch {
  final Song song;
  String? uri;
  String? title;
  String? artist;
  String? album;
  int? durationMs;
  String? error;
  bool selected;

  SpotifyMatch({
    required this.song,
    this.uri,
    this.title,
    this.artist,
    this.album,
    this.durationMs,
    this.error,
    bool? selected,
  }) : selected = selected ?? uri != null;

  bool get matched => uri != null;
}

class SpotifyException implements Exception {
  final String message;
  final int? status;

  const SpotifyException(this.message, {this.status});

  @override
  String toString() => message;
}

/// Spotify playlist export for local songs.
///
/// Uses the Authorization Code flow with PKCE, so no client secret ever
/// lives in the app. The user supplies their own Client ID from the Spotify
/// Developer Dashboard. Tokens stay in memory only: closing the app logs out.
///
/// Endpoints are the current ones (verified against the official reference):
/// POST /me/playlists to create, POST /playlists/{id}/items to add tracks,
/// at most 100 URIs per request. Search is capped at 10 results by Spotify.
class SpotifyService {
  SpotifyService._();

  static final SpotifyService instance = SpotifyService._();

  static const String redirectUri = 'swara://spotify-callback';
  static const String _clientIdKey = 'spotify_client_id_v9';
  static const String _scopes =
      'playlist-modify-private playlist-modify-public';
  static const String _tokenEndpoint = 'https://accounts.spotify.com/api/token';
  static const MethodChannel _channel = MethodChannel('swara/spotify');
  static const int maxTracksPerRequest = 100;

  final http.Client _http = http.Client();

  String clientId = '';
  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;
  static const String _stateKey = 'spotify_pkce_state_v9';
  static const String _verifierKey = 'spotify_pkce_verifier_v9';
  Completer<bool>? _loginCompleter;
  bool _listening = false;
  bool _handlingCallback = false;

  bool get isLoggedIn => _accessToken != null;
  bool get hasClientId => clientId.isNotEmpty;

  Future<void> loadClientId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      clientId = prefs.getString(_clientIdKey) ?? '';
    } catch (_) {
      clientId = '';
    }
  }

  Future<void> setClientId(String value) async {
    clientId = value.trim();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (clientId.isEmpty) {
        await prefs.remove(_clientIdKey);
      } else {
        await prefs.setString(_clientIdKey, clientId);
      }
    } catch (_) {
      // Best effort: the id still works for this session when unsaved.
    }
  }

  /// A cryptographically random string using the PKCE allowed alphabet.
  static String randomUrlSafe(int length) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)])
        .join();
  }

  /// S256 code challenge: base64url(SHA-256(verifier)) without padding.
  /// Exposed so the guard test can check the RFC 7636 vector.
  static String challengeFor(String verifier) {
    final digest = sha256.convert(ascii.encode(verifier));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  /// Create a fresh PKCE attempt. State and verifier are persisted (they are
  /// not tokens) so a redirect that cold-starts the app after the browser
  /// step can still be completed.
  Future<Uri> beginLogin() async {
    final verifier = randomUrlSafe(64);
    final state = randomUrlSafe(16);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stateKey, state);
      await prefs.setString(_verifierKey, verifier);
    } catch (e) {
      // The callback cannot validate without the saved pair, so record it
      // instead of letting the login time out silently.
      debugPrint('Spotify: saving the PKCE state failed: $e');
    }
    return Uri.https('accounts.spotify.com', '/authorize', {
      'client_id': clientId,
      'response_type': 'code',
      'redirect_uri': redirectUri,
      'code_challenge_method': 'S256',
      'code_challenge': challengeFor(verifier),
      'state': state,
      'scope': _scopes,
    });
  }

  /// Arm the native callback listener once per app run.
  Future<void> listen() async {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onSpotifyCallback') return null;
      final args = call.arguments;
      if (args is Map) {
        await _handleCallback(Map<String, dynamic>.from(args));
      }
      return null;
    });
    await _channel.invokeMethod<void>('notifyHandlerReady');
    final initial = await _channel.invokeMethod<Map>('getInitialCallback');
    if (initial != null) {
      await _handleCallback(Map<String, dynamic>.from(initial));
    }
  }

  /// Open the Spotify consent page and wait for the redirect back into the
  /// app. Returns false on denial, mismatch or timeout.
  Future<bool> login() async {
    if (!hasClientId) {
      throw const SpotifyException('Client ID is empty');
    }
    await listen();
    // A second tap must not strand the first waiting future.
    if (_loginCompleter != null && !_loginCompleter!.isCompleted) {
      _loginCompleter!.complete(false);
    }
    _loginCompleter = Completer<bool>();
    final opened = await launchUrl(await beginLogin(),
        mode: LaunchMode.externalApplication);
    if (!opened) {
      _loginCompleter = null;
      throw const SpotifyException('Could not open the Spotify login page');
    }
    return _loginCompleter!.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () => false,
    );
  }

  Future<void> _handleCallback(Map<String, dynamic> data) async {
    if (_handlingCallback) return;
    String? expected;
    String? verifier;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      expected = prefs.getString(_stateKey);
      verifier = prefs.getString(_verifierKey);
      // Validate first, for error callbacks too: a stale or spoofed redirect
      // must never cancel a newer login attempt.
      if (expected == null ||
          verifier == null ||
          data['state'] != expected) {
        return;
      }
    } catch (_) {
      return;
    }
    // The stored pair stays in prefs until the exchange succeeds, so a cold
    // start after process death can still finish. This flag makes handling
    // one-shot within the process and prevents a replayed redirect from
    // starting a second exchange.
    _handlingCallback = true;
    // Capture the completer of this attempt, not whatever exists later.
    final completer = _loginCompleter;
    void finish(bool value) {
      if (completer != null && !completer.isCompleted) completer.complete(value);
    }

    try {
      if (data['error'] != null) {
        finish(false);
        return;
      }
      final code = data['code'] as String?;
      if (code == null) {
        finish(false);
        return;
      }
      // A callback that cold-starts the app reaches this path before the
      // export screen has had a chance to load the configured client ID.
      if (clientId.isEmpty) await loadClientId();
      if (clientId.isEmpty) {
        finish(false);
        return;
      }
      await _exchangeCode(code, verifier);
      try {
        await prefs.remove(_stateKey);
        await prefs.remove(_verifierKey);
      } catch (_) {
        // The login already succeeded; a stale pair is rejected next time
        // because Spotify codes are single-use.
      }
      finish(true);
    } catch (_) {
      finish(false);
    } finally {
      _handlingCallback = false;
    }
  }

  Future<void> _exchangeCode(String code, String verifier) async {
    final res = await _http.post(
      Uri.parse(_tokenEndpoint),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': clientId,
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirectUri,
        'code_verifier': verifier,
      },
    );
    _storeToken(res);
  }

  void _storeToken(http.Response res) {
    Map<String, dynamic> json = const {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      // A non-JSON body is expected on failures; the status check below
      // reports it with the generic message.
    }
    if (res.statusCode != 200) {
      throw SpotifyException(
        (json['error_description'] ?? json['error'] ?? 'Token request failed')
            .toString(),
        status: res.statusCode,
      );
    }
    _accessToken = json['access_token'] as String?;
    _refreshToken = json['refresh_token'] as String? ?? _refreshToken;
    final seconds = (json['expires_in'] as num?)?.toInt() ?? 3600;
    _expiresAt = DateTime.now().add(Duration(seconds: seconds - 30));
  }

  Future<void> _ensureToken() async {
    if (_accessToken == null) {
      throw const SpotifyException('Not logged in');
    }
    final expiry = _expiresAt;
    if (expiry != null && DateTime.now().isBefore(expiry)) return;
    if (_refreshToken == null) {
      _accessToken = null;
      throw const SpotifyException('Session expired, log in again');
    }
    final res = await http.post(
      Uri.parse(_tokenEndpoint),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': clientId,
        'grant_type': 'refresh_token',
        'refresh_token': _refreshToken!,
      },
    );
    _storeToken(res);
  }

  Future<http.Response> _api(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    int retry = 0,
    bool authRetry = false,
  }) async {
    await _ensureToken();
    final uri = Uri.https('api.spotify.com', '/v1$path', query);
    final headers = <String, String>{
      'Authorization': 'Bearer $_accessToken',
      if (body != null) 'Content-Type': 'application/json',
    };
    final encoded = body == null ? null : jsonEncode(body);
    final http.Response res;
    switch (method) {
      case 'POST':
        res = await _http.post(uri, headers: headers, body: encoded);
      case 'PUT':
        res = await _http.put(uri, headers: headers, body: encoded);
      case 'DELETE':
        res = await _http.delete(uri, headers: headers, body: encoded);
      default:
        res = await _http.get(uri, headers: headers);
    }
    if (res.statusCode == 429 && retry < 2) {
      final wait = int.tryParse(res.headers['retry-after'] ?? '') ?? 2;
      await Future.delayed(Duration(seconds: wait.clamp(1, 30)));
      return _api(method, path,
          query: query, body: body, retry: retry + 1, authRetry: authRetry);
    }
    if (res.statusCode == 401 && !authRetry) {
      _expiresAt = null;
      return _api(method, path,
          query: query, body: body, retry: retry, authRetry: true);
    }
    if (res.statusCode >= 300) {
      String detail = 'HTTP ${res.statusCode}';
      try {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final error = json['error'];
        if (error is Map && error['message'] != null) {
          detail = error['message'].toString();
        }
      } catch (_) {
        // A non-JSON error body keeps the HTTP status as the detail.
      }
      throw SpotifyException(detail, status: res.statusCode);
    }
    return res;
  }

  static String _norm(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Best catalog match for one local song. Tracks with no artist still
  /// search by title. A weak match returns an unmatched entry, never a guess.
  Future<SpotifyMatch> matchSong(Song song) async {
    final title = song.title.trim();
    final artist = song.artist.trim();
    final query = StringBuffer();
    if (title.isNotEmpty) {
      query.write('track:"${title.replaceAll('"', ' ')}" ');
    }
    if (artist.isNotEmpty && artist != 'Unknown Artist') {
      query.write('artist:"${artist.replaceAll('"', ' ')}"');
    }
    if (query.toString().trim().isEmpty) {
      return SpotifyMatch(song: song);
    }
    final res = await _api('GET', '/search', query: {
      'q': query.toString().trim(),
      'type': 'track',
      'limit': '5',
    });
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final items =
        (((decoded['tracks'] as Map?)?['items']) as List?) ?? const [];
    final wantedTitle = _norm(title);
    final wantedArtist = _norm(artist);
    SpotifyMatch best = SpotifyMatch(song: song);
    var bestScore = 0;
    for (final item in items) {
      if (item is! Map) continue;
      final trackName = _norm((item['name'] as String?) ?? '');
      final artists = ((item['artists'] as List?) ?? const [])
          .whereType<Map>()
          .map((a) => _norm((a['name'] as String?) ?? ''))
          .join(' ');
      final duration = (item['duration_ms'] as num?)?.toInt() ?? 0;
      // Hard gates first. A title match with a completely different artist is
      // a different song, so it is rejected instead of scored.
      final titleOk = trackName == wantedTitle ||
          trackName.contains(wantedTitle) ||
          wantedTitle.contains(trackName);
      if (!titleOk || trackName.isEmpty) continue;
      if (wantedArtist.isNotEmpty) {
        final artistOk = artists == wantedArtist ||
            artists.contains(wantedArtist) ||
            wantedArtist.contains(artists);
        if (!artistOk) continue;
      } else if (trackName != wantedTitle) {
        // No artist to cross-check: only an exact title is trustworthy.
        continue;
      }
      var score = 0;
      if (trackName == wantedTitle) {
        score += 10;
      } else {
        score += 5;
      }
      if (wantedArtist.isNotEmpty) {
        if (artists == wantedArtist) {
          score += 10;
        } else {
          score += 5;
        }
      } else {
        score += 3;
      }
      if (song.durationMs > 0 &&
          duration > 0 &&
          (duration - song.durationMs).abs() < 12000) {
        score += 3;
      }
      if (score > bestScore) {
        bestScore = score;
        final album = (item['album'] as Map?) ?? const {};
        best = SpotifyMatch(
          song: song,
          uri: item['uri'] as String?,
          title: item['name'] as String?,
          artist: ((item['artists'] as List?) ?? const [])
              .whereType<Map>()
              .map((a) => (a['name'] as String?) ?? '')
              .where((n) => n.isNotEmpty)
              .join(', '),
          album: album['name'] as String?,
          durationMs: duration,
        );
      }
    }
    // Both gates above already ran; a remaining candidate needs a real score.
    if (bestScore < 10) return SpotifyMatch(song: song);
    return best;
  }

  /// Match a list politely, with cancellation and progress. Spotify applies a
  /// rolling rate limit, so a small delay separates searches.
  Future<List<SpotifyMatch>> matchSongs(
    List<Song> songs, {
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final out = <SpotifyMatch>[];
    for (var i = 0; i < songs.length; i++) {
      if (isCancelled?.call() == true) break;
      try {
        out.add(await matchSong(songs[i]));
      } catch (e) {
        out.add(SpotifyMatch(song: songs[i], error: e.toString()));
      }
      onProgress?.call(i + 1, songs.length);
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    return out;
  }

  /// Create a private playlist and append tracks in batches of 100.
  /// Returns the playlist URL. Progress is reported after each batch.
  Future<Uri> createPlaylistAndAdd({
    required String name,
    required List<String> uris,
    String description = '',
    void Function(int added, int total)? onProgress,
  }) async {
    if (uris.isEmpty) throw const SpotifyException('Nothing to add');
    final created = await _api('POST', '/me/playlists', body: {
      'name': name,
      'public': false,
      'description': description,
    });
    final json = jsonDecode(created.body) as Map<String, dynamic>;
    final id = json['id'] as String?;
    final url = ((json['external_urls'] as Map?)?['spotify']) as String?;
    if (id == null) throw const SpotifyException('Playlist was not created');
    for (var i = 0; i < uris.length; i += maxTracksPerRequest) {
      final end = (i + maxTracksPerRequest).clamp(0, uris.length);
      await _api('POST', '/playlists/$id/items',
          body: {'uris': uris.sublist(i, end)});
      onProgress?.call(end, uris.length);
      if (end < uris.length) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    return url == null ? Uri.parse('https://open.spotify.com') : Uri.parse(url);
  }

  void logout() {
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
  }

  /// CSV for any spreadsheet. The URI column is empty when not matched.
  static String buildCsv(List<SpotifyMatch> rows) {
    String cell(String? value) {
      var text = value ?? '';
      // A tag starting with a formula character would run in a spreadsheet.
      if (text.isNotEmpty && '=+-@'.contains(text[0])) {
        text = "'$text";
      }
      return '"${text.replaceAll('"', '""')}"';
    }
    final buffer = StringBuffer()
      ..writeln('title,artist,album,duration_ms,spotify_uri');
    for (final row in rows) {
      buffer.writeln([
        cell(row.title ?? row.song.title),
        cell(row.artist ?? row.song.artist),
        cell(row.album ?? row.song.album),
        row.durationMs ?? row.song.durationMs,
        cell(row.uri),
      ].join(','));
    }
    return buffer.toString();
  }

  static String buildJson(List<SpotifyMatch> rows) {
    return const JsonEncoder.withIndent('  ').convert([
      for (final row in rows)
        {
          'local_path': row.song.filePath,
          'title': row.title ?? row.song.title,
          'artist': row.artist ?? row.song.artist,
          'album': row.album ?? row.song.album,
          'duration_ms': row.durationMs ?? row.song.durationMs,
          'spotify_uri': row.uri,
        },
    ]);
  }
}
