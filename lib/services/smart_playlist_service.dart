import 'dart:math';

import '../models/smart_rule.dart';
import '../utils/format.dart';
import 'db_helper.dart';

/// Evaluates rule-based playlists entirely from the local database. Every
/// field and operator is whitelisted and every value is bound, so user text
/// can never become SQL.
class SmartPlaylistService {
  SmartPlaylistService._();
  static final SmartPlaylistService instance = SmartPlaylistService._();
  static DateTime? _lastPlayStatsRebuild;
  static bool _playStatsRebuildInFlight = false;

  /// Built-in rules. The name is only a display default: renamed built-ins
  /// are recognized by isAuto with no rule, so their rule survives a rename.
  static const builtInSeeds = <(String name, String rule)>[
    (
      'Unplayed',
      '{"schema":1,"match":"all","criteria":[{"field":"lastPlayed","op":"isNull","value":null}],"order":"title_asc","limit":null,"salt":0}',
    ),
    (
      'Forgotten Favorites',
      '{"schema":1,"match":"all","criteria":[{"field":"favorite","op":"isTrue","value":null},{"field":"lastPlayed","op":"beforeDays","value":90}],"order":"lastPlayed_asc","limit":null,"salt":0}',
    ),
    (
      'Daily Mix',
      '{"schema":1,"match":"all","criteria":[],"order":"random_daily","limit":25,"salt":0}',
    ),
    (
      'Newly Added',
      '{"schema":1,"match":"all","criteria":[{"field":"addedAt","op":"afterDays","value":30}],"order":"added_desc","limit":100,"salt":0}',
    ),
    (
      'Most Played',
      '{"schema":1,"match":"all","criteria":[{"field":"playCount","op":"gte","value":1}],"order":"title_asc","limit":100,"salt":0}',
    ),
  ];

  static const String _textFields = 'title artist album genre';

  static String _expression(SmartField field) => switch (field) {
        SmartField.title => "lower(coalesce(s.title,''))",
        SmartField.artist => "lower(coalesce(s.artist,''))",
        SmartField.album => "lower(coalesce(s.album,''))",
        SmartField.genre => "lower(coalesce(s.genre,''))",
        SmartField.favorite => 's.isFavorite',
        SmartField.playCount =>
          '(SELECT COUNT(*) FROM listening_entries le WHERE le.songId = s.id)',
        SmartField.lastPlayed => 's.lastPlayedAt',
        SmartField.addedAt => 's.addedAt',
        SmartField.duration => 's.durationMs',
      };

  static String? _clause(SmartCriterion c, List<Object?> args) {
    final expr = _expression(c.field);
    final textOps = _textFields.split(' ').contains(c.field.name);
    if (textOps) {
      final value = c.value?.toString().toLowerCase().trim() ?? '';
      if (value.isEmpty) return null;
      switch (c.op) {
        case SmartOp.contains:
          args.add(value);
          return 'instr($expr, ?) > 0';
        case SmartOp.equals:
          args.add(value);
          return '$expr = ?';
        case SmartOp.startsWith:
          args.add(value);
          args.add(value);
          return 'substr($expr, 1, length(?)) = ?';
        case SmartOp.notContains:
          args.add(value);
          return 'instr($expr, ?) = 0';
        default:
          return null;
      }
    }
    switch (c.field) {
      case SmartField.favorite:
        return switch (c.op) {
          SmartOp.isTrue => 's.isFavorite = 1',
          SmartOp.isFalse => 's.isFavorite = 0',
          _ => null,
        };
      case SmartField.lastPlayed:
      case SmartField.addedAt:
        if (c.op == SmartOp.isNull) return '$expr IS NULL';
        if (c.op == SmartOp.isNotNull) return '$expr IS NOT NULL';
        final rawDays = c.value;
        // A crafted rule can carry 1e999, which jsonDecode reads as
        // infinity: toInt on it throws, so treat it as unparseable.
        final days = rawDays is num && rawDays.isFinite
            ? rawDays.toInt()
            : int.tryParse('$rawDays');
        if (days == null || days < 0) return null;
        args.add(days);
        if (c.op == SmartOp.beforeDays) {
          // Never-played favorites count as forgotten; unknown added dates
          // must not be treated as old.
          if (c.field == SmartField.lastPlayed) {
            return '($expr IS NULL OR julianday($expr) < '
                "julianday('now', '-' || ? || ' days'))";
          }
          return "julianday($expr) < julianday('now', '-' || ? || ' days')";
        }
        if (c.op == SmartOp.afterDays) {
          return "julianday($expr) > julianday('now', '-' || ? || ' days')";
        }
        return null;
      default:
        final rawValue = c.value;
        final value = rawValue is num && rawValue.isFinite
            ? rawValue.toInt()
            : int.tryParse('$rawValue');
        if (value == null || value < 0) return null;
        args.add(value);
        return switch (c.op) {
          SmartOp.eq => '$expr = ?',
          SmartOp.neq => '$expr != ?',
          SmartOp.gt => '$expr > ?',
          SmartOp.gte => '$expr >= ?',
          SmartOp.lt => '$expr < ?',
          SmartOp.lte => '$expr <= ?',
          _ => null,
        };
    }
  }

