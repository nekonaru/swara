/// The value shape each restored setting must have, matching the typed
/// getter its owner reads it with. A key that is merely whitelisted but
/// carries the wrong type would poison prefs: SharedPreferences stores it by
/// runtime type and the next `getBool`/`getInt`/`getDouble` cast throws,
/// aborting the rest of that settings load on every launch.
enum _SettingKind { text, flag, count, measure, textList }

const Map<String, _SettingKind> _kinds = <String, _SettingKind>{
  'equalizerPreset': _SettingKind.text,
  'custom_eq_gains': _SettingKind.textList,
  'custom_eq_presets': _SettingKind.text,
  'textScale': _SettingKind.measure,
  'themeMode': _SettingKind.text,
  'accentColorIndex': _SettingKind.count,
  'amoledBlack': _SettingKind.flag,
  'dynamicColor': _SettingKind.flag,
  'loudness_enabled': _SettingKind.flag,
  'crossfadeSeconds': _SettingKind.count,
  'crossfadeEnabled': _SettingKind.flag,
  'smartShuffle': _SettingKind.flag,
  'fairShuffleV6': _SettingKind.flag,
  'playbackSpeed': _SettingKind.measure,
  'playbackPitch': _SettingKind.measure,
  'sleepScheduleEnabled': _SettingKind.flag,
  'sleepScheduleHour': _SettingKind.count,
  'sleepScheduleMinute': _SettingKind.count,
  'shuffle': _SettingKind.flag,
  'repeatMode': _SettingKind.count,
  'language_code': _SettingKind.text,
  'skipSilence': _SettingKind.flag,
  'rememberSongPosition': _SettingKind.flag,
  'listening_goal_minutes_v5': _SettingKind.count,
  'library_tab_config_v2': _SettingKind.textList,
};

/// Decode the backup settings section defensively. Only whitelisted keys with
/// a value of the type their reader expects are accepted, so a corrupt
/// section cannot poison prefs.
Map<String, Object> decodeBackupSettings(dynamic raw) {
  final result = <String, Object>{};
  if (raw is! Map) return result;
  for (final entry in raw.entries) {
    final key = entry.key;
    final value = entry.value;
    if (key is! String) continue;
    final kind = _kinds[key];
    if (kind == null) continue;
    switch (kind) {
      case _SettingKind.text:
        if (value is String) result[key] = value;
      case _SettingKind.flag:
        if (value is bool) result[key] = value;
      case _SettingKind.count:
        // A crafted backup can carry 1e999, which decodes as infinity:
        // toInt on it throws (aborting the whole settings section) and an
        // infinite number would poison the stored preference. Skip the key.
        if (value is num && value.isFinite) result[key] = value.toInt();
      case _SettingKind.measure:
        // JSON keeps no Dart number type, so a crossfade of 2.5 restored as
        // a double would make getInt throw; normalize to double here.
        if (value is num && value.isFinite) result[key] = value.toDouble();
      case _SettingKind.textList:
        // A JSON array decodes as List<dynamic>, never List<String>, so the
        // old `value is List<String>` check silently dropped the EQ curve.
        if (value is List && value.every((e) => e is String)) {
          result[key] = List<String>.from(value);
        }
    }
  }
  return result;
}
