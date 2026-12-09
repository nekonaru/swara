import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_effects_service.dart';

/// Native tone effects on top of the equalizer: bass boost, virtualizer and
/// reverb. Values are persisted and re-applied to every new audio session, so
/// they survive track changes and restarts. Every effect is optional: a device
/// that cannot create one just reports it as unsupported.
class AudioEnhancementsService {
  AudioEnhancementsService._();
  static final AudioEnhancementsService instance = AudioEnhancementsService._();

  static const String _bassKey = 'tone_bass_v10';
  static const String _virtualizerKey = 'tone_virtualizer_v10';
  static const String _reverbKey = 'tone_reverb_v10';

  final AudioEffectsService _native = AudioEffectsService.instance;
  int? _sessionId;
  bool _bassSupported = false;
  bool _virtualizerSupported = false;
  bool _reverbSupported = false;

  // Persisted levels, 0..1, and the reverb preset index.
  double bass = 0;
  double virtualizer = 0;
  int reverbPreset = 0;

  bool get bassSupported => _bassSupported;
  bool get virtualizerSupported => _virtualizerSupported;
  bool get reverbSupported => _reverbSupported;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      bass = (prefs.getDouble(_bassKey) ?? 0).clamp(0.0, 1.0);
      virtualizer = (prefs.getDouble(_virtualizerKey) ?? 0).clamp(0.0, 1.0);
      reverbPreset = (prefs.getInt(_reverbKey) ?? 0).clamp(0, 6);
    } catch (e) {
      debugPrint('Audio enhancements load failed: $e');
    }
  }

  /// Attach every effect to [player]'s session and re-apply the saved values.
  Future<void> attach(AudioPlayer player) async {
    final sessionId = player.androidAudioSessionId;
    if (sessionId == null || sessionId <= 0) return;
    if (_sessionId == sessionId) return;
    await release();
    _sessionId = sessionId;
    try {
      _bassSupported = await _native.attachBassBoost(sessionId);
      if (_bassSupported) {
        await _native.setBassBoostStrength((bass * 1000).round());
      }
      _virtualizerSupported = await _native.attachVirtualizer(sessionId);
      if (_virtualizerSupported) {
        await _native.setVirtualizerStrength((virtualizer * 1000).round());
      }
      _reverbSupported = await _native.attachReverb(sessionId);
      if (_reverbSupported) {
        await _native.setReverbPreset(reverbPreset);
      }
    } catch (e) {
      debugPrint('Audio enhancements attach failed: $e');
    }
  }

  Future<void> release() async {
    _sessionId = null;
    _bassSupported = false;
    _virtualizerSupported = false;
    _reverbSupported = false;
    try {
      await _native.releaseBassBoost();
      await _native.releaseVirtualizer();
      await _native.releaseReverb();
    } catch (e) {
      debugPrint('Audio enhancements release failed: $e');
    }
  }

  Future<void> setBass(double value) async {
    bass = value.clamp(0.0, 1.0);
    if (_bassSupported) {
      await _native.setBassBoostStrength((bass * 1000).round());
    }
    await _persist(_bassKey, bass);
  }

  Future<void> setVirtualizer(double value) async {
    virtualizer = value.clamp(0.0, 1.0);
    if (_virtualizerSupported) {
      await _native.setVirtualizerStrength((virtualizer * 1000).round());
    }
    await _persist(_virtualizerKey, virtualizer);
  }

  Future<void> setReverbPreset(int preset) async {
    reverbPreset = preset.clamp(0, 6);
    if (_reverbSupported) {
      await _native.setReverbPreset(reverbPreset);
    }
    await _persist(_reverbKey, reverbPreset);
  }

  Future<void> _persist(String key, Object value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value is double) {
        await prefs.setDouble(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      }
    } catch (e) {
      debugPrint('Audio enhancements save failed: $e');
    }
  }
}
