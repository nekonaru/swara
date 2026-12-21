import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// F-09 guard: a swallowed error must say why it is safe to swallow. Every
// empty catch block or empty onError handler in lib/ needs either a log call
// or a comment nearby. Best-effort cleanup is legitimate, silence without a
// reason is not.
void main() {
  test('every empty catch explains itself or logs', () {
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

    final start = RegExp(
        r'catch\s*\(\s*_\s*\)\s*\{|onError:\s*\(\s*Object\s+_\s*\)\s*\{');

    for (final file in files) {
      final lines =
          file.readAsStringSync().replaceAll('\r\n', '\n').split('\n');
      for (var i = 0; i < lines.length; i++) {
        final match = start.firstMatch(lines[i]);
        if (match == null) continue;

        // Collect the block body up to its matching closing brace.
        final body = StringBuffer();
        var depth = 1;
        var closed = false;
        for (var j = i; j < lines.length && !closed; j++) {
          final line = lines[j];
          final from = j == i ? match.end : 0;
          for (var k = from; k < line.length; k++) {
            final ch = line[k];
            if (ch == '{') depth++;
            if (ch == '}') {
              depth--;
              if (depth == 0) {
                closed = true;
                break;
              }
            }
            body.write(ch);
          }
          body.write('\n');
        }

        final text = body.toString();
        final code = text
            .split('\n')
            .where((line) => !line.trim().startsWith('//'))
            .join(' ')
            .trim();
        // Only empty (or comment-only) handlers are in scope: a handler with
        // real code has its own behaviour to review.
        if (code.isNotEmpty) continue;
        if (text.contains('//')) continue;
        final from = i < 6 ? 0 : i - 6;
        final nearby = lines.sublist(from, i).join('\n');
        if (!nearby.contains('//')) {
          offenders.add('${file.path}:${i + 1}');
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'an empty catch needs a log or a comment explaining why it is '
            'safe to swallow: ${offenders.join(', ')}');
  });
}
