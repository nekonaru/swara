import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../providers/language_provider.dart';
import '../models/wrapped_summary.dart';
import '../services/db_helper.dart';
import '../utils/format.dart';

/// Swara Wrapped: a yearly recap built from the listening history.
///
/// Everything is computed locally from rows the app already stores, so the
/// screen works offline and adds no table of its own.
class WrappedScreen extends StatefulWidget {
  const WrappedScreen({super.key});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

/// Year chips for the recap picker: the stored years plus [currentYear],
/// deduplicated and sorted newest first. [stored] already comes newest first
/// from the database, so appending the current year blindly would put it at
/// the end whenever it has no plays yet.
List<int> recapYearChips(List<int> stored, int currentYear) {
  final all = <int>{...stored, currentYear}.toList();
  all.sort((a, b) => b.compareTo(a));
  return all;
}

class _WrappedScreenState extends State<WrappedScreen> {
  List<int> _years = const [];
  int _selected = DateTime.now().year;
  WrappedSummary? _summary;

  @override
  void initState() {
    super.initState();
    _loadYears();
  }

  Future<void> _loadYears() async {
    final years = await DBHelper.instance.getListeningYears();
    final now = DateTime.now().year;
    // getListeningYears is newest first. Always offer the current year as a
    // chip, but open on the newest year that actually has plays: in January
    // the current year is empty while last year's recap is the interesting one.
    final all = recapYearChips(years, now);
    if (!mounted) return;
    setState(() {
      _years = all;
      _selected = years.isNotEmpty ? years.first : now;
    });
    await _loadSummary();
  }

  Future<void> _loadSummary() async {
    final year = _selected;
    final summary = await DBHelper.instance.getWrappedSummary(year);
    // A slower year must not overwrite a newer selection.
    if (!mounted || year != _selected) return;
    setState(() => _summary = summary);
  }

  void _select(int year) {
    if (year == _selected) return;
    setState(() {
      _selected = year;
      _summary = null;
    });
    _loadSummary();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.wrappedTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final year in _years)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$year'),
                      selected: year == _selected,
                      onSelected: (_) => _select(year),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (summary == null)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (summary.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(Icons.auto_awesome,
                      size: 48, color: theme.colorScheme.outline),
                  const SizedBox(height: 12),
                  Text(AppLocalizations.of(context)!.wrappedEmpty, textAlign: TextAlign.center),
                ],
              ),
            )
          else ...[
            _hero(theme, summary),
            const SizedBox(height: 12),
            _topCard(theme, AppLocalizations.of(context)!.wrappedTopSongs, Icons.music_note,
                summary.topSongs),
            _topCard(theme, AppLocalizations.of(context)!.wrappedTopArtists, Icons.person_outline,
                summary.topArtists),
            _topCard(theme, AppLocalizations.of(context)!.wrappedTopGenres, Icons.category_outlined,
                summary.topGenres),
            if (summary.busiestDay != null || summary.topHour != null)
              Card(
                child: Column(
                  children: [
                    if (summary.busiestDay != null)
                      ListTile(
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: Text(AppLocalizations.of(context)!.wrappedBusiestDay),
                        subtitle: Text(summary.busiestDay!),
                        trailing: Text(formatDurationLong(
                            summary.busiestDayMs,
                            indonesian: LanguageProvider.instance.isIndonesian)),
                      ),
                    if (summary.topHour != null)
                      ListTile(
                        leading: const Icon(Icons.schedule_outlined),
                        title: Text(AppLocalizations.of(context)!.wrappedTopHour),
                        trailing: Text(
                            '${summary.topHour!.toString().padLeft(2, '0')}:00'),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _hero(ThemeData theme, WrappedSummary summary) {
    final cs = theme.colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primaryContainer,
            cs.surfaceContainerHigh,
          ],
        ),
      ),
      child: Stack(
        children: [
          // Decorative rings: a soft echo of the brand mark behind the
          // numbers, painted from the scheme so every accent works.
          Positioned(
            right: -46,
            top: -46,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: cs.primary.withValues(alpha: 0.14), width: 26),
              ),
            ),
          ),
          Positioned(
            right: 26,
            bottom: -54,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.primary.withValues(alpha: 0.07),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${summary.year}',
                    style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800, letterSpacing: -0.8)),
                const SizedBox(height: 6),
                Text(
                  formatDurationLong(summary.totalMs,
                      indonesian: LanguageProvider.instance.isIndonesian),
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _heroPill(cs, Icons.music_note,
                        AppLocalizations.of(context)!.wrappedSongs(summary.uniqueSongs)),
                    _heroPill(cs, Icons.repeat,
                        AppLocalizations.of(context)!.wrappedEntries(summary.entries)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroPill(ColorScheme cs, IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cs.surface.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: cs.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(text,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _topCard(ThemeData theme, String title, IconData icon,
      List<({String label, int ms})> rows) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final max = rows.first.ms <= 0 ? 1 : rows.first.ms;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 6),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text('${i + 1}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rows[i].label,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          LinearProgressIndicator(
                            value: (rows[i].ms / max).clamp(0.0, 1.0),
                            minHeight: 3,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(formatDurationLong(rows[i].ms, indonesian: LanguageProvider.instance.isIndonesian),
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
