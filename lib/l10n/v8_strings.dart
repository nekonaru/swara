import '../providers/language_provider.dart';

/// Strings for the v8 feature set. English source, Indonesian translation.
class V8 {
  V8._();

  static bool get id => LanguageProvider.instance.isIndonesian;

  static String get songNotes => id ? 'Catatan lagu' : 'Song notes';
  static String get addNote => id ? 'Tulis catatan' : 'Write note';
  static String get noteHint => id ? 'Catatan pribadi' : 'Private note';
  static String get notesSaved => id ? 'Catatan tersimpan' : 'Note saved';
  static String get achievements => id ? 'Pencapaian' : 'Achievements';
  static String get badgeFirst100 => id ? '100 lagu pertama' : 'First 100 songs';
  static String get badgeStreak7 => id ? 'Rentetan 7 hari' : '7 day streak';
  static String get badgeGenres5 => id ? '5 genre dijelajahi' : '5 genres explored';
  static String get badgeGoal30 => id ? 'Target 30 hari' : '30 day goal';
  static String get unlocked => id ? 'Terbuka' : 'Unlocked';
  static String get locked => id ? 'Terkunci' : 'Locked';
  static String get appIcon => id ? 'Ikon aplikasi' : 'App icon';
  static String get iconDefault => id ? 'Bawaan' : 'Default';
  static String get iconWave => id ? 'Gelombang' : 'Wave';
  static String get iconNote => id ? 'Notasi' : 'Note';
  static String get widgetInstance => id ? 'Widget terpasang' : 'Placed widgets';
  static String get notificationStyle => id ? 'Gaya notifikasi' : 'Notification style';
  static String get compact => id ? 'Ringkas' : 'Compact';
  static String get full => id ? 'Penuh' : 'Full';
  static String get shuffleTuning => id ? 'Bobot acakan' : 'Shuffle tuning';
  static String get rarityWeight => id ? 'Bobot lagu jarang' : 'Rarity weight';
  static String get freshnessWeight => id ? 'Bobot lagu baru' : 'Freshness weight';
  static String get artistProfile => id ? 'Profil artis' : 'Artist profile';
  static String get queuePresets => id ? 'Preset antrean' : 'Queue presets';
  static String get saveQueuePreset =>
      id ? 'Simpan antrean' : 'Save queue';
  static String get loadQueuePreset =>
      id ? 'Muat antrean' : 'Load queue';
  static String get presetName => id ? 'Nama preset' : 'Preset name';
  static String get karaoke => id ? 'Mode karaoke' : 'Karaoke mode';
  static String get sleepAlbum =>
      id ? 'Sampai album habis' : 'Until album ends';
  static String get sleepPlaylist =>
      id ? 'Sampai daftar putar habis' : 'Until playlist ends';
  static String get syncThisLine =>
      id ? 'Sinkronkan baris ini' : 'Sync this line';
  static String get batchRename =>
      id ? 'Ganti nama massal' : 'Batch rename';
  static String get missingFiles =>
      id ? 'Berkas hilang' : 'Missing files';
  static String get relocate => id ? 'Cari lagi' : 'Relocate';
  static String get labelColors => id ? 'Warna label' : 'Label colors';
  static String get sizeCheck => id ? 'Bandingkan ukuran' : 'Compare size';
  static String get swaraPackage =>
      id ? 'Paket Swara' : 'Swara package';
  static String get packageCreated =>
      id ? 'Paket dibuat' : 'Package created';
  static String get backupName => id ? 'Nama cadangan' : 'Backup name';
  static String get importPreview =>
      id ? 'Pratinjau impor' : 'Import preview';
  static String get weeklyReview =>
      id ? 'Tinjauan mingguan' : 'Weekly review';
  static String get monthlyReview =>
      id ? 'Tinjauan bulanan' : 'Monthly review';
  static String get heatmapCalendar =>
      id ? 'Peta panas kalender' : 'Calendar heatmap';
  static String get exportJson => id ? 'Ekspor JSON' : 'Export JSON';
  static String get voicePlaylist =>
      id ? 'putar playlist ' : 'play playlist ';
  static String get voiceFolder => id ? 'putar folder ' : 'play folder ';
  static String get quickTileActions =>
      id ? 'Aksi tile cepat' : 'Quick tile actions';
  static String get noPresets => id ? 'Belum ada preset' : 'No presets';
  static String get presetSaved => id ? 'Preset tersimpan' : 'Preset saved';
  static String get notFound => id ? 'Tidak ditemukan' : 'Not found';
  static String songCount(int n) => id ? '$n lagu' : '$n songs';
  static String minutesLabel(int n) => id ? '$n menit' : '$n minutes';
  static String noteFor(String title) =>
      id ? 'Catatan $title' : 'Note for $title';
}
