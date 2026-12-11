import '../models/song.dart';

/// One song's cleaned tags. [changed] compares against the stored song so the
/// preview only lists rows that would really be updated.
class OrganizeEntry {
  final Song song;
  final String title;
  final String artist;
  final String album;

  const OrganizeEntry({
    required this.song,
    required this.title,
    required this.artist,
    required this.album,
  });

  bool get changed =>
      title != song.title || artist != song.artist || album != song.album;
}

/// Leading track number: "01 - ", "01. ", "1) ", "02_".
final RegExp _trackPrefix = RegExp(r'^\s*\d{1,3}\s*[-._)]\s+');

/// A leftover audio extension in a title, from a badly imported filename.
final RegExp _audioExtension = RegExp(
  r'\.(mp3|m4a|flac|ogg|opus|wav|aac|wma)$',
  caseSensitive: false,
);

/// Folder names that say nothing about the artist, so they are never used
/// as a fallback tag.
const Set<String> _genericFolders = {
  'music',
  'audio',
  'songs',
  'download',
  'downloads',
  'recordings',
  'media',
  'sound',
  'storage',
  'external_sd',
  '0',
};

/// Trim and collapse inner whitespace. The most common tag damage by far.
String cleanTagText(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Title cleanup: whitespace, a leading track number and a leftover audio
/// extension. An empty result keeps the original title.
String cleanSongTitle(String title) {
  var cleaned = cleanTagText(title);
  cleaned = cleaned.replaceFirst(_trackPrefix, '');
  cleaned = cleaned.replaceFirst(_audioExtension, '');
  cleaned = cleanTagText(cleaned);
  return cleaned.isEmpty ? title : cleaned;
}

/// Parent folder name when it is meaningful, else null.
String? meaningfulFolderName(String filePath) {
  final normalized = filePath.replaceAll('\\', '/');
  final idx = normalized.lastIndexOf('/');
  if (idx <= 0) return null;
  final parent = normalized.substring(0, idx);
  final name = parent.substring(parent.lastIndexOf('/') + 1);
  final lowered = name.toLowerCase();
  if (name.isEmpty || _genericFolders.contains(lowered)) return null;
  return name;
}

/// One song's organize result. Only conservative, reversible-in-spirit fixes
/// are applied: whitespace, track numbers, extensions, and Unknown tags
/// replaced by the folder name.
OrganizeEntry organizeSong(Song song) {
  final folder = meaningfulFolderName(song.filePath);
  final title = cleanSongTitle(song.title);
  var artist = cleanTagText(song.artist);
  var album = cleanTagText(song.album);
  if (artist.isEmpty || artist == 'Unknown Artist') artist = folder ?? artist;
  if (album.isEmpty || album == 'Unknown Album') album = folder ?? album;
  return OrganizeEntry(
      song: song, title: title, artist: artist, album: album);
}

/// Every song that would change, in library order.
List<OrganizeEntry> buildOrganizePlan(List<Song> songs) {
  final plan = <OrganizeEntry>[];
  for (final song in songs) {
    final entry = organizeSong(song);
    if (entry.changed) plan.add(entry);
  }
  return plan;
}