  /// Resolves a rule to song ids. Returns null when the rule has a criterion
  /// this build cannot evaluate (a hand-edited or imported rule): callers
  /// must then leave the playlist alone instead of wiping it.
  Future<List<int>?> evaluate(SmartRule rule) async {
    final database = await DBHelper.instance.db;
    final where = <String>[];
    final args = <Object?>[];
    for (final criterion in rule.criteria) {
      final clause = _clause(criterion, args);
      if (clause == null) return null;
      where.add(clause);
    }
    final order = switch (rule.order) {
      'title_desc' => 's.title DESC',
      'added_desc' => 's.addedAt DESC',
      'lastPlayed_asc' => 's.lastPlayedAt ASC',
      'lastPlayed_desc' => 's.lastPlayedAt DESC',
      _ => 's.title ASC',
    };
    // A total order: without the id tiebreak, equal titles can shuffle
    // between LIMIT/OFFSET pages while the songs table is being written,
    // silently skipping or duplicating rows.
    final totalOrder = '$order, s.id ASC';
    final sql = StringBuffer('SELECT s.id, s.filePath FROM songs s');
    if (where.isNotEmpty) {
      sql.write(' WHERE ${where.join(rule.match == 'any' ? ' OR ' : ' AND ')}');
    }
    sql.write(' ORDER BY $totalOrder LIMIT ? OFFSET ?');
    final excluded = await DBHelper.instance.getExcludedFolders();
    final need = rule.limit;
    final chunkSize = need == null
        ? 5000
        : (need * 4 + 50).clamp(50, 1000).toInt();
    var ids = <int>[];
    var offset = 0;
    while (true) {
      final pageArgs = <Object?>[...args, chunkSize, offset];
      final rows = await database.rawQuery(sql.toString(), pageArgs);
      for (final row in rows) {
        final path = row['filePath'] as String? ?? '';
        if (path.isEmpty || isHiddenPath(path, excluded)) continue;
        ids.add((row['id'] as num).toInt());
        if (need != null && ids.length >= need && rule.order != 'random_daily') {
          break;
        }
      }
      if (rows.length < chunkSize ||
          (need != null &&
              ids.length >= need &&
              rule.order != 'random_daily')) {
        break;
      }
      offset += chunkSize;
    }
    if (rule.limit != null &&
        rule.order != 'random_daily' &&
        ids.length > rule.limit!) {
      ids = ids.sublist(0, rule.limit!);
    }
    if (rule.order == 'random_daily') {
      final seed = DateTime.now().year * 10000 +
          DateTime.now().month * 100 +
          DateTime.now().day +
          rule.salt;
      ids = List<int>.of(ids)..shuffle(Random(seed));
      if (rule.limit != null && ids.length > rule.limit!) {
        ids = ids.sublist(0, rule.limit!);
      }
    }
    return ids;
  }

  // Every rebuild shares one chain. A full rebuild and a play-stats rebuild
  // used to interleave and could overwrite the same playlist with a stale
  // result (each evaluates, then replaces the members).
  static Future<void> _rebuildChain = Future<void>.value();

