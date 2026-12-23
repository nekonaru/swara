
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/gen/app_localizations.dart';
import '../models/song.dart';
import '../providers/library_provider.dart';
import '../services/backup_service.dart';
import '../services/db_helper.dart';
import '../services/extra_features_service.dart';
import '../services/m3u_service.dart';
import '../services/player_service.dart';
import '../utils/backup_crypto.dart';
import '../widgets/swara_empty_state.dart';
import 'label_manager_screen.dart';
import 'v8_tools_screen.dart';
import 'insights_screen.dart';

/// Extra tools introduced in v5. All offline, all user confirmed.
String _dayLabel(AppLocalizations l, int d) => switch (d) {
      1 => l.dashboardDayMon,
      2 => l.dashboardDayTue,
      3 => l.dashboardDayWed,
      4 => l.dashboardDayThu,
      5 => l.dashboardDayFri,
      6 => l.dashboardDaySat,
      7 => l.dashboardDaySun,
      _ => '',
    };

class V5ExtrasScreen extends StatefulWidget {
  const V5ExtrasScreen({super.key});

  @override
  State<V5ExtrasScreen> createState() => _V5ExtrasScreenState();
}

class _V5ExtrasScreenState extends State<V5ExtrasScreen> {
  List<Map<String, Object?>> _trash = const [];
  List<String> _searchHistory = const [];
  int _goalMinutes = 0;
  int _todayMinutes = 0;
  Map<int, int> _hourly = const {};
  Map<int, int> _weekday = const {};
  int _queueRows = 5;
  bool _compact = false;
  String? _volumeFilter;
  List<(String, int)> _folderRows = const [];
  List<(int, String)> _presets = const [];
  String _appIcon = 'default';
  String _tileAction = 'toggle';
  List<int> _widgetIds = const [];
  Map<int, (int length, bool compact)> _widgetConfigs = const {};
  // Live drag value per widget id, so the thumb follows the finger without
  // a platform rebind on every tick.
  final Map<int, int> _draftWidgetLengths = <int, int>{};
  bool _busy = false;

  Future<void> _load() async {
    if (!mounted) return;
    final lib = context.read<LibraryProvider>();
    final now = DateTime.now();
    // Every read below is independent (DB, prefs, platform settings), so
    // start them together and collect the results instead of paying the sum
    // of a dozen round trips one after another, like InsightsScreen does.
    final trashF = DBHelper.instance.getTrashEntries();
    final historyF = SearchHistoryService.recent();
    final goalF = ListeningGoalService.targetMinutes();
    final queueRowsF = WidgetSettingsService.queueLength();
    final compactF = WidgetSettingsService.compact();
    final todayF = DBHelper.instance.getListeningMsSince(
        DateTime(now.year, now.month, now.day).toIso8601String());
    final hourlyF = DBHelper.instance.getHourlyDistribution();
    final weekdayF = DBHelper.instance.getWeekdayDistribution();
    final presetsF = DBHelper.instance.getQueuePresets();
    final compactStyleF = NotificationStyleService.compact();
    final appIconF = AppIconPreference.load();
    final prefsF = SharedPreferences.getInstance();
    await Future.wait<Object?>([
      trashF, historyF, goalF, queueRowsF, compactF, todayF, hourlyF,
      weekdayF, presetsF, compactStyleF, appIconF, prefsF,
    ]);
    _trash = await trashF;
    _searchHistory = await historyF;
    _goalMinutes = await goalF;
    _queueRows = await queueRowsF;
    _compact = await compactF;
    _volumeFilter = lib.volumeFilter;
    _todayMinutes = (await todayF) ~/ 60000;
    _hourly = await hourlyF;
    _weekday = await weekdayF;
    _folderRows = _rowsForFolders(lib.songs);
    _presets = await presetsF;
    NotificationStyleService.compactSync = await compactStyleF;
    _appIcon = await appIconF;
    _tileAction = (await prefsF).getString('quick_tile_action_v8') ?? 'toggle';
    try {
      const channel = MethodChannel('swara/widget');
      final ids = await channel.invokeMethod<List<dynamic>>('getWidgetIds');
      _widgetIds = (ids ?? const []).map((e) => (e as num).toInt()).toList();
      // One message per widget is unavoidable (the native side reads one id
      // at a time), but the calls do not depend on each other, so they are
      // issued together instead of awaiting each response in turn.
      final raws = await Future.wait(
        _widgetIds.map((id) => channel
            .invokeMethod<Map<dynamic, dynamic>>('getWidgetConfig', {'id': id})),
      );
      final configs = <int, (int, bool)>{};
      for (var i = 0; i < _widgetIds.length; i++) {
        final raw = raws[i];
        if (raw != null) {
          configs[_widgetIds[i]] = (
            (raw['length'] as num?)?.toInt() ?? 5,
            raw['compact'] as bool? ?? false,
          );
        }
      }
      _widgetConfigs = configs;
    } catch (e) {
      // Best effort: a missing widget channel just leaves the defaults.
      debugPrint('Widget config load failed: $e');
    }
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _load().catchError((Object _) {});
  }

