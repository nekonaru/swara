import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Source guard for the FolderSongs app bar. The screen widget is private
// and its build needs provider and database state, so it cannot be pumped
// directly; this guard pins the layout contract instead.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('folder title flexes and ellipsizes, sort button unchanged', () {
    final source = read('lib/screens/extra_screens.dart');
    final start = source.indexOf('class _FolderSongsScreenState');
    final end = source.indexOf('bottomNavigationBar:', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final region = source.substring(start, end);

    // The bare title Text let a long folder name take the whole bar width
    // at a 2.3x text scale, squeezing the actions. The title now sits in
    // an Expanded (Flexible) slot and ellipsizes on one line.
    expect(region.contains('title: Text(widget.folderName)'), isFalse);
    final barAt = region.indexOf('appBar: AppBar(');
    final actionsAt = region.indexOf('actions:', barAt);
    expect(barAt, greaterThanOrEqualTo(0));
    expect(actionsAt, greaterThan(barAt));
    final barRegion = region.substring(barAt, actionsAt);
    expect(barRegion.contains('Expanded('), isTrue);
    expect(barRegion.contains('widget.folderName'), isTrue);
    expect(barRegion.contains('maxLines: 1'), isTrue);
    expect(barRegion.contains('TextOverflow.ellipsis'), isTrue);

    // Sort popup behavior is untouched.
    expect(region.contains('PopupMenuButton<_SongSortOption>('), isTrue);
    expect(region.contains('_sortLabel(_sortOption)'), isTrue);
    expect(region.contains('_SongSortOption.titleAZ'), isTrue);
  });
}
