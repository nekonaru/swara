import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard against silent failures on user-visible paths: a confirmed action,
// an icon tap, a share tap, a cover pick, a settings reset or a seek must
// tell the user when it fails instead of doing nothing. Best-effort cleanup
// catches elsewhere stay silent on purpose and are not covered here.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  String region(String source, String start, String end) {
    final from = source.indexOf(start);
    expect(from, greaterThanOrEqualTo(0), reason: 'missing start: $start');
    final to = source.indexOf(end, from);
    expect(to, greaterThan(from), reason: 'missing end: $end');
    return source.substring(from, to);
  }

  test('extras confirm, icon and share failures are visible', () {
    final extras = read('lib/screens/v5_extras_screen.dart');
    final confirm = region(
        extras, 'Future<void> _confirm(', 'Future<void> _saveQueuePreset');
    expect(confirm.contains('dataFailedGeneric'), isTrue);
    expect(confirm.contains('catch (_) {}'), isFalse);

    final iconAt = extras.indexOf("MethodChannel('swara/app_icon')");
    expect(iconAt, greaterThanOrEqualTo(0));
    final icon = extras.substring(iconAt, iconAt + 700);
    expect(icon.contains('dataFailedGeneric'), isTrue,
        reason: 'a failed icon change must not look like a ignored tap');

    final shareAt = extras.indexOf('DiagnosticsService.instance.exportText');
    expect(shareAt, greaterThanOrEqualTo(0));
    final share = extras.substring(shareAt, shareAt + 700);
    expect(share.contains('dataFailedGeneric'), isTrue);
  });

  test('cover pick and playback reset failures are visible', () {
    final edit = read('lib/screens/edit_metadata_screen.dart');
    final cover =
        region(edit, 'Future<void> _pickCustomCover()', 'Future<void> _save()');
    expect('dataFailedGeneric'.allMatches(cover).length, greaterThanOrEqualTo(2),
        reason: 'oversized pick and write failure both need feedback');
    expect(cover.contains('catch (e)'), isTrue);

    final sheet = read('lib/widgets/playback_settings_sheet.dart');
    final reset =
        region(sheet, 'Future<void> _reset()', 'Widget build(BuildContext');
    expect(reset.contains('dataFailedGeneric'), isTrue,
        reason: 'reset must match save, which already shows failures');
    expect(reset.contains('catch (_) {}'), isFalse);
  });

  test('player seek failures are visible, not swallowed', () {
    final player = read('lib/screens/player_screen.dart');

    final throttled = region(
        player, 'void _commitSeek(', 'void dispose()');
    expect(throttled.contains('debugPrint'), isTrue,
        reason: 'a throttled drag seek must at least log its failure');
    expect(throttled.contains('catchError((_) {})'), isFalse);

    final bookmarkAt = player.indexOf('Bookmark seek failed');
    expect(bookmarkAt, greaterThanOrEqualTo(0));
    final bookmark = player.substring(bookmarkAt, bookmarkAt + 500);
    expect(bookmark.contains('dataFailedGeneric'), isTrue,
        reason: 'tapping a bookmark that cannot seek must say so');

    final dragEnd = region(player, 'onChangeEnd:', 'if (_player.hasABRepeat)');
    expect(dragEnd.contains('catch (e)'), isTrue);
    expect(dragEnd.contains('dataFailedGeneric'), isTrue,
        reason: 'the final slider seek is the user-visible one');
    expect(dragEnd.contains('catch (_) {}'), isFalse);
  });

  test('player and mini player transport failures are visible', () {
    final player = read('lib/screens/player_screen.dart');
    final transport =
        region(player, 'void _transportFailed(', '_buildSecondaryRow');
    expect(transport.contains('dataFailedGeneric'), isTrue,
        reason: 'a dead player tap must say so, not look ignored');
    expect(transport.contains('debugPrint'), isTrue);
    expect(transport.contains('catchError((_) {})'), isFalse);

    final mini = read('lib/widgets/mini_player.dart');
    expect(mini.contains('dataFailedGeneric'), isTrue,
        reason: 'mini player transport buttons share the same feedback');
    expect(mini.contains('catchError((_) {})'), isFalse);
  });

  test('tab config save failure is visible', () {
    final home = read('lib/screens/home_screen.dart');
    final apply = region(home, 'void _showTabSettings()', 'void _openSearch()');
    expect(apply.contains('dataFailedGeneric'), isTrue,
        reason: 'tabs must not silently revert on the next launch');
    expect(apply.contains('debugPrint'), isTrue);
    expect(apply.contains('catchError((Object _) {})'), isFalse);
  });

  test('onboarding page save failures are logged', () {
    final onboarding = read('lib/screens/onboarding_screen.dart');
    final remember = region(
        onboarding, 'Future<void> _rememberPage(', 'void dispose()');
    expect(remember.contains('debugPrint'), isTrue,
        reason: 'a failed page save must not vanish silently');
    expect(remember.contains('catch (_) {}'), isFalse);
  });
}
