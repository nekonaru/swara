import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard: the home widget push loop must stay ordered. A no-op tick may never
// cancel an in-flight force push, and an overtaken push may never commit the
// dedupe baseline after the push that followed it.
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

  test('widget push claims a generation only after the dedupe gate', () {
    final main = read('lib/main.dart');
    final push =
        region(main, 'Future<void> push({bool force = false}) async {',
            '// Republish the widget whenever');

    final dedupe = push.indexOf(
        'if (!force && !stateChanged && !queueChanged) return;');
    final claim = push.indexOf('++pushGeneration');
    expect(dedupe, greaterThanOrEqualTo(0));
    expect(claim, greaterThan(dedupe),
        reason: 'a push that early-returns must not claim a generation, '
            'otherwise a no-op tick cancels an in-flight force push');
  });

  test('widget push checks the generation after every await', () {
    final main = read('lib/main.dart');
    final push =
        region(main, 'Future<void> push({bool force = false}) async {',
            '// Republish the widget whenever');

    final queueAwait = push.indexOf('await _widgetQueueJson(service)');
    final channelAwait = push.indexOf('await _WidgetBridge.pushState(');
    expect(queueAwait, greaterThanOrEqualTo(0));
    expect(channelAwait, greaterThan(queueAwait));

    final checks = <int>[];
    var at = -1;
    while (true) {
      at = push.indexOf('if (generation != pushGeneration) return;', at + 1);
      if (at < 0) break;
      checks.add(at);
    }
    expect(checks.where((c) => c > queueAwait && c < channelAwait).length, 1,
        reason: 'the queue await must be followed by a generation check');
    expect(checks.where((c) => c > channelAwait).length, 1,
        reason: 'the channel await must be followed by a generation check');
  });

  test('widget push commits the dedupe baseline after the channel await', () {
    final main = read('lib/main.dart');
    final push =
        region(main, 'Future<void> push({bool force = false}) async {',
            '// Republish the widget whenever');
    final channelAwait = push.indexOf('await _WidgetBridge.pushState(');
    final lastCheck =
        push.lastIndexOf('if (generation != pushGeneration) return;');
    final commit = push.indexOf('lastTitle = title;');
    expect(lastCheck, greaterThan(channelAwait));
    expect(commit, greaterThan(lastCheck),
        reason: 'an overtaken push must not overwrite the newest baseline');
  });
}
