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
  static String get rememberPosition =>
      id ? 'Ingat posisi tiap lagu' : 'Remember song position';
  static String get rememberPositionSubtitle => id
      ? 'Lanjutkan tiap lagu dari posisi terakhirnya'
      : 'Continue each song from where it stopped';
  static String get notificationRewind =>
      id ? 'Mundur 10 detik' : 'Rewind 10 seconds';
  static String get notificationForward =>
      id ? 'Maju 10 detik' : 'Forward 10 seconds';
  static String get eqProfiles =>
      id ? 'Profil folder dan genre' : 'Folder and genre profiles';
  static String get eqProfilesSubtitle => id
      ? 'Terapkan profil EQ otomatis saat lagu mulai diputar'
      : 'Apply an EQ profile automatically when a song starts';
  static String get eqProfileNoSong =>
      id ? 'Putar lagu dulu untuk membuat profil' : 'Play a song first to create a profile';
  static String eqProfileForFolder(String name) =>
      id ? 'Pakai untuk folder $name' : 'Use for folder $name';
  static String eqProfileForGenre(String name) =>
      id ? 'Pakai untuk genre $name' : 'Use for genre $name';
  static String get eqProfileSaved => id ? 'Profil tersimpan' : 'Profile saved';
  static String get replayGain => 'ReplayGain';
  static String get replayGainSubtitle => id
      ? 'Redam lagu keras sesuai tag gain di berkas'
      : 'Pull loud songs down to the tagged gain';
  static String get lrcEditor => id ? 'Editor LRC' : 'LRC editor';
  static String get lrcPlayToSync => id
      ? 'Putar lagu ini untuk menyinkronkan baris'
      : 'Play this song to sync its lines';
  static String get lrcEditLine => id ? 'Edit baris' : 'Edit line';
  static String get lrcTimeHint => 'mm:ss.cc';
  static String get lrcTextHint => id ? 'Teks baris' : 'Line text';
  static String get lrcTimeInvalid => id ? 'Pakai mm:ss.cc' : 'Use mm:ss.cc';
  static String get lrcNudgeBack => id ? 'Mundur 0.1 dtk' : '0.1s earlier';
  static String get lrcNudgeForward => id ? 'Maju 0.1 dtk' : '0.1s later';
  static String get lrcShiftBack =>
      id ? 'Geser semua -0.1 dtk' : 'Shift all -0.1s';
  static String get lrcShiftForward =>
      id ? 'Geser semua +0.1 dtk' : 'Shift all +0.1s';
  static String get lrcEmpty => id ? 'Tidak ada baris' : 'No lines yet';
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
  static String get batchRename =>
      id ? 'Ganti nama massal' : 'Batch rename';
  static String get batchOrganize =>
      id ? 'Rapikan massal' : 'Batch organize';
  static String get batchOrganizeClean =>
      id ? 'Tidak ada yang perlu dirapikan' : 'Nothing to clean';
  static String batchOrganizeDone(int n) =>
      id ? '$n lagu dirapikan' : '$n songs organized';
  static String get smartCollectionHint =>
      id ? 'Belum ada koleksi pintar' : 'No smart collections yet';
  static String get smartCollectionEmpty =>
      id ? 'Tidak ada lagu yang cocok' : 'No matching songs';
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
