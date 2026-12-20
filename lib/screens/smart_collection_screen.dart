import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../l10n/v8_strings.dart';
import '../models/smart_rule.dart';
import '../models/song.dart';
import '../services/db_helper.dart';
import '../services/player_service.dart';
import '../services/smart_playlist_service.dart';

/// Shows the songs a saved smart collection matches right now.
///
/// Unlike a smart playlist, nothing is persisted: the rule is evaluated on
/// open, so the list is always current.
class SmartCollectionScreen extends StatefulWidget {
  final String name;
  final SmartRule rule;

  const SmartCollectionScreen(
      {super.key, required this.name, required this.rule});

  @override
  State<SmartCollectionScreen> createState() => _SmartCollectionScreenState();
}

class _SmartCollectionScreenState extends State<SmartCollectionScreen> {
  List<Song>? _songs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ids = await SmartPlaylistService.instance.evaluate(widget.rule);
      List<Song> songs = const [];
      if (ids != null && ids.isNotEmpty) {
        final rows = await DBHelper.instance.getSongsByIds(ids);
        // getSongsByIds does not promise the input order, but the collection
        // order (title, date, shuffle) is the whole point, so restore it.
        final byId = {for (final song in rows) song.id: song};
        songs = [
          for (final id in ids)
            if (byId[id] != null) byId[id]!,
        ];
      }
      if (!mounted) return;
      setState(() => _songs = songs);
    } catch (e) {
      // A DB failure must not leave the spinner forever with no message.
      debugPrint('Smart collection load failed: $e');
      if (!mounted) return;
      setState(() => _songs = const []);
    }
  }

  Future<void> _play(int index) async {
    final songs = _songs;
    if (songs == null || songs.isEmpty) return;
    await PlayerService.instance.setQueueAndPlay(songs, index);
  }

  @override
  Widget build(BuildContext context) {
    final songs = _songs;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.play_arrow),
            tooltip: AppLocalizations.of(context)!.playlistPlay,
            onPressed:
                songs == null || songs.isEmpty ? null : () => _play(0),
          ),
        ],
      ),
      body: songs == null
          ? const Center(child: CircularProgressIndicator())
          : songs.isEmpty
              ? Center(child: Text(V8.smartCollectionEmpty))
              : ListView.builder(
                  itemCount: songs.length,
                  itemBuilder: (context, i) {
                    final song = songs[i];
                    return ListTile(
                      leading: const Icon(Icons.music_note),
                      title: Text(song.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(song.artist,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _play(i),
                    );
                  },
                ),
    );
  }
}
