import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../providers/language_provider.dart';
import '../services/db_helper.dart';
import '../services/badges_service.dart';
import '../utils/format.dart';
import 'wrapped_screen.dart';

/// Offline listening archive and simple insights from existing history rows.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  int _totalMs = 0;
  int _streak = 0;
  Map<int, int> _hourly = const {};
  Map<int, int> _weekday = const {};
  List<Map<String, Object?>> _days = const [];
  List<Song> _recent = const [];
  List<({String key, bool unlocked, int progress, int target})> _badges = const [];
  Map<(int, int), int> _matrix = const {};

  Future<void> _load() async {
    // Independent aggregate queries run together: sequentially this screen
    // paid the sum of eight round trips before showing anything.
    final results = await Future.wait<Object?>([
      DBHelper.instance.getTotalListeningMs(),
      DBHelper.instance.getListeningStreak(),
      DBHelper.instance.getHourlyDistribution(),
      DBHelper.instance.getWeekdayDistribution(),
      DBHelper.instance.getDailyListeningSeries(30),
      DBHelper.instance.getListeningHistoryPage(limit: 50, offset: 0),
      BadgesService.calculate(),
      DBHelper.instance.getHourWeekdayMatrix(),
    ]);
    _totalMs = results[0] as int;
    _streak = results[1] as int;
    _hourly = results[2] as Map<int, int>;
    _weekday = results[3] as Map<int, int>;
    _days = results[4] as List<Map<String, Object?>>;
    _recent = results[5] as List<Song>;
    _badges = results[6]
        as List<({String key, bool unlocked, int progress, int target})>;
    _matrix = results[7] as Map<(int, int), int>;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _exportCsv() async {
    final buffer = StringBuffer()..writeln('date,minutes');
    for (final row in _days) {
      buffer.writeln('${row['day']},${((row['ms'] as num?)?.toInt() ?? 0) ~/ 60000}');
    }
    try {
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}${Platform.pathSeparator}'
          'swara_listening_$stamp.csv');
      await file.writeAsString(buffer.toString());
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.csvFailed)));
    }
  }

  int _heatAlpha(int day, int hour) {
    final ms = _matrix[(day, hour)] ?? 0;
    if (ms <= 0) return 12;
    return (60 + (ms ~/ 60000).clamp(0, 195)).toInt();
  }

  String _periodSummary(int days) {
    var ms = 0;
    final window = _days.length > days
        ? _days.sublist(_days.length - days)
        : _days;
    for (final row in window) {
      ms += (row['ms'] as num?)?.toInt() ?? 0;
    }
    return AppLocalizations.of(context)!.minutesLabel(ms ~/ 60000);
  }

  Future<void> _exportJson() async {
    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'totalMs': _totalMs,
      'streakDays': _streak,
      'daily': [
        for (final row in _days)
          {
            'date': row['day'],
            'minutes': ((row['ms'] as num?)?.toInt() ?? 0) ~/ 60000,
          },
      ],
      'hourly': {for (final e in _hourly.entries) '${e.key}': e.value},
      'weekday': {for (final e in _weekday.entries) '${e.key}': e.value},
    };
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}'
        'swara_stats_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(jsonEncode(payload));
    if (!mounted) return;
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  String _badgeTitle(String key) => switch (key) {
        'first100' => AppLocalizations.of(context)!.badgeFirst100,
        'streak7' => AppLocalizations.of(context)!.badgeStreak7,
        'genres5' => AppLocalizations.of(context)!.badgeGenres5,
        _ => AppLocalizations.of(context)!.badgeGoal30,
      };

  @override
  Widget build(BuildContext context) {
    final activeHours = _hourly.entries.where((e) => e.value > 0).toList();
    final topHour = activeHours.isEmpty
        ? null
        : activeHours.reduce((a, b) => a.value >= b.value ? a : b);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.listeningArchive),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: AppLocalizations.of(context)!.wrappedTitle,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const WrappedScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.data_object),
            tooltip: AppLocalizations.of(context)!.exportJson,
            onPressed: _exportJson,
          ),
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: AppLocalizations.of(context)!.exportCsv,
            onPressed: _exportCsv,
          ),
        ],
      ),
      body: ListView(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context)!.insights,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(formatDurationLong(_totalMs,
                      indonesian: LanguageProvider.instance.isIndonesian)),
                  Text('${LanguageProvider.instance.isIndonesian ? 'Rentetan' : 'Streak'}: $_streak'),
                  if (topHour != null)
                    Text('${LanguageProvider.instance.isIndonesian ? 'Jam teratas' : 'Top hour'}: ${topHour.key}:00'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context)!.achievements,
                      style: Theme.of(context).textTheme.titleMedium),
                  for (final badge in _badges)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        badge.unlocked
                            ? Icons.emoji_events
                            : Icons.lock_outline,
                        color: badge.unlocked
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                      title: Text(_badgeTitle(badge.key)),
                      subtitle: Text(
                          '${badge.progress.clamp(0, badge.target)} / ${badge.target}'),
                      trailing: Text(badge.unlocked ? AppLocalizations.of(context)!.unlocked : AppLocalizations.of(context)!.locked),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context)!.weeklyReview,
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(_periodSummary(7)),
                  const SizedBox(height: 8),
                  Text(AppLocalizations.of(context)!.monthlyReview,
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(_periodSummary(30)),
                  const SizedBox(height: 12),
                  Text(AppLocalizations.of(context)!.heatmapCalendar,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 7 * 18,
                    child: GridView.count(
                      crossAxisCount: 24,
                      childAspectRatio: 1,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (var day = 1; day <= 7; day++)
                          for (var hour = 0; hour < 24; hour++)
                            Container(
                              margin: const EdgeInsets.all(1),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(
                                      alpha: _heatAlpha(day, hour) / 255,
                                    ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final row in _days)
            ListTile(
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text('${row['day']}'),
              trailing: Text(
                  '${((row['ms'] as num?)?.toInt() ?? 0) ~/ 60000} m'),
            ),
          const Divider(),
          for (final song in _recent)
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(song.title),
              subtitle: Text(song.artist),
            ),
        ],
      ),
    );
  }
}
