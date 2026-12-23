import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../services/spotify_service.dart';

/// Export local songs to Spotify, or to a file when no account is set up.
/// The file path always works; the direct send needs the user's own Spotify
/// app Client ID and account.
class SpotifyExportScreen extends StatefulWidget {
  const SpotifyExportScreen({
    super.key,
    required this.songs,
    this.initialPlaylistName = 'Swara',
  });

  final List<Song> songs;
  final String initialPlaylistName;

  @override
  State<SpotifyExportScreen> createState() => _SpotifyExportScreenState();
}

class _SpotifyExportScreenState extends State<SpotifyExportScreen> {
  final _clientId = TextEditingController();
  final _playlistName = TextEditingController();

  List<SpotifyMatch> _matches = const [];
  bool _matching = false;
  bool _sending = false;
  bool _cancel = false;
  String _progress = '';
  String? _resultUrl;
  String? _error;

  SpotifyService get _spotify => SpotifyService.instance;

  @override
  void initState() {
    super.initState();
    _playlistName.text = widget.initialPlaylistName;
    _spotify.loadClientId().then((_) {
      if (!mounted) return;
      setState(() => _clientId.text = _spotify.clientId);
      _spotify.listen().catchError((Object _) {});
    });
  }

  @override
  void dispose() {
    _cancel = true;
    _clientId.dispose();
    _playlistName.dispose();
    super.dispose();
  }

