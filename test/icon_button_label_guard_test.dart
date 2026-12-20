import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Accessibility guard: an icon-only control without a tooltip is invisible to
// screen readers (the tooltip also provides the semantics label). Every
// IconButton under lib/screens and lib/widgets must carry one.
void main() {
  test('every IconButton in the UI has a tooltip', () {
    final offenders = <String>[];
    for (final dir in ['lib/screens', 'lib/widgets']) {
      final files = Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final file in files) {
        final source = file.readAsStringSync();
        final masked = _maskSource(source);
        final pattern = RegExp(r'\bIconButton(?:\.\w+)?\s*\(');
        for (final match in pattern.allMatches(masked)) {
          final open = masked.indexOf('(', match.start);
          final block = _callBlock(masked, open);
          if (!block.contains('tooltip:')) {
            final line = '\n'.allMatches(source.substring(0, match.start)).length + 1;
            offenders.add('${file.path.replaceAll('\\', '/')}:$line');
          }
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'IconButton without tooltip at: $offenders');
  });
}

/// Blanks out comments and string literals (keeping newlines and offsets) so
/// the scanner never matches text inside them.
String _maskSource(String source) {
  final out = StringBuffer();
  var i = 0;
  while (i < source.length) {
    final c = source[i];
    final next = i + 1 < source.length ? source[i + 1] : '';
    if (c == '/' && next == '/') {
      while (i < source.length && source[i] != '\n') {
        out.write(' ');
        i++;
      }
    } else if (c == '/' && next == '*') {
      while (i < source.length &&
          !(source[i] == '*' && i + 1 < source.length && source[i + 1] == '/')) {
        out.write(source[i] == '\n' ? '\n' : ' ');
        i++;
      }
      out.write('  ');
      i += 2;
    } else if (c == "'" || c == '"') {
      final quote = c;
      final triple = source.startsWith(quote * 3, i);
      final delimiter = triple ? quote * 3 : quote;
      out.write(' ' * delimiter.length);
      i += delimiter.length;
      while (i < source.length && !source.startsWith(delimiter, i)) {
        if (!triple && source[i] == '\n') break;
        if (source[i] == '\\' && i + 1 < source.length) {
          out.write(source[i + 1] == '\n' ? '\n' : '  ');
          i += 2;
        } else {
          out.write(source[i] == '\n' ? '\n' : ' ');
          i++;
        }
      }
      if (source.startsWith(delimiter, i)) {
        out.write(' ' * delimiter.length);
        i += delimiter.length;
      }
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

/// Returns the call text from [open] (index of the opening paren) to its
/// matching closing paren.
String _callBlock(String masked, int open) {
  var depth = 0;
  for (var i = open; i < masked.length; i++) {
    final c = masked[i];
    if (c == '(') depth++;
    if (c == ')') {
      depth--;
      if (depth == 0) return masked.substring(open, i + 1);
    }
  }
  return masked.substring(open);
}