  static Future<T> _serialized<T>(Future<T> Function() op) {
    final next = _rebuildChain.then((_) => op());
    // Keep the chain alive after a failed rebuild; the caller still gets it.
    _rebuildChain = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  Future<int> rebuild(int playlistId) => _serialized(() async {
        final rows = await DBHelper.instance.getPlaylists();
        final row = rows.firstWhere(
          (p) => (p['id'] as num?)?.toInt() == playlistId,
          orElse: () => const <String, dynamic>{},
        );
        final rule = SmartRule.tryParse(row['rule'] as String?);
        if (rule == null) return 0;
        return _rebuildWithRule(playlistId, rule);
      });

  Future<int> _rebuildWithRule(int playlistId, SmartRule rule) async {
    final ids = await evaluate(rule);
    // Unsupported criterion: keep the current members rather than wiping the
    // playlist because a rule field could not be evaluated.
    if (ids == null) return 0;
    await DBHelper.instance.replacePlaylistSongs(playlistId, ids);
    return ids.length;
  }

  /// Make sure the three built-ins exist, including on a fresh database and
  /// after a user deletes one. A renamed built-in is recognized by isAuto with
  /// no rule, so its new rule survives the rename.
  Future<List<int>> ensureBuiltIns() async {
    final rows = await DBHelper.instance.getPlaylists();
    final unassigned = rows
        .where((p) =>
            (p['isAuto'] as num?) == 1 &&
            (p['rule'] as String?)?.isNotEmpty != true)
        .toList();
    final seeded = <int>[];
    var cursor = 0;
    for (final (name, ruleText) in builtInSeeds) {
      final exact = rows.where((p) => (p['rule'] as String?) == ruleText);
      if (exact.isNotEmpty) continue;
      final named = rows
          .where((p) => (p['name'] as String?) == name)
          .toList();
      if (named.isNotEmpty) {
        final namedRow = named.first;
        // Only repair an auto playlist. A manual playlist that happens to
        // share the name must keep its curated members.
        if ((namedRow['isAuto'] as num?) == 1 &&
            (namedRow['rule'] as String?)?.isNotEmpty != true) {
          final id = (namedRow['id'] as num).toInt();
          await DBHelper.instance.setPlaylistRule(id, ruleText);
          seeded.add(id);
        }
        continue;
      }
      if (cursor < unassigned.length) {
        final id = (unassigned[cursor]['id'] as num).toInt();
        await DBHelper.instance.setPlaylistRule(id, ruleText);
        seeded.add(id);
        cursor++;
      } else {
        final id = await DBHelper.instance.createPlaylist(name,
            isAuto: true, rule: ruleText);
        seeded.add(id);
      }
    }
    return seeded;
  }

  Future<void> rebuildAll({bool playStatsOnly = false}) =>
      _serialized(() => _rebuildAllInner(playStatsOnly: playStatsOnly));

  Future<void> _rebuildAllInner({required bool playStatsOnly}) async {
    if (playStatsOnly) {
      if (_playStatsRebuildInFlight) return;
      final last = _lastPlayStatsRebuild;
      if (last != null &&
          DateTime.now().difference(last) < const Duration(minutes: 2)) {
        return;
      }
      _playStatsRebuildInFlight = true;
    }
    try {
      final seeded = playStatsOnly
          ? const <int>[]
          : await ensureBuiltIns();
      final rows = await DBHelper.instance.getPlaylists();
      for (final row in rows) {
        final id = (row['id'] as num?)?.toInt();
        final rule = SmartRule.tryParse(row['rule'] as String?);
        if (id == null || rule == null) continue;
        if (playStatsOnly && !rule.needsPlayStats && !seeded.contains(id)) {
          continue;
        }
        await _rebuildWithRule(id, rule);
      }
      if (playStatsOnly) _lastPlayStatsRebuild = DateTime.now();
    } finally {
      if (playStatsOnly) _playStatsRebuildInFlight = false;
    }
  }

  Future<void> setRule(int playlistId, SmartRule? rule) async {
    await DBHelper.instance.setPlaylistRule(
        playlistId, rule?.serialize());
    await rebuild(playlistId);
  }
}
