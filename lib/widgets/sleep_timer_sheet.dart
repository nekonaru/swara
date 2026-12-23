import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import '../services/player_service.dart';
import '../utils/row_layout.dart';

enum _TimerMode { waktu, lagu, bedtime, album, playlist }

class SleepTimerSheet extends StatefulWidget {
  const SleepTimerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // The wheel picker owns vertical drags; sheet drag would fight it.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => const SleepTimerSheet(),
    );
  }

  @override
  State<SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends State<SleepTimerSheet> {
  _TimerMode _mode = _TimerMode.waktu;
  bool _finishSong = false;
  Timer? _ticker;
  Timer? _bedtimeTicker;

  // Bedtime mode state. Persisted as "HH:MM" under the 'bedtime' key.
  // NOTE (limitation): the countdown is converted once into a plain
  // in-app sleep timer via setSleepTimer(), so it only runs while the
  // app process stays alive. If the app is killed, the timer does not
  // fire. No background task is scheduled here by design (keep it
  // simple, no over-engineering).
  static const String _bedtimePrefsKey = 'bedtime';
  TimeOfDay _bedtime = const TimeOfDay(hour: 22, minute: 0);

  late final FixedExtentScrollController _songCtrl;

  // Custom time duration fields, seeded to the old wheel defaults:
  // 0 hours, 15 minutes, 0 seconds. Clamps keep the old ranges: hours
  // 0 to 12, minutes and seconds 0 to 59.
  final _hourTextCtrl = TextEditingController(text: '0');
  final _minTextCtrl = TextEditingController(text: '15');
  final _secTextCtrl = TextEditingController(text: '0');
  int _customHours = 0;
  int _customMinutes = 15;
  int _customSeconds = 0;

  static const int _defaultSongIndex = 4;   // 5 songs

  @override
  void initState() {
    super.initState();
    _songCtrl = FixedExtentScrollController(initialItem: _defaultSongIndex);

    // Seed the checkbox from the service, so an already running session never
    // shows a value the service is not actually using.
    _finishSong = PlayerService.instance.finishCurrentSongOnSleep;

    // One second ticker for the countdown, started while the sheet is open.
    // It deliberately never cancels itself: a timer can start after the sheet
    // was built (for example the daily schedule firing at 22:00 while the
    // sheet stays open), and _isTimerActive reads the service, so the next
    // tick rebuilds as soon as one exists. With nothing counting down there
    // is nothing time-dependent to repaint, so skip the rebuild.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _isTimerActive) setState(() {});
    });
    _loadBedtime();
    // Refresh the bedtime countdown text while the sheet is open.
    _bedtimeTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _mode == _TimerMode.bedtime && !_isTimerActive) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _bedtimeTicker?.cancel();
    _hourTextCtrl.dispose();
    _minTextCtrl.dispose();
    _secTextCtrl.dispose();
    _songCtrl.dispose();
    super.dispose();
  }

  bool get _isTimerActive {
    final ps = PlayerService.instance;
    return ps.sleepTimerRemaining != null ||
        ps.sleepSongsRemaining != null ||
        ps.isSleepFadeOutActive;
  }

  // Load the saved bedtime ("HH:MM") or keep the 22:00 default.
  Future<void> _loadBedtime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_bedtimePrefsKey);
      if (raw == null) return;
      final parts = raw.split(':');
      if (parts.length != 2) return;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
        return;
      }
      if (!mounted) return;
      setState(() => _bedtime = TimeOfDay(hour: h, minute: m));
    } catch (_) {
      // Keep the default bedtime when prefs are unavailable.
    }
  }

  Future<void> _saveBedtime(TimeOfDay t) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      await prefs.setString(_bedtimePrefsKey, raw);
    } catch (_) {
      // Persisting bedtime is best effort only.
    }
  }

  // Duration until the next bedtime: today when still ahead, else tomorrow.
  Duration _durationUntilBedtime() {
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, _bedtime.hour, _bedtime.minute);
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    return target.difference(now);
  }

  // Short countdown label, localized units.
  String _fmtBedtimeCountdown(
      AppLocalizations l10n, Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    if (h > 0) return l10n.bedtimeCountdownHours(h, m);
    if (m > 0) return l10n.bedtimeCountdownMinutes(m, s);
    return l10n.bedtimeCountdownSeconds(s);
  }

  String _fmtBedtime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickBedtime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _bedtime,
    );
    if (picked == null) return;
    await _saveBedtime(picked);
    if (!mounted) return;
    setState(() => _bedtime = picked);
  }

  void _startBedtime() {
    final duration = _durationUntilBedtime();
    if (duration <= Duration.zero) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),
            content: Text(
                AppLocalizations.of(context)!.bedtimePickFuture)),
      );
      return;
    }
    PlayerService.instance
        .setSleepTimer(duration, finishCurrentSong: _finishSong);
    Navigator.pop(context);
  }

  void _start() {
    final ps = PlayerService.instance;
    if (_mode == _TimerMode.bedtime) {
      _startBedtime();
      return;
    }
    if (_mode == _TimerMode.album || _mode == _TimerMode.playlist) {
      final queue = ps.queue;
      final current = ps.currentSong;
      if (current == null || queue.isEmpty) {
        Navigator.pop(context);
        return;
      }
      final remaining = _mode == _TimerMode.playlist
          ? queue.length - ps.currentIndex
          : queue.skip(ps.currentIndex + 1)
                  .where((s) => s.album == current.album)
                  .length +
              1;
      if (remaining <= 0) {
        Navigator.pop(context);
        return;
      }
      ps.setSleepTimerBySongs(remaining);
      Navigator.pop(context);
      return;
    }
    if (_mode == _TimerMode.waktu) {
      final totalSeconds = _customHours.clamp(0, 12) * 3600 +
          _customMinutes.clamp(0, 59) * 60 +
          _customSeconds.clamp(0, 59);
      if (totalSeconds == 0) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 2),content: Text(AppLocalizations.of(context)!.sleepSetTimeAboveZero)),
        );
        return;
      }
      ps.setSleepTimer(Duration(seconds: totalSeconds),
          finishCurrentSong: _finishSong);
    } else {
      ps.setSleepTimerBySongs(_songCtrl.selectedItem + 1);
    }
    Navigator.pop(context);
  }

  String _fmt(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Listen to the service for the whole sheet: a timer can start, end or
    // change mode from anywhere (including the daily schedule) while this
    // sheet stays open, and the view must always match the service state.
    return AnimatedBuilder(
      animation: PlayerService.instance,
      builder: (context, _) => _buildSheet(context),
    );
  }

  Widget _buildSheet(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ps = PlayerService.instance;
    final isActive = _isTimerActive;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      // The sheet surface itself is the Material, so the schedule ListTile
      // paints its ink on the right ancestor instead of under a colored box.
      color: cs.surfaceContainerHigh,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // Cap height at 90 percent of the screen and scroll on small phones.
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Title
            Text(AppLocalizations.of(context)!.sleepTitle,
                style: textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),

            // Content: running status first, or the picker when idle.
            if (isActive)
              _buildActiveState(ps, cs)
            else
              _buildPickerState(cs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String label) {
    final theme = Theme.of(context);
    return Text(
      label,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // ----------------------------------------------------------
  // ACTIVE STATE: Countdown + Stop
  // ----------------------------------------------------------

  Widget _buildActiveState(PlayerService ps, ColorScheme cs) {
    final l = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;
    final remaining  = ps.sleepTimerRemaining;
    final songsLeft  = ps.sleepSongsRemaining;
    final isFading = ps.isSleepFadeOutActive;
    final isTimeMode = remaining != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Running status card: time left, or songs left, or the fade out.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              if (isTimeMode) ...[
                Text(
                  _fmt(remaining),
                  style: textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(l.sleepRemaining,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: cs.onSurfaceVariant)),
              ] else if (isFading) ...[
                // Sleep fade out in progress, timer already expired.
                Text(
                  l.sleepFadingOut,
                  style: textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(l.sleepStoppingPlayback,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: cs.onSurfaceVariant)),
              ] else ...[
                // Song mode
                Text(
                  '${songsLeft ?? 0}',
                  style: textTheme.displaySmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(l.sleepSongsRemaining,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ],
          ),
        ),
        if (isTimeMode) ...[
          const SizedBox(height: 8),
          _buildFinishSongToggle(),
        ],
        const SizedBox(height: 20),

        // Close | Stop
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  backgroundColor: cs.surfaceContainerHighest,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(l.close,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  ps.cancelSleepTimer();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
                    SnackBar(
                        content: Text(l.sleepTimerStopped),
                        duration: const Duration(seconds: 2)),
                  );
                },
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                child: Text(l.sleepStop,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // PICKER STATE: Set a new timer
  // ----------------------------------------------------------

  Widget _buildPickerState(ColorScheme cs) {
    final l = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mode selector: compact chips in a Wrap, so they take at most two
        // rows on a normal phone and wrap further only at large text.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (mode, label) in <(_TimerMode, String)>[
              (_TimerMode.waktu, l.sleepTimeMode),
              (_TimerMode.lagu, l.sleepSongMode),
              (_TimerMode.bedtime, l.bedtimeMode),
              (_TimerMode.album, l.sleepAlbum),
              (_TimerMode.playlist, l.sleepPlaylist),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _mode == mode,
                showCheckmark: false,
                selectedColor: cs.secondaryContainer,
                onSelected: (selected) {
                  if (selected) setState(() => _mode = mode);
                },
                labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: _mode == mode
                          ? cs.onSecondaryContainer
                          : cs.onSurfaceVariant,
                    ),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // Picker for the selected mode.
        if (_mode == _TimerMode.waktu) ...[
          _sectionHeader(l.sleepQuickPresets),
          const SizedBox(height: 8),
          _buildQuickPresets(),
          const SizedBox(height: 16),
          _sectionHeader(l.sleepCustomDuration),
          const SizedBox(height: 4),
          _buildTimePicker(cs),
        ] else if (_mode == _TimerMode.lagu) ...[
          SizedBox(height: 160, child: _buildSongPicker(cs)),
        ] else if (_mode == _TimerMode.bedtime) ...[
          _buildBedtimePicker(cs),
        ] else ...[
          // Minimum height, not fixed: the message wraps to two lines at
          // a large text scale and a fixed 120dp box clips it.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _mode == _TimerMode.album
                      ? l.sleepAlbum
                      : l.sleepPlaylist,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ],

        // Finish-song option - time and bedtime modes only.
        if (_mode == _TimerMode.waktu || _mode == _TimerMode.bedtime) ...[
          const SizedBox(height: 8),
          _buildFinishSongToggle(),
        ],
        const SizedBox(height: 16),

        const _DailyScheduleSection(),
        const SizedBox(height: 20),

        // Close | Start
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  backgroundColor: cs.surfaceContainerHighest,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(l.close,
                    style: TextStyle(
                        color: cs.onSurface, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _start,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(l.sleepStart,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 15/30/45/60 minute shortcuts: one tap starts the same timer the
  /// custom duration fields would, honoring the finish-song switch, then
  /// closes the sheet.
  Widget _buildQuickPresets() {
    final l = AppLocalizations.of(context)!;
    // One row of four equal-width tiles, so the presets always line up.
    return Row(
      children: [
        for (final (i, minutes) in const [15, 30, 45, 60].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () => _startPreset(minutes),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                l.dashboardTooltipMinutes(minutes),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _startPreset(int minutes) {
    PlayerService.instance.setSleepTimer(Duration(minutes: minutes),
        finishCurrentSong: _finishSong);
    Navigator.pop(context);
  }

  /// The one finish-last-song control, shared by the running status and the
  /// picker, so the two states can never drift apart.
  Widget _buildFinishSongToggle() {
    final l = AppLocalizations.of(context)!;
    void apply(bool next) {
      setState(() => _finishSong = next);
      PlayerService.instance.setFinishCurrentSongOnSleep(next);
    }

    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.sleepFinishLastSong),
      value: _finishSong,
      onChanged: apply,
    );
  }

  // Step one custom duration unit, clamped to its range. The tracked value
  // (not the raw text) is what _start reads, so a half-typed or cleared
  // field keeps the last valid value instead of silently becoming zero.
  // The stepper must read that same tracked value: reading the raw text
  // made a cleared field restart from 0 and an out of range typed value
  // (say 99 minutes, tracked as the clamped 59) step from the raw text
  // instead of the value _start would actually use.
  void _stepUnit(
      TextEditingController controller, int current, int delta, int max, void Function(int) setValue) {
    final next = (current + delta).clamp(0, max);
    setState(() {
      controller.text = next.toString().padLeft(2, '0');
      setValue(next);
    });
  }

  Widget _durationUnit({
    required TextEditingController controller,
    required int value,
    required String label,
    required int max,
    required Key fieldKey,
    required void Function(int) setValue,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    void onTyped(String raw) {
      final value = int.tryParse(raw.trim());
      if (value == null) return;
      setState(() => setValue(value.clamp(0, max)));
    }

    // Full 48dp targets with a spoken label: these steppers used to be
    // 36 by 28 with no tooltip, so they were both hard to tap and
    // announced as an unnamed button.
    Widget stepper(IconData icon, int delta) => IconButton(
          icon: Icon(icon, size: 20),
          color: cs.onSurfaceVariant,
          tooltip: delta > 0
              ? AppLocalizations.of(context)!.sleepUnitIncrease(label)
              : AppLocalizations.of(context)!.sleepUnitDecrease(label),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => _stepUnit(controller, value, delta, max, setValue),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        stepper(Icons.keyboard_arrow_up, 1),
        TextField(
          key: fieldKey,
          controller: controller,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          onChanged: onTyped,
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: cs.surfaceContainerHighest,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.outlineVariant),
            ),
          ),
        ),
        stepper(Icons.keyboard_arrow_down, -1),
        Text(
          label,
          style: theme.textTheme.labelSmall
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildTimePicker(ColorScheme cs) {
    // The colon sits beside the field, below the 48dp up stepper.
    final colon = Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Text(':',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: cs.onSurface,
              )),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _durationUnit(
            controller: _hourTextCtrl,
            value: _customHours,
            label: 'h',
            max: 12,
            fieldKey: const Key('sleep_hours_field'),
            setValue: (v) => _customHours = v,
          ),
        ),
        colon,
        Expanded(
          child: _durationUnit(
            controller: _minTextCtrl,
            value: _customMinutes,
            label: 'm',
            max: 59,
            fieldKey: const Key('sleep_minutes_field'),
            setValue: (v) => _customMinutes = v,
          ),
        ),
        colon,
        Expanded(
          child: _durationUnit(
            controller: _secTextCtrl,
            value: _customSeconds,
            label: 's',
            max: 59,
            fieldKey: const Key('sleep_seconds_field'),
            setValue: (v) => _customSeconds = v,
          ),
        ),
      ],
    );
  }

  // Bedtime mode: pick a clock time, show the countdown to its next
  // occurrence, and start a plain in-app timer for that duration.
  Widget _buildBedtimePicker(ColorScheme cs) {
    final l10n = AppLocalizations.of(context)!;
    final countdown =
        _fmtBedtimeCountdown(l10n, _durationUntilBedtime());
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton(
          onPressed: _pickBedtime,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          // A Wrap instead of .icon: at 2x text the time label moves under
          // the icon instead of overflowing the button.
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Icon(Icons.bedtime_outlined),
              Text(
                '${l10n.bedtimeMode} ${_fmtBedtime(_bedtime)}',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.bedtimeStopsIn(countdown),
          style: TextStyle(
            fontSize: 14,
            color: cs.onSurface.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.bedtimeAppOpenNote,
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }

  Widget _buildSongPicker(ColorScheme cs) {
    // The selected number is 26sp, which outgrows a fixed 52dp extent at
    // a 2.3x text scale. The divider gap matches the scaled extent.
    final extent = scaledRowHeight(context, 52);
    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.6)),
            SizedBox(height: extent),
            Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.6)),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 120,
              child: _WheelPicker(
                controller: _songCtrl,
                itemCount: 100,
                itemExtent: extent,
                labelBuilder: (i) => '${i + 1}',
              ),
            ),
            const SizedBox(width: 12),
            // Flexible, not a fixed Text: at 2x text the unit wraps instead
            // of overflowing the row.
            Flexible(
              child: Text(AppLocalizations.of(context)!.sleepSongUnit,
                  style: TextStyle(
                      fontSize: 16,
                      color: cs.onSurface.withValues(alpha: 0.7))),
            ),
          ],
        ),
      ],
    );
  }
}

