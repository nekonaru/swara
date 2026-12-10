import 'dart:convert';

/// A user-named 5-band EQ curve, persisted as JSON by ThemeProvider.
class EqPreset {
  final String id;
  final String name;
  final List<double> gains;

  const EqPreset({
    required this.id,
    required this.name,
    required this.gains,
  });

  static const int bandCount = 5;
  static const double minGain = -6;
  static const double maxGain = 6;

  static List<double> clampGains(List<dynamic> raw) => List<double>.generate(
        bandCount,
        (i) {
          final value = i < raw.length ? raw[i] : null;
          final number = value is num ? value.toDouble() : 0.0;
          if (!number.isFinite) return 0;
          return number.clamp(minGain, maxGain).toDouble();
        },
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gains': gains,
      };

  static EqPreset? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'] is String ? raw['id'] as String : '';
    final name = raw['name'] is String ? raw['name'] as String : '';
    if (id.isEmpty || name.isEmpty) return null;
    final gainsRaw = raw['gains'];
    if (gainsRaw is! List) return null;
    return EqPreset(id: id, name: name, gains: clampGains(gainsRaw));
  }
}

/// Decode a stored preset list defensively: malformed JSON or bad rows are
/// dropped instead of crashing startup.
List<EqPreset> decodeEqPresets(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const <EqPreset>[];
    return decoded
        .map((e) => EqPreset.fromJson(e))
        .whereType<EqPreset>()
        .toList();
  } catch (_) {
    return const <EqPreset>[];
  }
}

String encodeEqPresets(List<EqPreset> presets) => jsonEncode(
      presets.map((p) => p.toJson()).toList(),
    );

/// One equalizer profile bound to a folder or a genre. It stores a preset
/// token (factory name, 'Custom' or 'user:<id>') that is re-applied whenever a
/// matching song starts playing.
class EqProfile {
  final String scope; // 'folder' or 'genre'
  final String key;
  final String preset;

  const EqProfile({
    required this.scope,
    required this.key,
    required this.preset,
  });

  static const String scopeFolder = 'folder';
  static const String scopeGenre = 'genre';

  Map<String, dynamic> toMap() => {
        'scope': scope,
        'profileKey': key,
        'preset': preset,
      };

  /// Defensive decode: unknown scopes and blank values are dropped so a
  /// corrupt row can never apply an empty preset.
  static EqProfile? fromMap(Map<String, dynamic> raw) {
    final scope = raw['scope'];
    final key = raw['profileKey'];
    final preset = raw['preset'];
    if (scope is! String || key is! String || preset is! String) return null;
    if (scope != scopeFolder && scope != scopeGenre) return null;
    if (key.isEmpty || preset.isEmpty) return null;
    return EqProfile(scope: scope, key: key, preset: preset);
  }
}

/// Preset token for [folder] (which wins) or [genre], or null when neither
/// has a profile. Pure so the precedence is unit testable.
String? resolveEqProfile(
  List<EqProfile> profiles, {
  required String folder,
  String? genre,
}) {
  String? genrePreset;
  for (final profile in profiles) {
    if (profile.scope == EqProfile.scopeFolder && profile.key == folder) {
      return profile.preset;
    }
    if (genre != null &&
        profile.scope == EqProfile.scopeGenre &&
        profile.key == genre) {
      genrePreset = profile.preset;
    }
  }
  return genrePreset;
}
