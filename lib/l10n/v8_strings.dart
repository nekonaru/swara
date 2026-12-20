import '../providers/language_provider.dart';

/// Strings for the v8 feature set. English source, Indonesian translation.
class V8 {
  V8._();

  static bool get id => LanguageProvider.instance.isIndonesian;

  static String get achievements => id ? 'Pencapaian' : 'Achievements';
  static String get badgeFirst100 => id ? '100 lagu pertama' : 'First 100 songs';
  static String get badgeStreak7 => id ? 'Rentetan 7 hari' : '7 day streak';
  static String get badgeGenres5 => id ? '5 genre dijelajahi' : '5 genres explored';
  static String get badgeGoal30 => id ? 'Target 30 hari' : '30 day goal';
  static String get unlocked => id ? 'Terbuka' : 'Unlocked';
  static String get locked => id ? 'Terkunci' : 'Locked';
  static String get wrappedTitle => 'Swara Wrapped';
  static String get wrappedEmpty => id
      ? 'Belum ada riwayat dengar di tahun ini'
      : 'No listening history yet this year';
  static String wrappedSongs(int n) =>
      id ? '$n lagu unik' : '$n unique songs';
  static String wrappedEntries(int n) =>
      id ? '$n sesi dengar' : '$n listening sessions';
  static String get wrappedTopSongs => id ? 'Lagu teratas' : 'Top songs';
  static String get wrappedTopArtists => id ? 'Artis teratas' : 'Top artists';
  static String get wrappedTopGenres => id ? 'Genre teratas' : 'Top genres';
  static String get wrappedBusiestDay => id ? 'Hari tersibuk' : 'Busiest day';
  static String get wrappedTopHour => id ? 'Jam favorit' : 'Favorite hour';
  static String get backupPassword =>
      id ? 'Kata sandi cadangan' : 'Backup password';
  static String get backupPasswordHint => id
      ? 'Opsional: mengenkripsi cadangan dengan kata sandi'
      : 'Optional: encrypt the backup with a password';
  static String get backupPasswordEmptyWarning => id
      ? 'Tanpa kata sandi, cadangan disimpan sebagai teks biasa yang bisa dibaca'
      : 'Without a password, the backup is saved as readable plain text';
  static String get backupPasswordConfirm =>
      id ? 'Ulangi kata sandi' : 'Repeat password';
  static String get backupPasswordMismatch =>
      id ? 'Kata sandi tidak sama' : 'Passwords do not match';
  static String get backupPasswordOptional =>
      id ? 'Isi hanya untuk cadangan terenkripsi' : 'Fill only for an encrypted backup';
  static String get backupPasswordRequired => id
      ? 'Cadangan ini terenkripsi, masukkan kata sandinya'
      : 'This backup is encrypted, enter its password';
  static String get backupPasswordWrong =>
      id ? 'Kata sandi salah' : 'Wrong password';
  static String get weeklyReview =>
      id ? 'Tinjauan mingguan' : 'Weekly review';
  static String get monthlyReview =>
      id ? 'Tinjauan bulanan' : 'Monthly review';
  static String get heatmapCalendar =>
      id ? 'Peta panas kalender' : 'Calendar heatmap';
  static String get exportJson => id ? 'Ekspor JSON' : 'Export JSON';
  static String songCount(int n) => id ? '$n lagu' : '$n songs';
  static String minutesLabel(int n) => id ? '$n menit' : '$n minutes';

  // Spotify export
  static String get spotify => 'Spotify';
  static String get spotifyClientId => id ? 'Client ID Spotify' : 'Spotify Client ID';
  static String get spotifyRedirect =>
      id ? 'Redirect URI' : 'Redirect URI';
  static String get spotifyRedirectHint => id
      ? 'Daftarkan alamat di atas persis sama di Spotify Developer Dashboard, lalu tempel Client ID aplikasi Anda.'
      : 'Register the address above exactly in the Spotify Developer Dashboard, then paste your app Client ID.';
  static String get spotifyDevHint => id
      ? 'Aplikasi Spotify dalam mode pengembangan hanya untuk pemilik akun dan pengguna uji, dan pemiliknya perlu Spotify Premium.'
      : 'A Spotify app in development mode only serves its owner and test users, and the owner needs Spotify Premium.';
  static String get spotifyLogin => id ? 'Masuk ke Spotify' : 'Log in to Spotify';
  static String get spotifyLogout => id ? 'Keluar dari Spotify' : 'Log out of Spotify';
  static String get spotifyLoggedIn => id ? 'Terhubung ke Spotify' : 'Connected to Spotify';
  static String get spotifyNotLoggedIn => id ? 'Belum terhubung' : 'Not connected';
  static String get spotifyMatch => id ? 'Cocokkan lagu' : 'Match songs';
  static String get spotifyMatching => id ? 'Mencocokkan...' : 'Matching...';
  static String get spotifySend => id ? 'Buat playlist Spotify' : 'Create Spotify playlist';
  static String get spotifySending => id ? 'Mengirim...' : 'Sending...';
  static String get spotifyExportCsv => id ? 'Ekspor CSV' : 'Export CSV';
  static String get spotifyExportJson => id ? 'Ekspor JSON' : 'Export JSON';
  static String get spotifyPlaylistName => id ? 'Nama playlist' : 'Playlist name';
  static String get spotifyMatchedCount =>
      id ? 'cocok' : 'matched';
  static String get spotifyPrivate => id
      ? 'Playlist dibuat privat. Hanya trek yang dicentang yang dikirim.'
      : 'The playlist is created private. Only checked tracks are sent.';
  static String get spotifyConfirmSend =>
      id ? 'Kirim trek terpilih ke Spotify?' : 'Send the selected tracks to Spotify?';
  static String get spotifyLoginFailed =>
      id ? 'Login Spotify gagal atau dibatalkan' : 'Spotify login failed or was cancelled';
  static String spotifySent(String url) =>
      id ? 'Playlist dibuat: $url' : 'Playlist created: $url';
  static String get spotifyOpen => id ? 'Buka' : 'Open';
  static String get spotifyCopyRedirect => id ? 'Salin' : 'Copy';
  static String get spotifyCopied => id ? 'Disalin' : 'Copied';
  static String get spotifyNoMatch =>
      id ? 'Tidak ada lagu yang cocok' : 'No matched songs';
  static String get spotifyCancel => id ? 'Batal' : 'Cancel';
  static String get spotifySelectSongs =>
      id ? 'Pilih lagu' : 'Select songs';
  static String get spotifySaveId => id ? 'Simpan' : 'Save';
  static String get spotifyExported => id ? 'Berkas dibuat' : 'File created';
  static String get spotifyError => id ? 'Gagal: ' : 'Failed: ';
  static String spotifyProgress(int done, int total) => '$done / $total';
  static String get spotifyLowConfidence =>
      id ? 'Cocok lemah, tidak dipilih' : 'Weak match, not selected';
}
