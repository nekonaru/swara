import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/eq_preset.dart';
import '../models/song.dart';
import '../providers/theme_provider.dart';
import '../utils/playback_settings.dart';
import 'db_helper.dart';
import 'equalizer_service.dart';

/// Applies folder and genre EQ profiles when a song starts.
///
/// The player owns playback, not the equalizer presets, so it only fires a
/// track-started hook (see PlayerService.onTrackStarted) and this service
/// resolves the matching profile. A song without a profile gets the user's
/// global preset, so a previous song's profile never leaks into the next one.
class EqProfileService {
  EqProfileService._();
  static final EqProfileService instance = EqProfileService._();

  static const String prefsEnabledKey = 'eqProfilesEnabled';

  bool _enabled = true;
  List<EqProfile> _profiles = const <EqProfile>[];

  bool get enabled => _enabled;
  List<EqProfile> get profiles => _profiles;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(prefsEnabledKey) ?? true;
    } catch (e) {
      debugPrint('EQ profile preference load failed: $e');
    }
    await refresh();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsEnabledKey, value);
    } catch (e) {
      debugPrint('EQ profile preference save failed: $e');
    }
  }

  Future<void> refresh() async {
    try {
      _profiles = await DBHelper.instance.getAllEqProfiles();
    } catch (e) {
      debugPrint('EQ profile refresh failed: $e');
    }
  }

  Future<void> setProfile(String scope, String key, String preset) async {
    await DBHelper.instance.setEqProfile(scope, key, preset);
    await refresh();
  }

  Future<void> removeProfile(String scope, String key) async {
    await DBHelper.instance.deleteEqProfile(scope, key);
    await refresh();
  }

  /// Apply the profile matching [song], or the global preset when there is
  /// none. Never throws: the DSP is best effort by design.
  Future<void> applyForSong(Song song, ThemeProvider theme) async {
    try {
      final token = _enabled
          ? resolveEqProfile(
              _profiles,
              folder: EffectivePlaybackSettings.folderOf(song.filePath),
              genre: song.genre,
            )
          : null;
      await applyToken(token ?? theme.equalizerPreset, theme);
    } catch (e) {
      debugPrint('EQ profile apply failed: $e');
    }
  }

  /// Apply one preset token ('Flat', a factory name, 'Custom' or 'user:<id>')
  /// through the same paths the equalizer UI uses.
  Future<void> applyToken(String token, ThemeProvider theme) async {
    if (token == 'Custom') {
      await EqualizerService.instance.applyCustom(theme.customEqGains);
      return;
    }
    if (token.startsWith('user:')) {
      final id = token.substring(5);
      final index = theme.eqPresets.indexWhere((p) => p.id == id);
      if (index >= 0) {
        await EqualizerService.instance.applyCustom(
          theme.eqPresets[index].gains,
          presetToken: token,
        );
        return;
      }
      // The referenced preset was deleted: degrade to flat, never throw.
      await EqualizerService.instance.applyPreset('Flat');
      return;
    }
    await EqualizerService.instance.applyPreset(token);
  }
}