// -------------------------------------------------------------
// Drum-roll wheel picker
// -------------------------------------------------------------

class _WheelPicker extends StatefulWidget {
  final FixedExtentScrollController controller;
  final int itemCount;
  final double itemExtent;
  final String Function(int) labelBuilder;
  const _WheelPicker(
      {required this.controller,
      required this.itemCount,
      required this.itemExtent,
      required this.labelBuilder});
  @override
  State<_WheelPicker> createState() => _WheelPickerState();
}

class _WheelPickerState extends State<_WheelPicker> {
  int _sel = 0;
  @override
  void initState() {
    super.initState();
    _sel = widget.controller.initialItem;
    widget.controller.addListener(_onScroll);
  }
  void _onScroll() {
    final next = widget.controller.selectedItem;
    // Rebuild only when the selected detent actually changes, not on every
    // scroll tick: a fling fires this per frame.
    if (next != _sel && mounted) setState(() => _sel = next);
  }
  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListWheelScrollView.useDelegate(
      controller: widget.controller,
      itemExtent: widget.itemExtent,
      physics: const FixedExtentScrollPhysics(),
      perspective: 0.002,
      diameterRatio: 2.5,
      overAndUnderCenterOpacity: 0.35,
      childDelegate: ListWheelChildBuilderDelegate(
        builder: (context, index) {
          if (index < 0 || index >= widget.itemCount) return null;
          final isSel = index == _sel;
          return AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 150),
            // Merge over the ambient style so the wheel keeps the app font
            // and only changes size, weight and colour.
            style: DefaultTextStyle.of(context).style.merge(TextStyle(
              fontSize: isSel ? 26 : 18,
              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
              color: isSel ? cs.onSurface : cs.onSurface.withValues(alpha: 0.35),
            )),
            child: Center(child: Text(widget.labelBuilder(index))),
          );
        },
        childCount: widget.itemCount,
      ),
    );
  }
}

