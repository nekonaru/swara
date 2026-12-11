import 'dart:convert';

/// Decode the backup settings section defensively. Only whitelisted keys and
/// primitive values are accepted so a corrupt section cannot poison prefs.
Map<String, Object> decodeBackupSettings(dynamic raw) {
  final result = <String, Object>{};
  if (raw is! Map) return result;
  const keys = <String>{
    'equalizerPreset',
    'custom_eq_gains',
    'custom_eq_presets',
    'textScale',
    'themeMode',
    'accentColorIndex',
    'amoledBlack',
    'dynamicColor',
    'loudness_enabled',
    'crossfadeSeconds',
    'crossfadeEnabled',
    'smartShuffle',
    'fairShuffleV6',
    'playbackSpeed',
    'playbackPitch',
    'sleepScheduleEnabled',
    'sleepScheduleHour',
    'sleepScheduleMinute',
    'shuffle',
    'repeatMode',
    'language_code',
  };
  // Keys whose readers call getInt / getDouble. JSON keeps no Dart number
  // type, so a crossfade of 2.5 restored as a double would make getInt throw
  // and abort the rest of the settings load.
  const intKeys = <String>{
    'accentColorIndex',
    'crossfadeSeconds',
    'sleepScheduleHour',
    'sleepScheduleMinute',
    'repeatMode',
  };
  const doubleKeys = <String>{
    'textScale',
    'playbackSpeed',
    'playbackPitch',
  };
  for (final entry in raw.entries) {
    final key = entry.key;
    final value = entry.value;
    if (key is! String || !keys.contains(key)) continue;
    if (value is String || value is bool) {
      result[key] = value;
    } else if (value is num) {
      // A crafted backup can carry 1e999, which decodes as infinity:
      // toInt on it throws (aborting the whole settings section) and an
      // infinite double would poison the stored preference. Skip the key.
      if (!value.isFinite) continue;
      if (intKeys.contains(key)) {
        result[key] = value.toInt();
      } else if (doubleKeys.contains(key)) {
        result[key] = value.toDouble();
      } else {
        result[key] = value;
      }
    } else if (value is List && value.every((e) => e is String)) {
      // A JSON array decodes as List<dynamic>, never List<String>, so the
      // old `value is List<String>` check silently dropped the EQ curve.
      result[key] = List<String>.from(value);
    }
  }
  return result;
}

String encodeBackupSettings(Map<String, Object> settings) => jsonEncode(settings);
