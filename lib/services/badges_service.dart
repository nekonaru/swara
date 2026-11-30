import 'db_helper.dart';

/// Local achievements derived from existing history and library rows.
/// Nothing is stored, nothing is uploaded.
class BadgesService {
  BadgesService._();

  static Future<List<({String key, bool unlocked, int progress, int target})>>
      calculate() async {
    final db = DBHelper.instance;
    final songCount = await (await db.db).query('songs', columns: ['id']);
    final streak = await db.getListeningStreak();
    final genres = (await db.getGenreCounts()).length;
    final daily = await db.getDailyListeningSeries(30);
    final goal = daily.where((row) =>
        ((row['ms'] as num?)?.toInt() ?? 0) > 0).length;
    return [
      (
        key: 'first100',
        unlocked: songCount.length >= 100,
        progress: songCount.length,
        target: 100,
      ),
      (
        key: 'streak7',
        unlocked: streak >= 7,
        progress: streak,
        target: 7,
      ),
      (
        key: 'genres5',
        unlocked: genres >= 5,
        progress: genres,
        target: 5,
      ),
      (
        key: 'goal30',
        unlocked: goal >= 30,
        progress: goal,
        target: 30,
      ),
    ];
  }
}