  Future<void> _confirm(String title, String message, Future<void> Function() action) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('Confirmed action failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l.dataFailedGeneric)));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  Future<void> _saveQueuePreset() async {
    final ids = [for (final song in PlayerService.instance.queue) song.id];
    if (ids.isEmpty) return;
    final controller = TextEditingController();
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.saveQueuePreset),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: AppLocalizations.of(context)!.presetName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.save),
          ),
        ],
      ),
    );
    if (ok != true || controller.text.trim().isEmpty) {
      controller.dispose();
      return;
    }
    final name = controller.text.trim();
    controller.dispose();
    await DBHelper.instance.saveQueuePreset(name, ids);
    await _load();
  }

  Future<void> _loadQueuePreset(int id) async {
    final ids = await DBHelper.instance.loadQueuePreset(id);
    if (ids.isEmpty) return;
    final songs = await DBHelper.instance.getSongsByIds(ids);
    if (songs.isEmpty || !mounted) return;
    await PlayerService.instance.setQueueAndPlay(songs, 0);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final lib = context.read<LibraryProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.moreTools)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(AppLocalizations.of(context)!.trash, [
            if (_trash.isEmpty)
              SwaraEmptyState(
                icon: Icons.delete_outline,
                title: AppLocalizations.of(context)!.trashEmpty,
              ),
            for (final entry in _trash)
              ListTile(
                title: Text((entry['title'] as String?)?.isEmpty == true
                    ? (entry['path'] as String? ?? '')
                    : entry['title'] as String),
                subtitle: Text(entry['deletedAt'] as String? ?? ''),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.restore_outlined),
                      tooltip: AppLocalizations.of(context)!.restore,
                      onPressed: _busy
                          ? null
                          : () => _confirm(
                                AppLocalizations.of(context)!.restore,
                                AppLocalizations.of(context)!.restoreConfirm(entry['title'] as String? ?? ''),
                                () async {
                                  await lib.restoreFromTrash(
                                      entry['songId'] as int);
                                },
                              ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_forever_outlined),
                      tooltip: AppLocalizations.of(context)!.removeForever,
                      onPressed: _busy
                          ? null
                          : () => _confirm(
                                AppLocalizations.of(context)!.removeForever,
                                AppLocalizations.of(context)!.permanentConfirm(
                                    entry['title'] as String? ?? ''),
                                () => DBHelper.instance.deleteTrashEntry(
                                    entry['songId'] as int),
                              ),
                    ),
                  ],
                ),
              ),
            if (_trash.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: Text(AppLocalizations.of(context)!.clearTrash),
                onTap: _busy
                    ? null
                    : () => _confirm(AppLocalizations.of(context)!.clearTrash, AppLocalizations.of(context)!.clearTrashConfirm,
                        () => DBHelper.instance.clearTrash()),
              ),
          ]),
          _section(AppLocalizations.of(context)!.listeningArchive, [
            ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: Text(AppLocalizations.of(context)!.listeningArchive),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InsightsScreen()),
              ),
            ),
          ]),
          _section(AppLocalizations.of(context)!.queuePresets, [
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: Text(AppLocalizations.of(context)!.saveQueuePreset),
              onTap: _saveQueuePreset,
            ),
            for (final preset in _presets)
              ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(preset.$2),
                onTap: () => _loadQueuePreset(preset.$1),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: AppLocalizations.of(context)!.delete,
                  onPressed: () async {
                    await DBHelper.instance.deleteQueuePreset(preset.$1);
                    await _load();
                  },
                ),
              ),
            if (_presets.isEmpty) SwaraEmptyState(icon: Icons.queue_music, title: AppLocalizations.of(context)!.noPresets),
          ]),
          _section(AppLocalizations.of(context)!.batchRename, [
            ListTile(
              leading: const Icon(Icons.construction),
              title: Text(AppLocalizations.of(context)!.batchRename),
              subtitle: Text(AppLocalizations.of(context)!.toolsRenameSubtitle),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const V8ToolsScreen()),
              ),
            ),
          ]),
          _section(AppLocalizations.of(context)!.appIcon, [
            Wrap(
              spacing: 8,
              children: [
                for (final option in [
                  ('default', AppLocalizations.of(context)!.iconDefault),
                  ('wave', AppLocalizations.of(context)!.iconWave),
                  ('note', AppLocalizations.of(context)!.iconNote),
                ])
                  FilterChip(
                    label: Text(option.$2),
                    selected: _appIcon == option.$1,
                    onSelected: (_) async {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await const MethodChannel('swara/app_icon')
                            .invokeMethod<void>('setIcon',
                                {'key': option.$1});
                        await AppIconPreference.save(option.$1);
                        if (!mounted) return;
                        setState(() => _appIcon = option.$1);
                      } catch (e) {
                        debugPrint('App icon change failed: $e');
                        if (!mounted) return;
                        messenger
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(
                              content: Text(l.dataFailedGeneric)));
                      }
                    },
                  ),
              ],
            ),
          ]),
          _section(AppLocalizations.of(context)!.widgetInstance, [
            for (final id in _widgetIds)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context)!.widgetInstanceLabel(id)),
                  Slider(
                    // The platform call runs on release, not on every drag
                    // tick: each tick used to rebind the widget twice.
                    value: (_draftWidgetLengths[id] ??
                            _widgetConfigs[id]?.$1 ??
                            5)
                        .toDouble(),
                    min: 3,
                    max: 8,
                    divisions: 5,
                    label: '${_draftWidgetLengths[id] ?? _widgetConfigs[id]?.$1 ?? 5}',
                    onChanged: (v) =>
                        setState(() => _draftWidgetLengths[id] = v.round()),
                    onChangeEnd: (v) async {
                      final length = v.round();
                      final compact = _widgetConfigs[id]?.$2 ?? false;
                      await const MethodChannel('swara/widget')
                          .invokeMethod<void>('setWidgetConfig', {
                        'id': id,
                        'length': length,
                        'compact': compact,
                      });
                      if (!mounted) return;
                      setState(() {
                        _widgetConfigs[id] = (length, compact);
                        _draftWidgetLengths.remove(id);
                      });
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    title: Text(AppLocalizations.of(context)!.compact),
                    value: _widgetConfigs[id]?.$2 ?? false,
                    onChanged: (v) async {
                      final length = _widgetConfigs[id]?.$1 ?? 5;
                      await const MethodChannel('swara/widget')
                          .invokeMethod<void>('setWidgetConfig', {
                        'id': id,
                        'length': length,
                        'compact': v,
                      });
                      if (!mounted) return;
                      setState(() => _widgetConfigs[id] = (length, v));
                    },
                  ),
                ],
              ),
            if (_widgetIds.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(AppLocalizations.of(context)!.notFound),
              ),
          ]),
          _section(AppLocalizations.of(context)!.quickTileActions, [
            Wrap(
              spacing: 8,
              children: [
                for (final option in [
                  ('toggle', 'Play / pause'),
                  ('next', 'Next'),
                  ('prev', 'Previous'),
                  ('queue', AppLocalizations.of(context)!.sessionHistory),
                ])
                  FilterChip(
                    label: Text(option.$2),
                    selected: _tileAction == option.$1,
                    onSelected: (_) async {
                      await (await SharedPreferences.getInstance())
                          .setString('quick_tile_action_v8', option.$1);
                      if (!mounted) return;
                      setState(() => _tileAction = option.$1);
                    },
                  ),
              ],
            ),
          ]),
          _section(AppLocalizations.of(context)!.notificationStyle, [
            SwitchListTile(
              title: Text(AppLocalizations.of(context)!.compact),
              value: NotificationStyleService.compactSync,
              onChanged: (v) async {
                setState(() {});
                await NotificationStyleService.setCompact(v);
                PlayerService.instance.rebroadcastState();
              },
            ),
          ]),
          _section(AppLocalizations.of(context)!.manageLabels, [
            ListTile(
              leading: const Icon(Icons.label_outline),
              title: Text(AppLocalizations.of(context)!.manageLabels),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LabelManagerScreen()),
              ),
            ),
          ]),
          _section(AppLocalizations.of(context)!.verifyBackup, [
            ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: Text(AppLocalizations.of(context)!.verifyBackup),
              onTap: _busy ? null : _verifyBackup,
            ),
          ]),
          _section(AppLocalizations.of(context)!.storageReport, [
            for (final folder in _folderRows)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.$1),
                trailing: Text('${folder.$2}'),
              ),
          ]),
          _section(AppLocalizations.of(context)!.goal, [
            ListTile(
              title: Text(AppLocalizations.of(context)!.minutesToday(_todayMinutes)),
              subtitle: Text(_goalMinutes > 0
                  ? '$_goalMinutes ${AppLocalizations.of(context)!.goalMinutes}'
                  : AppLocalizations.of(context)!.noGoal),
              trailing: TextButton(
                onPressed: _editGoal,
                child: Text(l.edit),
              ),
            ),
          ]),
          _section(AppLocalizations.of(context)!.reports, [
            for (final entry in _hourly.entries.toList()
              ..sort((a, b) => a.key.compareTo(b.key)))
              ListTile(
                title: Text('${entry.key}:00'),
                trailing: Text('${entry.value ~/ 60000} m'),
              ),
            for (final entry in _weekday.entries.toList()
              ..sort((a, b) => a.key.compareTo(b.key)))
              ListTile(
                title: Text(_dayLabel(AppLocalizations.of(context)!, entry.key)),
                trailing: Text('${entry.value ~/ 60000} m'),
              ),
          ]),
          _section(AppLocalizations.of(context)!.diagnostics, [
            for (final line in DiagnosticsService.instance.lines)
              ListTile(title: Text(line, style: const TextStyle(fontSize: 12))),
            if (DiagnosticsService.instance.lines.isEmpty)
              SwaraEmptyState(
                icon: Icons.check_circle_outline,
                title: AppLocalizations.of(context)!.diagnosticsEmpty,
              ),
            if (DiagnosticsService.instance.lines.isNotEmpty) ...[
              ListTile(
                leading: const Icon(Icons.share),
                title: Text(AppLocalizations.of(context)!.share),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await SharePlus.instance.share(ShareParams(
                        text: DiagnosticsService.instance.exportText()));
                  } catch (e) {
                    debugPrint('Diagnostics share failed: $e');
                    if (!mounted) return;
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                          content: Text(l.dataFailedGeneric)));
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(AppLocalizations.of(context)!.clearHistory),
                onTap: () => _confirm(AppLocalizations.of(context)!.clearHistory, AppLocalizations.of(context)!.clearHistory,
                    () async => DiagnosticsService.instance.clear()),
              ),
            ],
            // The on-disk log survives restarts, so it stays shareable even
            // when this session has no in-memory entries yet.
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(AppLocalizations.of(context)!.shareLog),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final l = AppLocalizations.of(context)!;
                try {
                  final file =
                      await DiagnosticsService.instance.redactedLogFile();
                  if (file == null || !await file.exists()) {
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                          SnackBar(content: Text(l.diagnosticsEmpty)));
                    return;
                  }
                  await SharePlus.instance
                      .share(ShareParams(files: [XFile(file.path)]));
                } catch (e) {
                  debugPrint('Diagnostics log share failed: $e');
                  if (!mounted) return;
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(l.dataFailedGeneric)));
                }
              },
            ),
          ]),
          _section(AppLocalizations.of(context)!.exportM3u, [
            SwitchListTile(
              title: Text(AppLocalizations.of(context)!.relativePaths),
              value: _relativeM3u,
              onChanged: (v) => setState(() => _relativeM3u = v),
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(AppLocalizations.of(context)!.exportM3u),
              onTap: () => _exportM3u(lib.songs),
            ),
          ]),
          _section(AppLocalizations.of(context)!.searchHistory, [
            for (final q in _searchHistory)
              ListTile(title: Text(q)),
            if (_searchHistory.isNotEmpty)
              ListTile(
                title: Text(AppLocalizations.of(context)!.clearHistory),
                onTap: () => _confirm(
                    AppLocalizations.of(context)!.clearHistory, AppLocalizations.of(context)!.clearHistory, SearchHistoryService.clear),
              ),
          ]),
          _section(AppLocalizations.of(context)!.volumeFilter, [
            DropdownButton<String?>(
              value: _volumeFilter,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem<String?>(
                    value: null, child: Text(AppLocalizations.of(context)!.all)),
                DropdownMenuItem<String?>(
                    value: 'internal', child: Text(AppLocalizations.of(context)!.internalStorage)),
                DropdownMenuItem<String?>(
                    value: 'sd', child: Text(AppLocalizations.of(context)!.sdCard)),
              ],
              onChanged: (value) async {
                setState(() => _volumeFilter = value);
                await lib.setVolumeFilter(value);
                await _load();
              },
            ),
          ]),
          _section(AppLocalizations.of(context)!.widgetSettings, [
            Slider(
              value: _queueRows.toDouble(),
              min: 3,
              max: 8,
              divisions: 5,
              label: '$_queueRows',
              // Repaint while dragging, persist once on release.
              onChanged: (v) => setState(() => _queueRows = v.round()),
              onChangeEnd: (v) async {
                setState(() => _queueRows = v.round());
                await WidgetSettingsService.setQueueLength(_queueRows);
              },
            ),
            SwitchListTile(
              title: Text(AppLocalizations.of(context)!.compactWidget),
              value: _compact,
              onChanged: (v) async {
                setState(() => _compact = v);
                await WidgetSettingsService.setCompact(v);
              },
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(AppLocalizations.of(context)!.restartForWidget),
            ),
          ]),
        ],
      ),
    );
  }

  bool _relativeM3u = false;

  Widget _section(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(title,
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              ...children,
            ],
          ),
        ),
      );

  List<(String, int)> _rowsForFolders(List<Song> songs) {
    final counts = folderCounts(songs);
    final rows = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in rows.take(20)) (e.key, e.value),
    ];
  }

  Future<void> _editGoal() async {
    final controller = TextEditingController(text: '$_goalMinutes');
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.goal),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: AppLocalizations.of(context)!.goalMinutes),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(l.save)),
        ],
      ),
    );
    final minutes = int.tryParse(controller.text.trim()) ?? 0;
    controller.dispose();
    if (ok != true) return;
    await ListeningGoalService.setTargetMinutes(minutes < 0 ? 0 : minutes);
    await _load();
  }

  Future<void> _verifyBackup() async {
    final l = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (picked.isEmpty) return;
      final bytes = await picked.first.readAsBytes();
      if (bytes.length > 32 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(l.dataImportFailedCheckJson),
          ));
        return;
      }
      ({int songs, int playlists, int lyrics}) result;
      final text = utf8.decode(bytes, allowMalformed: true);
      if (isEncryptedBackup(text)) {
        // An encrypted backup cannot be checked without its password.
        final password = await _askBackupPassword();
        if (!mounted) return;
        if (password == null || password.isEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(AppLocalizations.of(context)!.backupPasswordRequired),
            ));
          return;
        }
        try {
          result = await BackupService.verifyEncryptedBackup(text, password);
        } on BackupPasswordWrong {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(AppLocalizations.of(context)!.backupPasswordWrong),
            ));
          return;
        }
      } else {
        result = await BackupService.verifyBackupBytes(bytes);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
        content: Text(result.songs < 0
            ? AppLocalizations.of(context)!.backupTooNew
            : AppLocalizations.of(context)!.verifyResult(
                result.songs, result.playlists, result.lyrics)),
      ));
    } catch (e) {
      debugPrint('Backup verify failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(l.dataImportFailedCheckJson),
          ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // One obscured field for the verify path; the export dialog already asks
  // twice because there the password is being chosen, not typed.
  Future<String?> _askBackupPassword() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.backupPassword),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(ctx)!.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(AppLocalizations.of(ctx)!.dataImportAction),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }
  Future<void> _exportM3u(List<Song> songs) async {
    final l = AppLocalizations.of(context)!;
    if (songs.isEmpty) return;
    final dir = await M3uService.outputDirectory();
    final content = M3uService.buildM3uContent(
      songs,
      relative: _relativeM3u,
      baseDir: dir.path,
    );
    try {
      final file = await M3uService.saveM3uToDownloads('Swara Library', content);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
          SnackBar(content: Text('${AppLocalizations.of(context)!.m3uSaved}: ${file.path}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('${l.error}: $e')));
    }
  }
}
