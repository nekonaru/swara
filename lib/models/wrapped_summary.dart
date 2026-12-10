/// One yearly recap, filled from the listening history.
class WrappedSummary {
  final int year;
  final int totalMs;
  final int entries;
  final int uniqueSongs;
  final List<({String label, int ms})> topSongs;
  final List<({String label, int ms})> topArtists;
  final List<({String label, int ms})> topGenres;
  final String? busiestDay;
  final int busiestDayMs;
  final int? topHour;

  const WrappedSummary({
    required this.year,
    this.totalMs = 0,
    this.entries = 0,
    this.uniqueSongs = 0,
    this.topSongs = const [],
    this.topArtists = const [],
    this.topGenres = const [],
    this.busiestDay,
    this.busiestDayMs = 0,
    this.topHour,
  });

  bool get isEmpty => totalMs <= 0;
}
