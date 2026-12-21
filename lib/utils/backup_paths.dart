/// One canonical identity for backup matching. MediaStore ids are unstable,
/// so paths are slash-normalized, collapsed and trimmed of trailing slashes.
///
/// Case and percent escapes are preserved: Android storage is case sensitive,
/// so two files may differ only by case, and a literal '%2F' in a file name
/// is not a directory separator. Merging those would bind one song's
/// playlists, favorites and history to another.
String normalizeBackupPath(String raw) {
  // No trim: a file name may legally end with a space, and trimming would
  // merge '/Music/a.mp3' with '/Music/a.mp3 ' into one identity.
  var value = raw.replaceAll('\\', '/');
  while (value.contains('//')) {
    value = value.replaceAll('//', '/');
  }
  while (value.length > 1 && value.endsWith('/')) {
    value = value.substring(0, value.length - 1);
  }
  return value;
}

/// Case-folded form, used only as a fallback when the exact path is missing
/// (a backup from a device that reported a different case, or one written by
/// an older build that lowercased every identity).
String foldBackupPath(String raw) => normalizeBackupPath(raw).toLowerCase();