  Future<void> _saveClientId() async {
    await _spotify.setClientId(_clientId.text);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _login() async {
    setState(() => _error = null);
    try {
      final ok = await _spotify.login();
      if (!mounted) return;
      setState(() => _error = ok ? null : AppLocalizations.of(context)!.spotifyLoginFailed);
    } catch (e) {
      if (mounted) setState(() => _error = '${AppLocalizations.of(context)!.spotifyError}$e');
    }
  }

  Future<void> _match() async {
    if (widget.songs.isEmpty) return;
    setState(() {
      _matching = true;
      _cancel = false;
      _error = null;
      _progress = '';
    });
    try {
      final result = await _spotify.matchSongs(
        widget.songs,
        isCancelled: () => _cancel,
        onProgress: (done, total) {
          if (mounted) {
            setState(() => _progress = AppLocalizations.of(context)!.spotifyProgress(done, total));
          }
        },
      );
      if (mounted) setState(() => _matches = result);
    } catch (e) {
      if (mounted) setState(() => _error = '${AppLocalizations.of(context)!.spotifyError}$e');
    } finally {
      if (mounted) setState(() => _matching = false);
    }
  }

  Future<void> _exportFile({required bool csv}) async {
    // A cancelled match returns a partial list. Merge by id so the export
    // still contains every chosen song, matched ones first.
    final byId = {for (final m in _matches) m.song.id: m};
    final rows = <SpotifyMatch>[
      for (final song in widget.songs)
        byId[song.id] ?? SpotifyMatch(song: song),
    ];
    final content =
        csv ? SpotifyService.buildCsv(rows) : SpotifyService.buildJson(rows);
    try {
      final dir = await getTemporaryDirectory();
      final name = 'swara_spotify_${DateTime.now().millisecondsSinceEpoch}'
          '${csv ? '.csv' : '.json'}';
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      await file.writeAsString(content);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: widget.initialPlaylistName),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '${AppLocalizations.of(context)!.spotifyError}$e');
    }
  }

  Future<void> _send() async {
    final selected =
        _matches.where((m) => m.selected && m.uri != null).toList();
    if (selected.isEmpty) return;
    final l = AppLocalizations.of(context)!;
    final name = _playlistName.text.trim().isEmpty
        ? widget.initialPlaylistName
        : _playlistName.text.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.spotifySend),
        content: Text('${AppLocalizations.of(context)!.spotifyConfirmSend}\n'
            '${selected.length} ${AppLocalizations.of(context)!.spotifyMatchedCount}\n'
            '${AppLocalizations.of(context)!.spotifyPrivate}\n$name'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context)!.spotifySend),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _sending = true;
      _error = null;
      _progress = '';
    });
    try {
      final url = await _spotify.createPlaylistAndAdd(
        name: name,
        uris: [for (final m in selected) m.uri!],
        description: 'Made with Swara from local songs',
        onProgress: (added, total) {
          if (mounted) {
            setState(() => _progress = AppLocalizations.of(context)!.spotifyProgress(added, total));
          }
        },
      );
      if (mounted) setState(() => _resultUrl = url.toString());
    } catch (e) {
      if (mounted) setState(() => _error = '${AppLocalizations.of(context)!.spotifyError}$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matched = _matches.where((m) => m.matched).length;
    final selected = _matches.where((m) => m.selected && m.matched).length;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.spotify)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context)!.spotifyClientId,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _clientId,
                    decoration: InputDecoration(
                      hintText: '32 character Client ID',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.save_outlined),
                        tooltip: AppLocalizations.of(context)!.spotifySaveId,
                        onPressed: _saveClientId,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final copyButton = IconButton(
                        icon: const Icon(Icons.copy, size: 18),
                        tooltip: AppLocalizations.of(context)!.spotifyCopyRedirect,
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final copied =
                              AppLocalizations.of(context)!.spotifyCopied;
                          await Clipboard.setData(const ClipboardData(
                              text: SpotifyService.redirectUri));
                          if (!mounted) return;
                          messenger
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(copied)));
                        },
                      );
                      const uriText = Text(SpotifyService.redirectUri,
                          style: TextStyle(
                              fontFamily: 'monospace', fontSize: 12));
                      // At a large text scale the label, the unbreakable
                      // URI token and the copy button outgrow the card:
                      // flow them onto stacked rows instead (same idiom
                      // as the collections sort bar).
                      if (MediaQuery.textScalerOf(context).scale(1.0) >
                          1.25) {
                        return Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(AppLocalizations.of(context)!.spotifyRedirectUriLabel),
                            uriText,
                            copyButton,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Text(AppLocalizations.of(context)!.spotifyRedirectUriLabel),
                          const Expanded(child: uriText),
                          copyButton,
                        ],
                      );
                    },
                  ),
                  Text(AppLocalizations.of(context)!.spotifyRedirectHint,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Text(AppLocalizations.of(context)!.spotifyDevHint,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final loginButton = _spotify.isLoggedIn
                          ? OutlinedButton.icon(
                              onPressed: () {
                                _spotify.logout();
                                setState(() {});
                              },
                              icon: const Icon(Icons.logout),
                              label: Text(AppLocalizations.of(context)!.spotifyLogout),
                            )
                          : FilledButton.icon(
                              onPressed: _login,
                              icon: const Icon(Icons.login),
                              label: Text(AppLocalizations.of(context)!.spotifyLogin),
                            );
                      final statusText = Text(
                        _spotify.isLoggedIn
                            ? AppLocalizations.of(context)!.spotifyLoggedIn
                            : AppLocalizations.of(context)!.spotifyNotLoggedIn,
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                      // Same large-text flow as the redirect row above:
                      // the button plus status no longer fit one row.
                      if (MediaQuery.textScalerOf(context).scale(1.0) >
                          1.25) {
                        return Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [loginButton, statusText],
                        );
                      }
                      return Row(
                        children: [
                          loginButton,
                          const SizedBox(width: 12),
                          Expanded(child: statusText),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _playlistName,
            decoration: InputDecoration(labelText: AppLocalizations.of(context)!.spotifyPlaylistName),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _matching ? null : _match,
                icon: const Icon(Icons.sync),
                label: Text(_matching ? AppLocalizations.of(context)!.spotifyMatching : AppLocalizations.of(context)!.spotifyMatch),
              ),
              OutlinedButton.icon(
                onPressed: () => _exportFile(csv: true),
                icon: const Icon(Icons.table_chart_outlined),
                label: Text(AppLocalizations.of(context)!.spotifyExportCsv),
              ),
              OutlinedButton.icon(
                onPressed: () => _exportFile(csv: false),
                icon: const Icon(Icons.data_object),
                label: Text(AppLocalizations.of(context)!.spotifyExportJson),
              ),
              FilledButton.icon(
                onPressed:
                    (_sending || !_spotify.isLoggedIn || selected == 0)
                        ? null
                        : _send,
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(_sending ? AppLocalizations.of(context)!.spotifySending : AppLocalizations.of(context)!.spotifySend),
              ),
            ],
          ),
          if (_progress.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_progress,
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!,
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (_resultUrl != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text(AppLocalizations.of(context)!.spotifySent(_resultUrl!),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: TextButton(
                  onPressed: () => launchUrl(Uri.parse(_resultUrl!),
                      mode: LaunchMode.externalApplication),
                  child: Text(AppLocalizations.of(context)!.spotifyOpen),
                ),
              ),
            ),
          if (_matches.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('$matched ${AppLocalizations.of(context)!.spotifyMatchedCount} / ${_matches.length}',
                style: Theme.of(context).textTheme.titleSmall),
            for (final match in _matches)
              CheckboxListTile(
                dense: true,
                value: match.selected,
                onChanged: match.matched
                    ? (v) => setState(() => match.selected = v ?? false)
                    : null,
                title: Text(match.song.title, maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  match.matched
                      ? '${match.title} - ${match.artist}'
                      : (match.error ?? AppLocalizations.of(context)!.spotifyLowConfidence),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