// -------------------------------------------------------------
// Daily schedule section
// -------------------------------------------------------------

class _DailyScheduleSection extends StatelessWidget {
  const _DailyScheduleSection();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final ps = PlayerService.instance;
    // Rebuild whenever the service notifies so the switch and the time
    // follow changes made from anywhere else in the app.
    return AnimatedBuilder(
      animation: ps,
      builder: (context, _) {
        final enabled = ps.sleepScheduleEnabled;
        final time = '${ps.sleepScheduleHour.toString().padLeft(2, '0')}:'
            '${ps.sleepScheduleMinute.toString().padLeft(2, '0')}';
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.sleepDailySchedule),
              subtitle: Text(l10n.sleepDailyScheduleSubtitle),
              secondary: const Icon(Icons.schedule),
              value: enabled,
              onChanged: (v) => ps.setSleepScheduleEnabled(v),
            ),
            // The time button stays disabled until the schedule is armed.
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed:
                    enabled ? () => _pickScheduleTime(context) : null,
                icon: const Icon(Icons.access_time, size: 18),
                label: Text(enabled ? time : l10n.sleepDailyScheduleSetTime),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.sleepDailyScheduleHint,
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        );
      },
    );
  }

  static Future<void> _pickScheduleTime(BuildContext context) async {
    final ps = PlayerService.instance;
    final picked = await showTimePicker(
      context: context,
      // 24 hour picker, matching the bedtime mode above.
      initialTime: TimeOfDay(
        hour: ps.sleepScheduleHour,
        minute: ps.sleepScheduleMinute,
      ),
    );
    if (picked == null) return;
    // PlayerService persists the new hour and minute.
    await ps.setSleepScheduleTime(picked.hour, picked.minute);
  }
}

/// Top-level function for compatibility with the existing caller (player_screen.dart).
Future<void> showSleepTimerSheet(BuildContext context) =>
    SleepTimerSheet.show(context);
