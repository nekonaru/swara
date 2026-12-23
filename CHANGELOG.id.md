# Changelog

## v8.10.0

Rilis desain: Swara kini punya tipografi sendiri, tampilan yang lebih lembut dan taktil, dan player yang mengambil warna dari album yang sedang diputar.

## Fitur baru

- **Player mengikuti warna sampul.** Latar ambient dan glow artwork diwarnai dari sampul lagu aktif, didekode di luar main thread dan di-cache, lalu kembali ke warna aksen tema jika sampul tidak punya warna yang layak.

## Peningkatan

- **Plus Jakarta Sans jadi typeface aplikasi.** Lima bobot dibundel bersama aplikasi, jadi tampilan baru tetap tampil penuh secara offline.
- **Satu bahasa visual di seluruh aplikasi.** Token jarak, sudut dan gerak bersama menggerakkan tema: tab kapsul, nav bar membulat, chip tonal, tombol pill, dialog dan sheet lebih lembut, serta satu transisi halaman yang tenang.
- **Mini player mengambang.** Kini berupa kartu membulat dengan progress yang beranimasi halus, dan geser ke atas membuka player.
- **Player lebih tenang dan responsif.** Artwork menyesuaikan ukuran layar, bukan ukuran tetap, lirik bergerak halus antar baris, thumb seek membesar saat digeser, dan handle plus top bar gaya sheet membuatnya terasa satu permukaan di atas aplikasi.
- **Baris dan grid terasa lebih ringan.** Sampul membulat di semua tempat, lagu yang diputar mendapat sapuan aksen lembut, dan tile album, playlist serta koleksi memakai satu keluarga sudut.
- **Queue dan empty state konsisten.** Baris kini-putar menjadi kartu dengan badge nomor, dan daftar kosong lainnya memakai empty state bersama dengan medali tonal.
- **Grafik dashboard bergerak.** Bar tumbuh saat tampil dengan gradien dan ujung membulat, dan donut genre punya segmen membulat dengan jeda.
- **Haptik dan gerak menghormati pengguna.** Tick seleksi dan feedback tekan pegas ditambahkan, sementara pengaturan reduce motion dari OS tetap mematikan semua animasi.

## v8.9.6

Rilis perbaikan: tepi pemutaran, impor, privasi media, dan keamanan update diperketat, dan aksi CI dipin.

## Peningkatan

- **Berkas yang dibuka diputar di tempat.** Membuka berkas audio dengan Swara memutar lagu perpustakaan yang sudah ada, bukan menyalinnya lagi, dan impor bersama melewatkan hanya berkas bernama sama dengan ukuran sama.
- **Acak selalu mulai dari tempat baru.** Setiap tindakan acak kini lewat satu jalur yang memilih lagu pertama secara acak, bukan selalu mulai dari lagu pertama.
- **Previous mengikuti aturan umum.** Menekan previous di awal lagu pergi ke lagu sebelumnya, sedangkan menekan lebih lambat memulai ulang lagu saat ini.
- **Diagnostik menyembunyikan path perangkat.** Path penyimpanan dan URI konten diredaksi sebelum entri log disimpan atau dibagikan.

## Perbaikan bug

- **Lagu terakhir kini benar-benar berhenti.** Saat lagu terakhir berakhir dengan repeat mati, pemutaran jeda dan kembali ke awal, bukan melaporkan memutar dalam diam.
- **Repeat one menjaga ekornya.** Crossfade tidak lagi memotong detik terakhir lagu yang diulang, dan lagu yang masuk lewat fade tercatat di riwayat sesi serta melanjutkan dari posisi tersimpan.
- **Satu berkas hilang tidak lagi menghapus antrean.** Memulihkan sesi melewatkan berkas yang tidak bisa diputar dan menyimpan urutan asli maupun urutan acak.
- **Login Spotify selamat dari cold start.** Callback memuat client ID lebih dulu dan hanya menghapus state sekali pakainya setelah pertukaran berhasil.
- **Hanya split update yang bisa dipasang yang ditawarkan.** Updater tidak lagi mundur ke APK untuk arsitektur perangkat lain.
- **ID media tidak lagi membocorkan path berkas.** ID antrean Android Auto dan notifikasi kini hanya membawa ID lagu dan slot.
- **Update unduhan dicek sertifikatnya.** Installer hanya membuka APK yang ditandatangani kunci yang sama dengan aplikasi berjalan.

## v8.9.5

Rilis pemeliharaan kecil: error yang ditelan kini dijelaskan, dan tiga penjaga sumber menjadi tes perilaku.

## Peningkatan

- **Setiap error yang ditelan kini punya alasan.** Catch kosong dan handler onError kosong di seluruh aplikasi mencatat kegagalan atau membawa komentar singkat yang menjelaskan jalur best-effort, dan tes penjaga baru menolak yang diam.
- **Lebih banyak pemeriksaan menjalankan kode sungguhan.** Penyimpanan posisi lagu dan cascade hapusnya, penyimpanan profil EQ, dan envelope backup terenkripsi (error bertipe, batas KDF, format lama) diuji terhadap kode sungguhan, bukan teks sumber.

## v8.9.4

Rilis pemeliharaan: kelas string lama terakhir pindah ke berkas ARB, dan helper database dipecah menjadi berkas yang lebih fokus.

## Peningkatan

- **Semua teks UI berasal dari satu tempat.** Kelas string v5, v6 dan v8 lama sudah tidak ada; teks Inggris dan Indonesianya tinggal di app_en.arb dan app_id.arb, jadi terjemahan yang hilang tertangkap tes paritas.
- **Helper database dipecah lebih jauh** (riwayat mendengarkan dan agregat dasbor, pengaturan pemutaran dan posisi per lagu), dengan API publik yang sama.

## v8.9.3

Mulai lebih cepat dan memori lebih kecil, dengan kontrol yang lebih jelas untuk pembaca layar.

## Peningkatan

- **Lirik dimuat saat dibutuhkan, bukan saat mulai.** Pustaka terbuka tanpa mendekode lirik gzip setiap lagu; pemutar dan editor lirik membaca satu lagu saat perlu, dan pencarian lirik atau layar lirik hilang membacanya hanya saat dibuka.
- **Kontrol ikon saja diberi label.** Setiap tombol ikon di aplikasi kini punya tooltip terlokalisasi, jadi TalkBack menyebut fungsinya.
- **Pemeriksaan penting menjadi tes perilaku.** Logika state pemutaran, ekspor dan restore backup, serta evaluasi smart rule berjalan pada kode dan database sungguhan, bukan membaca teks sumber.
- **Helper database dipecah menjadi berkas fokus** (ekstra v8 dan riwayat metadata), dengan API publik yang sama.

## Perbaikan bug

- **Mengedit lagu tidak pernah menghapus lirik tersimpan.** Baris yang dimuat tanpa lirik mempertahankan teks tersimpan saat metadata disimpan; menghapus lirik di editor tetap menghapusnya dengan sengaja.

## v8.9.2

Lapisan penguatan dari audit baru: urutan push widget, keamanan database, pembaruan terverifikasi dan log error yang terbatas.

## Perbaikan bug

- **Push widget terbaru menang, lagi.** Tik tanpa perubahan tidak lagi membatalkan force push yang berjalan, dan push yang didahului tidak bisa menimpa state yang dicatat oleh push sesudahnya.
- **Chip tahun Wrapped tetap terbaru dulu** walau tahun berjalan belum punya pemutaran.
- **Database dari versi lebih baru ditolak, bukan diberi label ulang.** Membukanya gagal dengan pesan jelas, bukan diam-diam menurunkan versinya (yang merusak migrasi berikutnya) atau menghapus pustaka.
- **Blok migrasi berjalan berurutan versi.** v19 tidak lagi sebelum v17 dan v18, dan upgrade v2 ke v20 kini diuji.

## Peningkatan

- **Error tak tertangani dicatat lokal.** Error framework, platform dan zone masuk ke log berbatas ukuran (256 KB), dan Settings bisa membagikannya saat melaporkan masalah.
- **Pembaruan wajib punya digest terverifikasi dan host GitHub.** APK tanpa SHA-256 terbit, atau dari host asing, tidak pernah ditawarkan atau diunduh.
- **Dialog ekspor memperingatkan kata sandi cadangan kosong**: tanpa kata sandi, cadangan berupa teks biasa yang bisa dibaca.
- **Kebijakan privasi tersedia** (PRIVACY.md dan PRIVACY.id.md), ditautkan dari README dan bagian About.

## v8.9.1

Dua perbaikan kebersihan data dari audit yang sama.

## Perbaikan bug

- **ReplayGain tidak pernah menyajikan gain milik berkas lain.** Cache pemindaian kini dikunci id lagu sekaligus path, jadi id MediaStore yang dipakai ulang atau berkas yang diganti dipindai ulang alih-alih mewarisi nilai lama.
- **Riwayat metadata tetap terbatas.** Maksimal 100 baris per lagu disimpan, jadi batch organize dan rename tidak lagi menumbuhkan database selamanya.

## v8.9.0

Penguatan enkripsi backup, dan alat verifikasi yang bekerja pada backup terenkripsi.

## Fitur baru

- **Backup terenkripsi bisa diverifikasi.** Alat verifikasi mendeteksi envelope terenkripsi, meminta kata sandinya sekali, dan melaporkan jumlah lagu, playlist, serta lirik, alih-alih menyebut backup yang valid sebagai JSON tidak valid.

## Peningkatan

- **Biaya KDF ikut tersimpan di backup.** Envelope baru menyimpan jumlah iterasi PBKDF2-nya, dinaikkan ke 600000, sehingga biayanya bisa disesuaikan nanti tanpa membuat backup lama tidak terbaca. Format envelope pertama tetap terbuka dengan biaya aslinya, dan berkas yang dibuat jahat tidak bisa menuntut jumlah iterasi yang absurd.

## v8.8.8

Perbaikan lanjutan dari audit yang sama: kelancaran pemutaran dan hasil alat yang jujur.

## Perbaikan bug

- **ReplayGain tidak lagi menahan pemutaran.** Pemindaian tag pada putaran pertama berjalan di isolate latar, bukan memblokir UI thread sebelum lagu berbunyi atau saat crossfade. Error baca tidak pernah di-cache sebagai "tanpa tag".
- **Push widget terbaru yang menang.** Push yang tumpang tindih tidak bisa lagi selesai tidak berurutan dan meninggalkan widget menampilkan lagu atau antrean lama.
- **Tools melaporkan kegagalan.** Batch rename dan organize kini menyinkronkan ulang pustaka walau tulisan gagal di tengah, dan melaporkannya alih-alih mengklaim semua baris tertulis.
- **Relocate memeriksa hasilnya.** Tabrakan path atau berkas yang hanya ada di cache dilaporkan, tidak lagi diam-diam meninggalkan lagu hilang.

## v8.8.7

Perbaikan dari audit baru atas fitur yang ditambahkan setelah v8.6: keamanan backup dan satu crash editor.

## Perbaikan bug

- **Kata sandi backup yang salah ketik tertangkap.** Dialog ekspor meminta kata sandi dua kali dan menolak jika tidak sama, sehingga salah ketik tidak bisa mengganti backup terakhir yang baik dengan berkas yang tidak bisa dibuka siapa pun.
- **Smart collection selamat dari restore.** Kini diekspor bersama data v8 lain dan disisipkan kembali berdasarkan nama saat impor, jadi restore tidak lagi kehilangan semua aturan tersimpan.
- **Backup rusak tidak bisa membatalkan restore v3.** Nilai tak tepercaya diperiksa tipenya alih-alih di-cast, dan commit batch yang gagal tidak lagi melaporkan baris yang direncanakan sebagai berhasil.
- **Editor aturan tidak bisa assert pada aturan hasil impor.** Operator yang tidak cocok dengan field-nya diganti ke yang didukung saat editor dibuka.
- **Hapus smart collection kini meminta konfirmasi.**
- **Wrapped terbuka pada tahun terbaru yang punya data**, bukan tahun berjalan yang kosong di bulan Januari.
- **Layar Tools dan smart collection menampilkan error** alih-alih spinner yang macet saat pemuatan gagal.

## v8.8.6

Rilis patch dengan permukaan kegagalan dan perbaikan skala teks ekstrem.

## Perbaikan bug

- **Kegagalan transport kini bersuara.** Tombol pemutar dan mini player mencatat kegagalan dan menampilkan pesan, bukan gagal diam-diam.
- **Pengaturan tab tersimpan dengan jujur.** Kegagalan simpan pengaturan tab kini dilaporkan, bukan diam-diam kembali pada peluncuran berikutnya.
- **Teks besar muat di lebih banyak layar.** Tata letak Albums, Missing Art, Missing Lyrics, Label Manager, Spotify export, History, dan Edit Lyrics tidak lagi overflow pada skala teks terbesar.

## v8.8.5

Rilis patch dengan pengerasan tata letak teks besar.

## Perbaikan bug

- **Aktivitas mingguan muat di ukuran teks apa pun.** Ketujuh kolom hari kini berbagi lebar sama rata, bukan overflow pada skala besar.
- **Loader splash mengikuti wordmark.** Loader berada di bawah logo terukur pada setiap ukuran teks, bukan offset tetap.
- **Nama folder panjang menyusut.** Judul FolderSongs dielipsis di samping aksi sortir, bukan mendesaknya keluar.
- **Sapuan teks besar.** Label visualizer EQ, fallback header playlist, pesan dan roda lembar tidur, baris lirik sinkron, serta judul data pengguna yang panjang (playlist, album, artis, genre) kini muat pada skala teks terbesar.

## v8.8.4

Rilis patch dengan perbaikan audit layar besar.

## Perbaikan bug

- **Pindai folder menyimpan hasilnya.** Judul dan lirik hasil pengayaan dari pindai folder kini tersimpan, bukan dibuang saat muat ulang; pindai berhenti saat kena batas laju, dan ringkasannya membedakan selesai, berhenti, gagal, dan kena batas laju.
- **Tombol acak selalu melapor.** Kegagalan memulai acak kini menampilkan pesan kegagalan yang sama seperti Putar, bukan error tak tertangani.
- **Seleksi favorit tetap jujur.** Lagu yang dibatalkan favoritnya di tempat lain keluar dari seleksi, bukan mengejutkan saat difavoritkan ulang.
- **Tidak ada kedip skeleton saat segar.** Baru Ditambahkan, Paling Sering Diputar, dan dashboard mempertahankan isinya saat muat ulang; skeleton hanya tampil pada muat pertama.
- **Badge antrean istirahat saat jeda.** Baris lagu saat ini memakai batang animasi hanya saat diputar.
- **Mini player tumbuh bersama teks.** Judul panjang muat pada skala teks terbesar, bukan overflow.

## Peningkatan

- **Setup audio boot lebih cepat.** Preferensi loudness, enhancement, dan ReplayGain dimuat paralel.
- **Memori gambar rekap dilepas.** Gambar rekap yang diekspor dibuang setelah encoding.

## v8.8.3

Rilis patch dengan perbaikan audit mata segar.

## Perbaikan bug

- **Favorit notifikasi sampai ke pustaka.** Mengubah bintang dari notifikasi atau widget kini memperbarui daftar dalam aplikasi seketika.
- **Badge tidur bebas dari tombol antrean.** Label hitung mundur tidak lagi tergambar menimpa tombol berikutnya pada ukuran teks normal, dan terbaca ringkas (jam di atas satu jam, 99+ melewati sembilan puluh sembilan lagu).
- **Stepper tidur melangkah dari nilai sebenarnya.** Stepper durasi kini mengikuti durasi terlacak, bukan teks mentah, dan memenuhi target 48dp dengan label Increase dan Decrease.
- **Tidak ada overflow pada teks besar.** Filter pencarian, bilah sortir koleksi, dan hitungan sortir pustaka membungkus rapi pada teks 2x di layar sempit.
- **Sampul dikomposisi sekali.** Pembangunan kolase playlist bersamaan berbagi satu pekerjaan, penyegaran ubin tetap per playlist, dan inisial emoji pada nama tampil utuh, bukan rusak.

## v8.8.2

Rilis patch dengan putaran dependensi terakhir dan permukaan kegagalan seek.

## Peningkatan

- **Dependensi terkini.** http, provider, sqflite, image, dan permission_handler pindah ke rilis kompatibel terbaru, dengan lockfile disegarkan menyeluruh. permission_handler 13.x masih menunggu toolchain yang menyelesaikan compileSdk 37.
- **Kegagalan seek kini terlihat.** Seek yang gagal di pemutar kini tercatat dan memberi tahu, bukan diam-diam kembali tanpa penjelasan.

## v8.8.1

Rilis patch dengan perbaikan desain untuk koleksi, lembar sleep timer, dan badge pemutar.

## Peningkatan

- **Sampul playlist benar-benar tampil.** Header detail dan ubin koleksi kini menyegarkan tampilannya saat kolase selesai dibangun, bukan mempertahankan pencarian pertama. Tanpa art, header menampilkan gradien dari nama dengan huruf awal playlist dan jumlah lagu.
- **Lembar sleep timer dibangun ulang.** Mode berupa chip ringkas, preset 15/30/45/60 satu baris sama lebar, durasi khusus berupa input jam : menit : detik yang bersih, dan selesai lagu terakhir berupa switch.
- **Badge tidur kini tenang.** Hitung mundur di pemutar berupa pill tonal kecil di sudut tombol tidur, jauh dari ikon, bukan label oranye yang menimpanya.

## v8.8.0

Rilis minor dengan upgrade dependensi yang lama tertunda.

## Peningkatan

- **just_audio 0.10.** Pemutar kini berjalan di just_audio terkini dengan Media3 di bawahnya. Perilaku pemutaran tidak berubah.
- **audio_session 0.2.** Penanganan fokus audio pindah ke API terkini.
- **permission_handler 12.** Alur izin memakai major terkini; versi 13.x terbaru menunggu toolchain yang menyelesaikan compileSdk 37-nya.
- **file_picker terkini.** Pemilihan dan penyimpanan berkas memakai 13.x terbaru.

## v8.7.5

Rilis patch dengan perbaikan ronde penyempurnaan.

## Perbaikan bug

- **Kegagalan kini bersuara.** Verifikasi cadangan, aksi destruktif extras, ganti ikon aplikasi, berbagi diagnostik, pilih sampul kustom, dan atur ulang pengaturan pemutaran kini menampilkan pesan saat gagal, bukan diam saja.
- **Ganti ikon tanpa celah.** Ikon peluncur baru diaktifkan sebelum yang lama dimatikan, jadi layar utama tidak pernah kehilangan entri di tengah pergantian.
- **Kegagalan pindai media tetap aman.** Error pemindai setelah ganti nama atau tulis tag dicatat, bukan menggagalkan penulisan yang sudah selesai.

## Peningkatan

- **Internal lebih ramping.** Dua helper cadangan mati dihapus, dan perapi massal kini menghitung tiap lagu sekali.

## v8.7.4

Rilis patch dengan perbaikan dari audit regresi dan data tepi.

## Perbaikan bug

- **Badge tidur tetap di dalam baris.** Badge hitung mundur pada tombol tidur tidak lagi tergambar keluar layar atau menimpa tombol antrean pada ukuran teks besar; kini hanya menampilkan angka.
- **Abort crossfade mengenai player yang tepat.** Membatalkan fade setelah satu fade selesai kini menghentikan player standby yang sebenarnya, bukan menjeda lagu yang terdengar dan menyisakan trek kedua yang pelan.
- **Kegagalan crossfade terlambat dibatalkan bersih.** Kegagalan putar yang tiba setelah loop fade kini menghentikan flip, bukan beralih ke player yang diam.
- **Cadangan buatan tidak bisa menggagalkan impor.** Angka tak hingga pada pengaturan dan versi cadangan dilewati atau dianggap terlalu baru, bukan melempar error.
- **Cache dashboard lama dihitung ulang.** Cache berbentuk lama kini jatuh ke query baru, bukan macet di keadaan error.

## v8.7.3

Rilis patch dengan perbaikan baris pemutar dan perbaikan audit lapisan native.

## Perbaikan bug

- **Kontrol pemutar tetap satu baris.** Baris sekunder tidak lagi pecah ke tumpukan vertikal saat label lebar; kelima kontrol berupa tombol ikon satu garis, dan hitung mundur tidur tampil sebagai badge.
- **Ikon peluncur benar-benar berganti.** Kanal ikon kini membangun nama komponen dari nama kelas, jadi alias yang dipilih berlaku.
- **Ganti nama berkas jalan di Android 8.** Hasil dikirim lewat handler main looper, bukan executor API 28, dan setiap kegagalan provider kini menjawab future Dart alih-alih menggantungkannya.
- **Tidak ada efek audio bocor.** Efek native yang gagal saat setup dilepas, bukan dibiarkan setengah dibuat.
- **ReplayGain tetap milik lagunya sendiri.** Skip cepat tidak lagi menumpuk gain lagu sebelumnya, cache diindeks oleh id dan path, reload pengaturan menerapkannya kembali, dan tombolnya langsung berlaku ke lagu yang sedang diputar.
- **Tempat sampah menyimpan data per lagu.** Catatan, posisi, dan ReplayGain ikut berpindah lewat buang dan pulihkan, dan hapus permanen juga membersihkan tabel catatan.
- **Rule pintar tahan nilai buruk.** Angka tak hingga pada rule kini terbaca sebagai rule tidak didukung, bukan merusak layar koleksi.
- **Titik lewati tahan nilai korup.** Nilai lewati tak hingga pada pengaturan pemutaran tersimpan diabaikan, bukan melempar error.

## v8.7.2

Rilis patch dengan pemutar yang didesain ulang dan perbaikan dari audit pemutaran serta performa.

## Fitur baru

- **Tata letak pemutar lebih rapi.** Transport dipusatkan pada tombol putar/jeda besar. Acak, ulangi, favorit, sleep timer dan antrean ada di satu baris sekunder, dan menu More menyimpan sisanya.
- **Lembar sleep timer berbagian.** Preset cepat, durasi kustom dan jadwal harian dikelompokkan dalam bagian yang jelas.

## Peningkatan

- **Pop-up A-Z hanya huruf.** Gelembung tidak lagi mewarisi garis bawah dari gaya teks sekitarnya.
- **Sekali baca per kolom Song.** Song.fromMap membaca setiap kolom teks satu kali.
- **Tanpa rebuild label tidur saat menganggur.** Label tidur melewati rebuild saat tidak ada timer berjalan.
- **Indeks per id dipertahankan.** Patch baris di tempat tidak lagi membuang indeks id lagu.
- **Helper mati dibuang.** Helper folder yang tidak terpakai hilang dari scanner.

## Perbaikan bug

- **Judul mengikuti lagu berikutnya.** Jeda lalu berikutnya tidak lagi menyisakan judul lama saat lagu berikutnya diputar, karena future play() tidak lagi ditunggu.
- **Await yang sama di jalur resume dan crossfade.** Jalur resume dan loop crossfade tidak lagi menunggu future play.
- **Pembacaan MediaQuery di rel A-Z.** Rel membaca MediaQuery di didChangeDependencies, bukan initState.
- **Tata letak lembar tidur.** Assertion debug dan overflow teks 2x di layar kecil diperbaiki.

## v8.7.1

Rilis patch dengan sembilan perbaikan dari audit pemutaran dan pustaka.

## Perbaikan bug

- **Pemulihan dari trash membawa datamu.** Memulihkan lagu yang di-trash mengembalikan lirik tersinkron dan pengaturan pemutarannya.
- **Hapus massal permanen membersihkan semuanya.** Menghapus batch dari trash secara permanen juga membuang baris per lagu, bukan menyisakannya.
- **Watchdog resume memeriksa putaran yang benar.** Watchdog kini membandingkan generasi putar yang tertangkap, jadi tidak bisa bertindak atas permintaan putar yang basi.
- **Balapan langganan posisi.** Langganan dan pelepasan listener posisi diserialkan, jadi toggle cepat tidak lagi menyisakan listener ganda atau hilang.
- **Crossfade dimatikan di tengah fade.** Mematikan crossfade saat fade berjalan mengembalikan volume yang terdengar, bukan meninggalkannya teredam.
- **Urut ulang bobot shuffle.** Mengurutkan ulang bobot shuffle membatalkan crossfade yang sedang berjalan lebih dulu.
- **Lompat A-Z folder.** Lompatan menyertakan tinggi header, jadi daftar mendarat di huruf yang benar.
- **Pemindaian folder.** Batch pemindaian yang gagal tidak lagi membuat pemindaian folder macet.
- **Label merge duplikat.** Menggabungkan duplikat menyimpan label pertama, bukan yang terakhir.

## v8.7.0

Potongan berikutnya dari rancangan update: pemutaran yang mengingat, suara yang lebih pintar, editor lirik visual, dan rekap setahun.

## Fitur baru

- **Posisi per lagu.** Setiap lagu mengingat posisi berhentinya dan melanjutkan dari sana lain kali, bahkan setelah antrean berganti. Lagu yang selesai mulai dari awal, dan tombolnya ada di Pengaturan.
- **Profil EQ per folder dan genre.** Sematkan preset apa pun ke folder atau genre dari kontrol equalizer; profil otomatis berlaku saat lagu yang cocok mulai diputar. Folder menang atas genre.
- **ReplayGain.** Tag gain lagu dibaca sekali, di-cache, lalu diterapkan, jadi lagu yang keras turun ke level yang konsisten. Tombol di Pengaturan.
- **Editor LRC visual.** Editor lirik berwaktu layar penuh dengan playhead langsung, putar/jeda, lompat 5 detik, ketuk untuk menstempel, geser dan edit per baris, serta geser semua.
- **Swara Wrapped.** Rekap tahunan dari riwayat dengar: total waktu, lagu, artis, dan genre teratas, hari tersibuk dan jam favorit, dengan pemilih tahun.
- **Cadangan terenkripsi.** Kata sandi opsional melindungi cadangan dengan AES-GCM; cadangan lama tanpa enkripsi tetap bisa diimpor.
- **Mundur dan maju dari notifikasi.** Lompat 10 detik dari notifikasi media, tombol headset, dan Android Auto.
- **Progres dan favorit di widget.** Widget layar utama menampilkan bilah progres dan bintang untuk mengganti favorit lagu yang sedang diputar.
- **Rapikan massal.** Pembersihan pustaka sekali ketuk: merapikan judul, membuang nomor trek dan ekstensi berkas, serta mengganti artis dan album Unknown dengan nama folder, dengan pratinjau sebelum ditulis.
- **Koleksi pintar.** Simpan koleksi berbasis aturan di layar Koleksi dan buka kapan saja; dievaluasi saat dibuka, jadi daftarnya selalu terbaru.

## v8.6.0

Potongan berikutnya dari rancangan update: sampul playlist yang Anda pilih sendiri.

## Fitur baru

- **Pilih sampul playlist.** Pilih artwork lagu mana pun dari menu playlist dan itu menjadi sampulnya, dirender persegi 400 px. Kolase otomatis tetap menjadi default dan kembali lewat Atur ulang sampul.
- **Sampul pilihan selalu menang.** Tidak pernah ditimpa oleh rebuild kolase, dan bertahan setelah restart.

## v8.5.0

Potongan berikutnya dari rancangan update: statistik per lagu.

## Fitur baru

- **Statistik untuk setiap lagu.** Menu lagu kini membuka ringkasan berisi berapa kali lagu diputar, total waktu mendengarkan, tanggal terakhir diputar, dan grafik batang 30 hari. Dibaca dari indeks riwayat yang sudah ada, jadi tanpa izin baru, tabel baru, atau dependensi chart.

## v8.4.0

Potongan berikutnya dari rancangan update: gabungkan duplikat, dibangun di atas pencari duplikat dan trash yang sudah ada.

## Fitur baru

- **Gabungkan duplikat.** Satukan semua salinan dalam satu grup menjadi satu lagu dengan satu aksi. Playlist, riwayat mendengarkan, bookmark, favorit, rating, lirik, label dan pengaturan pemutaran digabung ke lagu yang dipertahankan, dan data yang sudah ada tidak pernah diturunkan.
- **Bisa dibatalkan sejak desain.** Salinan yang digabung pindah ke trash bersama payload-nya, jadi penggabungan bisa dipulihkan seperti lagu trash lainnya.

## v8.3.1

Potongan berikutnya dari rancangan update: lewati keheningan, di atas efek nada.

## Fitur baru

- **Lewati keheningan.** Pemutaran melompati bagian hening, membantu untuk podcast, rekaman live, dan audiobook. Toggle di Pengaturan; pilihannya disimpan dan diterapkan ulang di setiap lagu serta setelah restart.

## v8.3.0

Bagian pertama dari rancangan update besar: efek nada native di atas equalizer. Semua lokal, tanpa izin baru.

## Fitur baru

- **Penguat bass.** Efek BassBoost native pada sesi audio yang sama dengan equalizer, dengan slider di kontrol equalizer. Perangkat tanpa dukungan membiarkannya tidak aktif.
- **Spasialisasi.** Virtualizer native untuk citra stereo lebih lebar, dengan slider sendiri.
- **Reverb.** Preset reverb (Mati, Ruangan, Aula, Plate) diterapkan oleh DSP perangkat.
- **Disimpan dan diterapkan ulang.** Ketiga nilai bertahan dan menempel lagi di setiap sesi audio baru, jadi tidak hilang saat ganti lagu, crossfade, atau restart.

## Peningkatan

- **Satu sesi untuk semua efek.** Efek nada dipasang di semua tempat equalizer dipasang dan dilepas bersamanya, jadi tidak ada efek yang hidup melebihi sesi audionya.

## v8.2.5

Pass kinerja untuk jalur berat yang tersisa dari audit. Tanpa fitur baru.

## Kinerja

- **Restore backup menulis sekali.** Payload lagu v3 memuat semua bacaannya lebih dulu dan mengirim semua tulisan dalam satu batch, dengan toleransi error per baris, bukan delapan commit per lagu.
- **Pemindahan ke trash dibatch.** Memindahkan banyak lagu ke trash memuat baris payload lebih dulu dan menulisnya dalam satu batch, bukan sembilan query per lagu.
- **Scanner mengirim id.** Isolate pemindaian menerima kumpulan id, bukan salinan penuh setiap baris lagu yang tersimpan.
- **Migrasi v9 tidak lagi menghapus indeks yang dibuat ulang pada pembukaan yang sama.**

## Peningkatan

- **Kebijakan konflik restore tetap sama.** Nilai lokal tetap menang, dan bookmark tetap dideduplikasi serta dibatasi, kini diperiksa terhadap baris yang dimuat lebih dulu.

## v8.2.4

Perbaikan identitas backup: restore tidak bisa lagi menyatukan dua lagu berbeda.

## Perbaikan bug

- **Dua lagu tidak pernah menyatu menjadi satu identitas.** Pencocokan backup dulu menurunkan semua huruf path dan melakukan percent-decode, sehingga berkas yang hanya berbeda kapitalisasi, atau nama dengan escape seperti `%2F`, bertabrakan dan playlist, favorit, serta riwayat satu lagu menempel ke lagu lain. Kini path mempertahankan huruf dan escape aslinya, dengan fallback tanpa beda huruf hanya untuk backup lama yang ditulis dalam huruf kecil.
- **Path duplikat tidak lagi menimpa lagu sebelumnya** di indeks identitas; baris pertama menang secara deterministik.
- **Pratinjau restore memakai pencocokan yang sama dengan restore**, jadi backup yang akan cocok tidak lagi dilaporkan tidak cocok.
- **Pengaturan pemutaran folder dicari dengan huruf asli folder**, dengan fallback tanpa beda huruf untuk backup lama.

## v8.2.3

Penguatan skema dan restore dari audit migrasi. Tanpa fitur baru.

## Perbaikan bug

- **Kolom offset lirik yang hilang diperbaiki.** Upgrade v14 yang gagal bisa membuat `synced_lyrics.offsetMs` tidak pernah ada, memutus offset lirik dan ekspor backup; perbaikan saat buka database kini mencobanya lagi.
- **Kurva EQ kustom selamat dari restore.** Array JSON ter-decode sebagai `List<dynamic>`, jadi pemeriksaan `List<String>` lama diam-diam membuangnya. Angka yang direstore juga dinormalkan ke tipe yang dibaca masing-masing kunci.
- **Lirik yang diawali penanda `gz:` tidak lagi hilang** karena decode kedua.
- **Aturan smart playlist yang tidak valid tidak lagi mengosongkan playlist-nya.** Kriteria yang tidak didukung mempertahankan anggota saat ini.
- **Penulis snapshot tidak lagi balapan** pada nama berkas yang sama, build kolase bersamaan memakai berkas sementara unik, dan kolase tanpa sampul yang bisa di-decode jatuh ke ikon alih-alih menyimpan kotak abu-abu.
- **Impor M3U membaca lewat berkas platform yang dipilih**, sehingga pilihan tanpa path filesystem (Drive, SAF) tetap bekerja.
- **Kecepatan profil artis dipertahankan** saat mengedit gain atau nilai skip.

## v8.2.2

Patch korektnes setelah audit kedua: undo nyata untuk hapus duplikat dan tidak ada lagi kontrol yang diam-diam mati.

## Perbaikan bug

- **Hapus duplikat benar-benar bisa dibatalkan.** Restore kini memindai ulang dulu, sehingga berkasnya kembali dan snapshot mengikat ulang metadatanya alih-alih membuangnya sebagai tidak cocok.
- **Sampul lama tidak lagi menempel setelah edit tag.** Resolve yang sudah berjalan tidak bisa mengindeks ulang sampul yang sudah di-evict, dan error MediaStore sementara tidak lagi mem-blacklist lagu atau foldernya untuk sesi ini.
- **Rebuild smart playlist tidak saling menimpa.** Rebuild penuh dan rebuild statistik berbagi satu antrean, dan paging punya urutan total sehingga halaman tidak melewatkan atau menggandakan lagu.
- **Ekspor M3U tidak pernah menimpa berkas sebelumnya**, dan entri relatif diresolusi dari folder yang benar.
- **Slider gain pemutaran hanya menawarkan yang bisa diterapkan.** Gain positif diabaikan diam-diam karena volume dibatasi 1.0; rentangnya kini hanya pemangkasan (-12 sampai 0 dB). Mengangkat lagu pelan tetap tugas efek loudness.
- **Backup yang ditempel dibatasi ukurannya** seperti impor berkas.

## v8.2.1

Pass audit kedua: penguatan intent, restore backup yang lebih aman, dan lebih sedikit balapan di latar. Tanpa fitur baru.

## Perbaikan bug

- **Intent share tidak bisa lagi membuat aplikasi crash.** Item tanpa URI dilewati, dan intent eksplisit hanya mengimpor dokumen audio.
- **Import yang terputus tidak meninggalkan berkas rusak.** Salinan ditulis ke berkas .part dan baru diganti nama setelah sukses, jadi kegagalan tidak tampak seperti duplikat yang selesai nanti.
- **Kegagalan tulis MediaStore dilaporkan** sebagai import gagal, bukan sukses.
- **Restore backup tidak lagi menempelkan data ke lagu yang salah.** Riwayat dan pengaturan pemutaran dengan id lama yang tidak cocok dibuang, tidak pernah dikreditkan ke lagu lokal lain.
- **Pengaturan pemutaran folder berlaku setelah restore**: disimpan dengan path folder aslinya, bukan kunci huruf kecil.
- **Aturan playlist dipertahankan.** Aturan yang sudah ada menang atas backup, dan playlist berbasis aturan melewati restore anggota karena akan dibangun ulang.
- **Field backup yang rusak tidak lagi membatalkan seluruh import**, dan versi berupa string ditolak alih-alih diimpor sebagai backup kuno.
- **Ringkasan restore menghitung lagu yang tidak cocok** alih-alih mengklaim semuanya cocok.
- **Rebuild smart playlist yang gagal tidak lagi menandai restore yang selesai sebagai gagal.**
- **Pencarian pulih saat isolate-nya mati** alih-alih membiarkan pencarian menggantung selamanya.
- **Transisi equalizer dan loudness diserialkan**, jadi ganti lagu tidak bisa meninggalkan EQ terpasang di sesi yang sudah mati.
- **Aksi antrean di Quick Settings bekerja di Android 14+**, dan baris antrean widget punya id stabil yang unik.
- **Satu consent rename pada satu waktu**: permintaan kedua ditolak alih-alih membiarkan yang pertama menggantung.
- **Snapshot dibatasi** oleh satu batas yang sama saat dibuat, dipratinjau, dan direstore.

## Kinerja

- **Pengelompokan duplikat berjalan di isolate**, bukan di frame pertama layar.
- **Haystack pencarian dibangun bertahap sambil memberi kesempatan frame**, sehingga pustaka besar tidak bisa menahan satu frame.
- **Paging smart playlist punya urutan total**, sehingga halaman tidak bisa melewatkan atau menggandakan lagu saat pustaka berubah.

## v8.2.0

Pass native dan kinerja mendalam untuk fitur yang sudah ada, plus satu perbaikan crash dan penanganan audio focus yang benar.

## Perbaikan bug

- **Sleep timer tidak crash lagi.** Tombol mode memakai Expanded di dalam Wrap, yang melempar error saat layout di build release.
- **Perintah transport terbaru yang menang.** Tekan next dua kali cepat atau tap antrean tidak bisa lagi meleset satu lagu, dan perintah lama tidak bisa menggeser indeks antrean saat perintah baru berjalan.
- **Tautan playlist selamat dari pemindaian ulang.** Berkas hasil pindai yang sudah ada dengan id lain kini memperbarui baris itu, bukan menggantinya dan memutus entri playlist, riwayat, dan bookmark-nya.
- **Tidak ada seek A-B bertumpuk.** Hanya satu seek loop yang berjalan pada satu waktu.
- **Next di lagu terakhir mempertahankan loop A-B** alih-alih menghapusnya diam-diam.

## Peningkatan

- **Audio focus ditangani secara native.** Panggilan telepon, Asisten, dan aplikasi media lain kini menjeda atau meredam Swara, dan jeda sementara dilanjutkan setelahnya. Kehilangan permanen tidak pernah dilanjutkan, dan jeda manual saat panggilan dihormati.
- **Slider seek mengikuti jari.** Thumb tidak lagi melompat balik di antara seek yang dibatasi.
- **Umpan balik haptik** saat play/pause dan saat seek dilepas.
- **Sorotan lirik hanya menggambar ulang daftar lirik**, bukan seluruh layar pemutar.
- **Sheet sleep timer** berhenti membangun ulang tiap detik saat tidak ada hitungan mundur.
- **Slider pengaturan** menyimpan saat dilepas, bukan menulis preferensi dan mengacak ulang antrean di setiap tick geser.

## Kinerja

- **Tulis database dibatch:** hapus lagu massal, rebuild playlist, restore favorit, dan sisip antrean widget.
- **Indeks baru pada playlist_songs(songId)**, sehingga menghapus lagu tidak lagi memindai seluruh tabel tautan.
- **Eviksi cache sampul** hanya berjalan saat melebihi anggaran, tidak pernah dua kali bersamaan, alih-alih menghitung ulang folder setelah setiap unduhan.
- **Streak mendengarkan** hanya memeriksa hari yang dibutuhkan lewat indeks timestamp, bukan seluruh riwayat.
- **Cache dashboard** menyimpan id lagu, bukan baris penuh dengan lirik, jadi membuka ulang tidak lagi mendekode ribuan blob lirik.
- **Dropdown filter pencarian** dibangun sekali per perubahan pustaka, bukan setiap ketikan.
- **Insights dan pengaturan** memuat agregat secara paralel dan hanya membangun ulang bagian yang berubah.
- **Stream pemutar di-cache per pemutar yang terdengar**, jadi rebuild induk tidak berlangganan ulang.
- **Simpan resume diserialkan** dan hanya menulis kunci yang berubah, sehingga simpan lama tidak bisa menang dengan posisi basi.
- **Kerja per tick lebih kecil** saat pemutaran: pengaturan efektif dihitung sekali per lagu, dan jendela media session tidak lagi membangun seluruh antrean.

## v8.1.0

Rilis ekspor Spotify. Kedua jalur disertakan: ekspor berkas yang selalu bekerja offline, dan pembuatan playlist langsung bagi pengguna yang menghubungkan aplikasi Spotify miliknya.

## Fitur baru

- **Playlist Spotify dari lagu lokal.** Cocokkan tiap lagu lokal ke katalog Spotify, tinjau hasilnya dengan kotak centang, lalu buat playlist privat. Trek dikirim per batch 100, dengan progres dan langkah pencocokan yang bisa dibatalkan.
- **Ekspor berkas selalu tersedia.** Ekspor pilihan atau hasil pencocokan sebagai CSV atau JSON lalu bagikan, bahkan tanpa akun Spotify.
- **Client ID sendiri, hanya PKCE.** Masuk lewat Authorization Code dengan PKCE. Tidak ada client secret di aplikasi, dan token hanya di memori sehingga menutup aplikasi berarti keluar.
- **Terjangkau dari tempat lagu dipilih.** Buka dari menu playlist atau dari mode pilih banyak di pustaka.

## Peningkatan

- **Pencocokan bersifat hati-hati.** Judul saja tidak cukup. Hasil lemah tetap tidak dicentang, bukan diam-diam menambahkan trek yang salah.
- **Batas laju dihormati.** Pencarian diberi jeda, dan respons 429 menunggu jendela coba ulang dari server.

## Catatan

- **Terbuka: butuh akses akun.** Membuat playlist butuh akun Spotify, Client ID dari Spotify Developer Dashboard, dan internet. Pemilik aplikasi juga mungkin perlu Spotify Premium karena batasan mode pengembangan. Ekspor berkas dan pratinjau pencocokan tetap bekerja tanpa itu.

## v8.0.1

Patch kinerja kecil untuk alat v8. Tanpa fitur baru.

## Peningkatan

- **Pencapaian membaca satu jumlah** saja, bukan memuat semua id lagu.
- **Pendeteksian berkas hilang berjalan di isolate pekerja**, sehingga membuka layar alat tetap lancar pada pustaka besar.

## v8.0.0

Rilis fitur besar. Semua tambahan memakai data lokal dan izin yang sudah ada.

## Fitur baru

- **Catatan lagu.** Tulis catatan pribadi per lagu dari menu opsi.
- **Pencapaian.** Lencana lokal untuk jumlah lagu, rentetan, genre dijelajahi, dan target, ditampilkan di arsip mendengarkan.
- **Varian ikon peluncur.** Bawaan, Wave, dan Notasi, diganti lewat activity-alias native.
- **Widget per instance.** Tiap widget yang terpasang menyimpan jumlah lagu berikutnya dan gaya ringkas sendiri.
- **Pilihan aksi tile cepat.** Putar atau jeda, berikutnya, sebelumnya, atau buka aplikasi dari tile Pengaturan Cepat.
- **Tuning acakan.** Dua penggeser mengatur seberapa kuat lagu jarang dan belum lama diputar diutamakan.
- **Profil pemutaran per artis.** Gain dan trim per artis, diterapkan di bawah override lagu dan folder.
- **Preset antrean.** Simpan dan muat snapshot urutan putar bernama.
- **Lirik karaoke.** Lirik berwaktu besar dengan ketukan untuk mencap waktu dari pemutar.
- **Timer tidur sampai album atau daftar putar habis.** Melengkapi mode waktu, jumlah lagu, dan bedtime.
- **Layar alat v8.** Pratinjau ganti nama massal, ekspor paket cadangan, pindahkan berkas hilang, dan riwayat metadata.
- **Warna label.** Pilih warna untuk label pengguna.
- **Tinjauan mingguan dan bulanan, peta panas kalender, dan ekspor statistik JSON.**
- **Perintah suara untuk playlist dan folder.**
- **Nama cadangan dan perbandingan ukuran duplikat.**

## Peningkatan

- **Impor M3U sudah menampilkan pratinjau** lagu yang cocok, hilang, dan ambigu, jadi sengaja tidak diubah.
- **Lagu di tempat sampah mempertahankan alias jalur**, sehingga cadangan lama tetap menemukannya setelah rename atau pemulihan.

## v7.0.0

Rilis konsolidasi. Tanpa fitur baru. Fitur yang ada dibuat konsisten, dapat memulihkan diri, dan lebih ringan pada pustaka besar.

## Peningkatan

- **Satu aturan folder tersembunyi di semua tempat.** Dashboard, pemindai, pustaka, Auto DJ, dan Android Auto memakai predikat prefiks yang sama, termasuk perbedaan huruf.
- **Database memulihkan diri setelah upgrade gagal.** Tabel dan kolom yang hilang dibuat ulang saat dibuka, dan semua indeks yang hilang dibuat kembali.
- **Sampah dan hapus massal jadi satu transaksi dan satu rebuild**, bukan satu per lagu.
- **Pencocokan M3U O(N + entri)** dengan satu indeks nama berkas, bukan memindai seluruh pustaka per baris.
- **Lirik tidak lagi didekompresi setiap pustaka dimuat.** Baris pustaka dimuat tanpa kolom lirik dan layar yang membutuhkannya mengambil sendiri.
- **Pengaturan widget di-cache.** Push pemutaran tidak lagi membaca preferensi tiap kali.
- **Kurangi gerak diikuti** oleh transisi halaman lokal dan bilah A-Z.
- **Gabung label dan hapus favorit massal kini butuh konfirmasi**, dan gabung yang tidak valid ditolak di lapisan database.

## Perbaikan bug

- **Statistik dashboard tidak lagi berbeda dengan pustaka** soal folder tersembunyi.
- **Baris label dan alias jalur yatim dihapus** saat lagu dihapus atau masuk sampah.
- **Lagu dalam folder Android Auto dihalaman langsung di SQL**, sehingga biaya telusur tidak bertambah mengikuti ukuran pustaka.
- **Cabang migrasi kini berjalan sesuai urutan versi.**

## v6.0.1

Patch audit mendalam untuk fitur v6. Tanpa fitur baru.

## Peningkatan

- **Acakan adil berlaku di semua jalur.** Mengaktifkan acakan, acakan cerdas, atau acakan adil menyusun ulang urutan putar dengan aturan artis yang sama, tanpa mengganggu crossfade yang sedang berjalan.
- **Pratinjau pemulihan O(N)** dan mengikuti aturan kandidat tunggal dari import, bukan memindai semua lagu lokal per baris cadangan.
- **Riwayat mendengarkan menampilkan tiap lagu sekali** dengan urutan julianday, termasuk cadangan bertimestamp pendek.
- **Pencarian genre dan label di Android Auto tidak peduli huruf besar** untuk perintah suara.

## Perbaikan bug

- **Mode rating tertinggi diberi label yang benar**, bukan paling jarang.
- **Rating tetap ada setelah rename file** dan disinkronkan ke salinan antrean.
- **Acakan adil ikut dalam pengaturan cadangan** seperti flag pemutaran lainnya.
- **Folder yang dikecualikan tetap tersembunyi** di Semua Lagu, mode putar, lagu serupa, Auto DJ, dan Android Auto.
- **Mengganti nama label dengan nilai kosong diabaikan**, bukan menghapusnya dari semua lagu.
- **Ekspor CSV memakai nama berkas bertimestamp** dan jam teratas disembunyikan saat belum ada data.

## v6.0.0

Rilis fitur besar sepenuhnya offline. Semua berjalan dari data lokal, tanpa izin baru dan tanpa menulis ulang mesin audio.

## Fitur baru

- **Rating bintang.** Beri rating 1 sampai 5, hapus kapan saja, dan pakai rating dalam mode putar, Auto DJ, Android Auto, dan perintah suara.
- **Kelola label.** Ganti nama label secara global, gabungkan dua label, atau hapus label tanpa menyentuh lagu.
- **Acakan adil.** Opsi agar artis yang sama tidak berurutan.
- **Auto DJ dan mode putar.** Susun antrean dari lagu belum diputar plus lagu rating tinggi dan favorit, atau mulai dari terbaru dan paling tinggi ratingnya dari menu Pustaka.
- **Lagu serupa.** Saran lokal dari artis, genre, label, dan durasi, langsung dimasukkan antrean.
- **Arsip dan wawasan mendengarkan.** Deret harian, jam teratas, rentetan, riwayat terbaru, dan ekspor CSV.
- **Pratinjau pemulihan.** Lihat berapa lagu dalam snapshot yang cocok dengan pustaka ini sebelum diterapkan.
- **Kategori Android Auto lebih banyak.** Rating tinggi, label, dan riwayat per tanggal, plus perintah suara untuk belum diputar, rating tertinggi, berdasarkan label, dan genre.

## Peningkatan

- **Folder playlist serta tab Artis dan Genre sudah ada** dan sengaja tidak diubah.

## v5.1.2

Patch tata letak player berdasarkan masukan langsung. Tombol antrean terlihat lagi dan semua kontrol sekunder punya label yang bisa dibaca.

## Peningkatan

- **Kontrol player diberi label.** Lima aksi berukuran sama menampilkan ikon dan teks: favorit, timer tidur, A-B, antrean, dan Lainnya.
- **Tombol antrean kembali terlihat jelas**, tidak lagi tergusur oleh chip tanpa label.
- **Aksi yang jarang dipakai dipindah ke Lainnya.** Tambah ke playlist, penanda, kecepatan, dan riwayat sesi tersedia dari menu itu tanpa memenuhi player.
- **Bilah pilih banyak kini membungkus** di layar sempit, sehingga sampah dan tutup tetap terjangkau.
- **Riwayat sesi membuka lembar** yang mengikuti perubahan pemutaran dan menyediakan keadaan kosong serta aksi Hapus.

## Perbaikan bug

- **Jumlah lagu widget kini menerima 3 sampai 8**, tidak lagi diam-diam menjadi 5.
- **Lagu di tempat sampah tetap terhapus** setelah pemindaian perangkat, dan label tetap ada setelah pemulihan cadangan.
- **Telusur Auto menyembunyikan folder yang dikecualikan** pada daftar Belum Diputar dan Genre.
- **Pencapan lirik berwaktu menolak posisi lagu lain.**
- **Konfirmasi sampah massal tidak lagi mengulang jumlah lagu.**

## v5.1.1

Patch audit mendalam: fitur v5 yang ada diperbaiki dan dirampingkan, tanpa fitur baru.

## Peningkatan

- **Aksi massal diproses sekali jalan.** Pemberian label dan penandaan diputar kini menulis sekali dan membangun ulang UI sekali, bukan sekali per lagu.
- **Filter pencarian melihat seluruh pustaka.** Filter genre, tahun, dan label tidak lagi berhenti pada batas hasil pencarian biasa.
- **Telusur Auto lebih ringan.** Sampul tidak lagi memeriksa file di isolate UI, dan tiga kategori baru punya label sendiri.
- **Verifikasi cadangan berjalan di isolate pekerja** dan melaporkan isi berkas, bukan janji tentang pustaka lokal.
- **Layar Alat meng-cache agregat** sehingga membukanya dan menggeser slider widget tidak memindai riwayat tiap frame.

## Perbaikan bug

- **Riwayat pencarian memakai satu kunci**, sehingga chip dan aksi Hapus saling cocok.
- **Edit lirik berwaktu langsung menyegarkan player** yang sedang terbuka.
- **Resume timer tidur mempertahankan pilihan tunggu lagu selesai.**
- **Sampul khusus langsung menyegarkan pustaka dan player** serta mempertahankan ekstensi berkas asli.
- **Diagnostik bisa dibagikan dan dikosongkan**, dan layar Alat aman ditinggalkan saat pemulihan berjalan.

## v5.1.0

Rilis desain dan interaksi. Tidak ada fitur baru; layar yang ada menjadi lebih native, jelas, dan tenang.

## Peningkatan

- **Kosakat gerak bersama.** Satu set durasi singkat dan kurva melambat dipakai untuk perubahan ikon dan transisi kecil, dan animasi bersama ini mengikuti pengaturan sistem untuk mengurangi gerak.
- **Ikon putar, favorit, acakan, dan ulangi kini beranimasi** dengan skala atau fade singkat, bukan berpindah mendadak.
- **Keadaan kosong bersama.** Tempat sampah, diagnostik, dan daftar lain memakai satu komponen dengan ikon, judul jelas, dan aksi bila perlu.
- **Token desain.** Nilai spasi dan jari-jari kini ada di satu tempat dan dipakai komponen baru.
- **Umpan balik konsisten.** Tooltip dan semantics memberi label pada kontrol ikon dari v5, sehingga TalkBack dan pengguna pointer mendapat informasi yang sama.

## Perbaikan bug

- **Back prediktif dan Hero sampul bersama tetap berjalan** saat mikro-interaksi baru aktif.

## v5.0.0

Rilis fitur besar yang sepenuhnya offline. Kemampuan baru hanya menambah data dan tampilan lokal. Tidak ada yang dihapus tanpa validasi dan konfirmasi eksplisit.

## Fitur baru

- **Label pengguna.** Beri nama pada lagu, lalu saring berdasarkan label. Beri label banyak lagu sekaligus dari Pustaka.
- **Tempat sampah pustaka.** Menghapus lagu memindahkannya ke sampah lokal, dengan pulihkan atau hapus permanen berkonsirmasi.
- **Koleksi pintar.** Baru Ditambahkan dan Paling Sering bergabung dengan playlist aturan bawaan.
- **Pencarian lanjutan.** Saring hasil berdasarkan genre, tahun ditambahkan, dan label, ditambah riwayat query tersimpan.
- **Aksi massal.** Tandai sudah diputar, ekspor M3U, bagikan, dan pindahkan ke sampah dari mode pilih banyak.
- **Riwayat sesi.** Putar ulang lagu yang sudah diputar sesi ini dari player, tanpa membuang antrean saat ini.
- **Preset kecepatan.** Chip cepat 0.75x, 1x, 1.25x, 1.5x, dan 2x di panel kecepatan.
- **A-B dan timer tidur persisten.** Titik pengulangan dan timer aktif ikut state resume.
- **Editor lirik berwaktu.** Ketuk baris pada posisi putar untuk memberi cap waktu, lalu simpan LRC.
- **Nama file jadi tag.** Pratinjau pola `Artis - Judul` sebelum diterapkan.
- **Sampul khusus.** Pilih gambar dari aplikasi lain dan simpan secara privat untuk lagu tersebut.
- **Filter volume penyimpanan.** Tampilkan internal, kartu SD, atau keduanya, hanya berdasarkan jalur.
- **Laporan mendengarkan.** Deret harian, distribusi per jam, dan peta panas hari dalam minggu dari riwayat yang ada.
- **Target harian.** Atur target menit dan lihat progres hari ini di layar alat tambahan.
- **Verifikasi cadangan.** Uji kering cadangan dan lihat jumlah entri lagu, playlist, dan lirik yang terkandung.
- **Rincian penyimpanan.** Folder terbesar berdasarkan jumlah lagu.
- **Ekspor M3U.** Simpan pustaka atau pilihan dengan jalur absolut atau relatif.
- **Diagnostik.** Log aplikasi untuk kegagalan pemutaran dan pemindaian, bisa dibagikan sebagai teks.
- **Tata letak widget.** Pilih 3, 5, atau 8 baris lagu berikutnya dan gaya ringkas.
- **Telusur Android Auto.** Kategori Baru, Belum Diputar, dan Genre, dengan daftar genre per halaman.

## Peningkatan

- **Penghapusan pustaka dapat dipulihkan.** Aksi hapus kini menyiapkan baris di sampah sebelum data dihapus.
- **Snapshot widget mengikuti tata letak** sehingga 3, 5, atau 8 baris benar-benar dikirim ke launcher.

## Perbaikan bug

- **Tidak ada penghapusan otomatis baru.** Pemindaian dan boot tetap hanya membaca data tersimpan.

## v4.20.0

Rilis kelancaran native: jalur widget, sampul, dan notifikasi lebih ringan, tanpa fitur baru.

## Peningkatan

- **Push widget membangun satu pohon tampilan** untuk semua instance, memakai ulang sampul yang sudah didekode, dan mengikat ulang antrean hanya saat snapshot berubah.
- **Sampul tidak lagi memeriksa file di isolate UI.** Jalur yang berhasil didekode diingat dengan batas, dan pengosongan cache sampul juga menghapusnya.
- **Payload widget dan pembaruan sesi media diberi sidik jari**, sehingga perubahan favorit, acakan, kecepatan, dan trim tidak mempublikasikan ulang.
- **Geser pertama pada folder tanpa tag hanya memeriksa sekali**, bukan sekali per baris.
- **Putar semua memberi satu notifikasi**, dan pengulangan A-B tidak lagi mengganti widget berulang.

## Perbaikan bug

- **Pertanyaan pemulihan tidak lagi memblokir mulai dingin** karena pustaka dimuat lebih dulu.

## v4.19.0

Rilis persetujuan: tidak ada yang dihapus otomatis. Setiap tindakan merusak memvalidasi sasaran dan meminta konfirmasi eksplisit.

## Fitur baru

- **Pembersihan snapshot lama sesuai permintaan.** Snapshot tidak lagi dibuang diam-diam. Pengaturan menawarkan tindakan berkonsirmasi yang menghapus hanya yang tertua di luar lima yang disimpan.

## Peningkatan

- **Semua penghapusan meminta konfirmasi.** Anggota playlist, penanda, pengaturan pemutaran, pengeditan massal, penggantian lirik berwaktu, entri antrean, dan file snapshot kini bertanya lebih dulu.
- **Impor Bagikan menyimpan salinan yang gagal.** Salinan yang gagal membiarkan baris MediaStore tetap pending agar Bagikan berikutnya bisa memakainya, tanpa penghapusan file.
- **Hapus snapshot divalidasi.** Hanya snapshot yang dikenal dengan nama berkas yang sesuai yang boleh dihapus.

## Perbaikan bug

- **Pemindaian saat mulai dan segarkan tidak lagi memangkas lagu yang hilang.** Baris itu menyimpan favorit, playlist, dan riwayat sampai pengguna menghapusnya secara eksplisit.
- **Boot tidak lagi membersihkan cache metadata** tanpa persetujuan.

## v4.18.0

Rilis pemulihan besar: pustaka yang hilang bisa dipulihkan saat boot, penghapusan massal bisa dibatalkan, dan beberapa anomali pemutaran serta data diperbaiki.

## Fitur baru

- **Penawaran pemulihan saat boot.** Jika pustaka jauh lebih kecil daripada snapshot lokal terbaru, Swara bertanya sekali untuk memulihkan sebelum pemindaian awal menimpa data. Lima snapshot disimpan agar salinan sebelum kejadian tetap ada.
- **Urungkan penghapusan massal.** Menghapus duplikat kini menyimpan snapshot segar lebih dulu dan menawarkan Pulihkan di pesan hasil, sehingga data pustaka kembali dengan satu ketukan.

## Peningkatan

- **Cadangan menyimpan waktu putar terakhir.** Lagu Diputar Terbaru dan aturan pintar belum diputar tetap benar setelah pemulihan, dengan riwayat pendengaran sebagai cadangan.
- **Pemulihan cadangan bekerja untuk file SAF.** Cadangan yang dipilih dari aplikasi lain dibaca sebagai byte, tanpa bergantung pada jalur file.

## Perbaikan bug

- **Ulangi satu lagu tidak lagi lanjut ke lagu berikutnya** saat crossfade aktif.
- **Ketukan telusur Android Auto memutar lagu yang dipilih** saat acakan aktif.
- **Penulisan tag mencari baris MediaStore lewat jalur file**, sehingga id usang tidak mengubah file lain.

## v4.17.1

Patch keamanan data: impor Bagikan dan pemindaian pustaka tidak lagi menghapus lagu atau file karena kesalahan.

## Perbaikan bug

- **Impor Bagikan tidak pernah menghapus baris MediaStore yang sudah ada**, sehingga file yang sudah ada di perangkat tetap utuh meski namanya sama. Salinan yang terputus dilanjutkan dari baris pending-nya.
- **Pembersihan lagu hantu memerlukan hasil pemindaian hampir lengkap** dan menghapus maksimal 20 baris per pemindaian, sehingga hasil MediaStore yang sebagian tidak bisa memangkas pustaka.
- **Penghapusan duplikat memakai pemeriksaan durasi yang lebih ketat** sebelum menghapus baris yang dipilih, sehingga versi lain dengan tag sama tetap tersimpan.

## v4.17.0

Rilis gambar offline besar: sampul sidecar folder dipakai saat tag tersemat tidak ada, plus perbaikan keandalan akhir.

## Fitur baru

- **Sampul dari folder.** Saat lagu tidak punya sampul tersemat, aplikasi membaca `cover.jpg` atau `folder.jpg` dari foldernya lewat MediaStore lalu menyimpannya secara privat. Sampul tetap offline. Akses gambar diminta sekali saat pertama berjalan agar fitur ini bekerja juga di Android 13 ke atas.

## Peningkatan

- **Pencocokan suara mengecualikan folder tersembunyi di SQL** sebelum batas hasil, untuk perintah judul dan artis gabungan.
- **Baris antrean widget yang usang jatuh ke jalur file**, sehingga ketukan setelah perubahan antrean tetap memutar lagu yang terlihat.
- **File sidecar diperiksa sebelum disimpan**, sehingga gambar rusak ditolak dan tidak gagal pada setiap penggambaran ulang.

## Perbaikan bug

- **Kegagalan sampul MediaStore tidak lagi menyembunyikan sampul folder yang valid.**
- **Ganti lagu cepat tidak bisa menjalankan dua pembangunan ulang statistik putar sekaligus.**

## v4.16.1

Rilis patch setelah review: pembatalan crossfade, pencocokan suara, dan impor yang terputus ditangani dengan aman.

## Perbaikan bug

- **Lanjut di lagu terakhir saat crossfade menenangkan kedua player**, bukan meninggalkan audio ganda yang bergeser.
- **Perintah suara dengan artis dan judul mencocokkan kedua kolom dalam satu lagu.**
- **Impor yang terputus dengan beberapa baris bernama sama tidak menghapus file yang sudah selesai.**
- **Gagal membangun ulang statistik putar bisa segera dicoba lagi**, tanpa menunggu jendela pembatasan.

## v4.16.0

Rilis stabilitas besar: edge case pemutaran dan jalur panas pustaka besar diperbaiki, tanpa fitur baru.

## Peningkatan

- **Akses antrean konstan waktu.** Pembaruan notifikasi dan widget tidak lagi membangun seluruh urutan putar pada setiap kesempatan.
- **Playlist pintar statistik putar dibatasi frekuensinya.** Lagu yang berganti berturut-turut tidak membangun ulang semua playlist berbasis aturan.
- **Geser hapus memverifikasi jalur file.** Slot antrean yang usang tidak lagi menghapus lagu lain.

## Perbaikan bug

- **Lanjut di lagu terakhir dengan ulangi mati tidak lagi menghentikan pemutaran** setelah crossfade.
- **Lirik tetap mengikuti lagu pada crossfade ulangi satu lagu** karena pengikut lirik mengikat ke player baru.
- **Perintah suara dengan metadata artis dan judul memutar lagu yang disebut**, bukan kecocokan longgar dari ucapan.
- **Impor LRC mengubah lagu hanya setelah penulisan database berhasil.**
- **Impor MediaStore yang terputus tidak lagi memblokir Bagikan ulang** file yang sama.

## v4.15.0

Rilis widget besar: widget layar home kini menampilkan antrean lagu berikutnya yang bisa diketuk, tanpa dependensi atau izin baru.

## Fitur baru

- **Antrean berikutnya di widget.** Widget menampilkan hingga lima lagu yang akan diputar. Mengetuk baris memutar lagu itu dari antrean saat ini tanpa menghapusnya.

## Peningkatan

- **Baris antrean usang tidak bisa memutar lagu salah.** Setiap baris membawa slot antrean dan jalur file, dan keduanya harus masih cocok sebelum ketukan memutar.
- **Perubahan antrean menyegarkan widget** karena snapshot antrean menjadi bagian dari sidik jari status widget.

## v4.14.1

Rilis patch setelah review: impor audio dari Bagikan bekerja saat aplikasi sudah terbuka dan berlaku benar di berbagai versi Android.

## Perbaikan bug

- **Bagian yang dikirim saat Swara terbuka langsung diimpor**, tidak menunggu proses dimulai ulang.
- **Perangkat API 26 dan 27 menyelesaikan impor**, bukan menggantung pada API main-executor yang belum ada.
- **File hasil impor langsung muncul di pustaka yang berjalan** karena aplikasi dan callback memakai satu instance provider yang sama.
- **File duplikat dilaporkan sebagai terlewat**, bukan gagal, dan pengecekan duplikat hanya di folder impor Swara.
- **Hanya akses baca yang diambil dari izin Bagikan**, dan pengirim EXTRA_STREAM juga didukung.

## v4.14.0

Rilis integrasi native besar: file audio yang dibagikan aplikasi lain bisa diimpor ke pustaka offline tanpa izin pemasangan baru.

## Fitur baru

- **Bagikan audio ke Swara.** Mengirim satu atau beberapa file audio dari chat, browser, atau email menyalinnya ke `Music/Swara Imports`, memindai ulang pustaka, lalu melaporkan jumlah berhasil, duplikat, dan gagal.

## Peningkatan

- **File hasil impor berlaku seperti lagu pustaka biasa** karena menjadi baris audio MediaStore, sehingga favorit, riwayat, playlist, dan cadangan tetap bekerja.
- **Izin berbagi dipakai segera** dan tidak disimpan bila penyedia menolak izin jangka panjang.

## Perbaikan bug

- **Pesan ulang pemasangan yang lama tidak lagi menghalangi pesan berikutnya**, dan pesan biasa tetap saling menggantikan.
- **Pemeriksaan durasi snackbar tidak lagi salah mengira timeout pemutaran sebagai pesan panjang.**

## v4.13.1

Rilis patch setelah review: pemulihan cadangan lebih aman, aturan bawaan lebih andal, dan jelajah Android Auto konsisten.

## Perbaikan bug

- **Pemulihan cadangan tidak lagi mengubah playlist pilihan manual** bernama sama menjadi playlist pintar atau mengganti anggotanya.
- **Playlist bawaan tanpa aturan diperbaiki**, bukan dilewati selamanya, termasuk baris dari cadangan lama.
- **Halaman root dan folder tersembunyi Android Auto kini benar.** Folder tersembunyi atau turunannya tidak bisa dijelajahi dari mobil.
- **Perintah suara dengan metadata artis atau album bekerja** walau teks ucapan kosong.
- **Daily Mix menyegarkan kolase setelah diacak**, dan batas aturan tidak valid ditolak, bukan diam-diam menjadi tanpa batas.
- **Pembangunan ulang playlist saat pemutaran melewati pekerjaan yang tidak perlu** bila anggota tidak berubah.

## v4.13.0

Rilis besar untuk jelajah dan keandalan daftar putar: Android Auto lengkap dengan halaman dan pemutaran suara, plus perbaikan agar playlist pintar bawaan selalu dapat diandalkan tanpa dependensi baru.

## Fitur baru

- **Kategori terakhir dan halaman Android Auto.** Pustaka besar memuat 50 item per halaman, dan perintah suara seperti "putar artis" memutar lagu yang cocok tanpa mengganti antrean.

## Peningkatan

- **Playlist pintar bawaan selalu ada.** Instal baru dan playlist bawaan yang dihapus dibuat ulang, dan playlist bawaan yang diganti nama tetap mempertahankan aturannya.
- **Anggota playlist pintar mematuhi folder tersembunyi dan batas.** Aturan dengan batas mengembalikan jumlah lagu terlihat yang diminta.
- **Sampul playlist pintar diperbarui** setelah aturan diubah, segarkan manual, atau pustaka berubah.
- **Pemulihan cadangan menerapkan aturan dari cadangan** ke playlist pintar bernama sama sebelum anggota dibangun ulang.

## Perbaikan bug

- **Forgotten Favorites memasukkan lagi favorit yang belum pernah diputar.**
- **Editor aturan pintar menolak kondisi angka yang tidak valid**, bukan menyimpan nol diam-diam.
- **Gagal membangun ulang playlist saat pemutaran dicatat**, bukan memicu error tak tertangani.
- **Snackbar dengan aksi tetap tersedia** sampai snackbarnya sendiri ditutup.
- **Snapshot di pustaka kosong menyebut penyebab yang sebenarnya**, bukan mengatakan belum ada snapshot.

## v4.12.0

Rilis besar untuk daftar putar dan keandalan: playlist pintar berbasis aturan yang bisa diedit, plus perbaikan audit native terbaru tanpa dependensi baru.

## Fitur baru

- **Playlist pintar berbasis aturan.** Buat daftar putar, tentukan kondisi pada judul, artis, album, genre, favorit, jumlah putar, terakhir diputar, tanggal ditambahkan, atau durasi, lalu aplikasi menjaga anggotanya secara offline. Daily Mix, Unplayed, dan Forgotten Favorites bawaan kini menjadi aturan yang bisa diedit.

## Peningkatan

- **Aturan playlist pintar ikut cadangkan dan pulihkan.** Aturan masuk dalam payload v3 dan anggota dibangun ulang setelah impor.
- **Satu fungsi kanonik untuk jalur.** Normalisasi identitas cadangan tinggal satu util bersama, bukan dua salinan.

## Perbaikan bug

- **Keluar dari Search saat isolate mulai tidak lagi memicu error tak tertangani.**
- **Membuat snapshot di pustaka kosong kini menampilkan pesan**, bukan diam-diam tidak melakukan apa pun.
- **Hasil penulisan tag tidak lagi memakai pesan fallback yang menyesatkan**, dan antrean tetap diperbarui walau hanya database yang berubah.
- **Pembatalan dashboard terjadi setelah penulisan pemutaran**, sehingga lagu yang baru diputar langsung keluar dari daftar belum diputar.
- **Snackbar dengan aksi direset saat ditutup**, sehingga pesan berikutnya menggantikan, bukan mengantre.
- **Snapshot paksa dan otomatis tidak lagi bertabrakan** pada nama file yang sama.

## v4.11.0

Rilis data offline besar: snapshot lokal, penulisan tag ke file, dan beberapa perbaikan keandalan native tanpa dependensi baru.

## Fitur baru

- **Snapshot lokal.** Aplikasi menyimpan hingga tiga snapshot JSON terakhir di penyimpanan privat aplikasi, dibuat harian dan saat aplikasi ke latar belakang. Pengaturan bisa menampilkan, memulihkan, dan menghapusnya, serta menawarkan pemulihan sekali saat pustaka masih kosong.
- **Tulis tag ke file musik.** Layar Edit Metadata juga bisa menulis judul, artis, dan album ke MediaStore setelah persetujuan biasa. Jika OS menolak, perubahan pustaka tetap tersimpan dan pesannya menyatakan hal itu.

## Peningkatan

- **Rename di Android 10 memakai MediaStore langsung**, bukan metode yang baru ada di API 11, sehingga rename nyata bekerja di Android 10 dengan target SDK modern.
- **Dashboard dibatalkan saat pemutaran.** Menandai lagu sebagai diputar kini langsung membersihkan cache daftar belum diputar.
- **Normalisasi alias disatukan.** Identitas cadangan memakai satu fungsi kanonik, sehingga jalur dengan escape atau garis miring ganda tetap cocok setelah rename.
- **Siklus hidup isolate pencarian lebih aman.** Dispose saat startup membunuh isolate baru, bukan membiarkannya bocor.
- **CI menolak secret penandatanganan kosong**, bukan hanya yang hilang.

## Perbaikan bug

- **Snackbar dengan aksi tidak lagi disembunyikan** oleh pesan lain, sehingga tombol ulang pembaruan tetap tersedia.
- **Gagal migrasi alias v15 tidak lagi memecah ekspor cadangan.**
- **Lagu dashboard cache menyimpan semua kolom**, sehingga memutar dari peringkat cache tetap memuat lirik dan sampul.

## v4.10.0

Rilis besar untuk performa dan keandalan: isolate pencarian permanen, cache dashboard lengkap, cadangan yang mengenal nama baru, dan jalur native yang lebih aman tanpa izin atau dependensi baru.

## Peningkatan

- **Pencarian memakai satu isolate permanen.** Haystack disiapkan sekali per versi pustaka dan filter; setiap ketikan hanya mengirim teks kueri, sehingga mengetik tetap ringan di pustaka besar.
- **Kunjungan ulang dashboard memakai cache.** Ringkasan, grafik, daftar peringkat, filter lagu tersembunyi, dan entri lagu ringkas di-cache sepuluh menit dan dibatalkan dengan epoch pada setiap perubahan data.
- **Cadangan mengingat jalur lama hasil rename.** Skema v15 menyimpan identitas file sebelumnya sehingga cadangan sebelum rename tetap memulihkan tag, lirik, playlist, dan riwayat.
- **Snackbar tidak lagi menumpuk di mana pun.** Setiap pesan menggantikan pesan sebelumnya, berlangsung dua detik, dan bisa ditutup langsung.
- **CI menolak secret penandatanganan yang tidak lengkap.** Konfigurasi kunci sebagian menggagalkan build, bukan diam-diam menerbitkan APK bertanda tangan debug.

## Perbaikan bug

- **Rename di Android 10 tidak lagi memanggil metode API 30**, sehingga tidak crash atau menggantung saat diminta.
- **Gagal memperbarui pustaka setelah rename kini memuat ulang pustaka** dan melaporkan bahwa file tersebut sudah diganti nama.
- **Sampul lokal yang ada tetapi gagal dibaca jatuh ke sampul tersemat**, bukan membiarkan baris kosong.
- **Izin penyimpanan hanya diminta di Android 10 ke bawah**, sehingga pengguna scoped storage tetap mendapat permintaan persetujuan MediaStore yang benar.
- **Petunjuk pembaruan kini menjelaskan langkah cadangkan, hapus, pasang ulang, dan pulihkan** untuk berpindah dari instal bertanda tangan debug lama.

## v4.9.0

Rilis besar untuk kenyamanan dan keandalan: umpan balik singkat yang bisa ditutup, penggantian nama file nyata bila OS mengizinkan, dan tanda tangan rilis tetap agar pembaruan langsung berhasil.

## Fitur baru

- **Ganti nama file nyata.** "Ganti nama lagu" kini mengganti nama file musik di penyimpanan lewat MediaStore atau jalur file lama, lalu memperbarui pustaka dalam satu operasi. Jika OS menolak, aplikasi hanya mengubah judul pustaka dan memberitahunya dengan jelas.

## Peningkatan

- **Pesan tidak lagi mengganggu.** Semua snackbar berlangsung dua detik, memiliki tombol tutup, dan menggantikan pesan sebelumnya, bukan menumpuk.
- **Tanda tangan rilis dipin di CI.** Satu kunci didekode dari GitHub Secrets, sehingga pembaruan berikutnya memakai sertifikat yang sama.
- **Dialog pembaruan menjelaskan perpindahan sekali pakai.** Pengguna instal lama yang memakai tanda tangan debug melihat alasan satu kali uninstall sebelum pembaruan langsung bekerja.
- **Ketukan Android Auto mempertahankan antrean.** Item jelajah memutar lagu pilihan tanpa mengganti antrean saat ini.
- **Sampul pulih setelah cache dibersihkan.** Cover yang gagal dimuat mencoba lagi sampul tersemat, bukan tetap kosong.

## Perbaikan bug

- **Pembaruan dalam aplikasi tidak lagi gagal karena tanda tangan berubah** pada rilis setelah versi ini.
- **Nama file hasil penggantian bertahan setelah uninstall dan instal ulang** karena file nyata yang diubah, bukan hanya judul database.
- **ID antrean lama tidak lagi memutar lagu salah** setelah pengurutan ulang atau pemulihan dingin.

## v4.8.0

Rilis integrasi native besar: pohon jelajah Android Auto yang nyata dan baris lagu berikutnya di widget, tanpa izin atau dependensi baru.

## Fitur baru

- **Pohon jelajah Android Auto.** Daftar putar, folder, lagu, dan antrean saat ini bisa dijelajahi secara offline, dengan item yang bisa diputar ke lagu yang tepat.
- **Lagu berikutnya di widget.** Widget layar home kini menampilkan judul berikutnya sesuai urutan putar dan menyembunyikannya di akhir antrean.

## Peningkatan

- **ID antrean diverifikasi sebelum pemutaran.** Slot lama tidak lagi memutar lagu salah setelah pengurutan ulang atau pemulihan dingin; jalur file tetap menjadi sumber kebenaran.
- **Pengganti playlist mempertahankan urutan.** Playlist otomatis menulis posisi dalam satu transaksi dan menghapus duplikat anggota.
- **Penulisan offset lirik berurutan.** Nudge yang lambat tidak lagi masuk setelah atur ulang waktu.
- **Pemeriksaan sampul di-cache per jalur.** Sampul album dan playlist yang sama tidak mengulang I/O disk untuk setiap baris yang terlihat.
- **Tag yang dipulihkan hanya ditandai sudah dipindai bila ada tag yang benar-benar dipulihkan.**

## Perbaikan bug

- **Jelajah Android Auto sebelumnya kosong.** Handler media kini mengirim anak-anak nyata, bukan daftar kosong.
- **Judul antrean mengikuti bahasa aplikasi** di Android Auto dan layar kunci, bukan string Inggris yang ditulis tetap.

## v4.7.0

Rilis fitur dan performa: penanda bernama, atur ulang waktu lirik sekali ketuk, serta jalur cadangan dan pemutaran yang lebih ringan tanpa izin baru.

## Fitur baru

- **Label penanda bisa diganti nama.** Posisi putar tersimpan kini benar-benar bernama, bukan hanya menampilkan durasi.
- **Atur ulang waktu lirik.** Satu tombol menghapus koreksi tersimpan dan kembali ke offset asli file.

## Peningkatan

- **Ekspor cadangan dibatch.** Data tambahan per lagu dibaca sekaligus, bukan tiga query per lagu, sehingga pustaka besar jauh lebih cepat diekspor.
- **Identitas cadangan memakai indeks.** Pencocokan jalur dan nama file membangun satu tabel pencarian, bukan memindai semua lagu lokal per baris impor.
- **Playlist otomatis mengganti isi secara massal.** Satu hapus dan satu sisip menggantikan ribuan operasi serta notifikasi per lagu.
- **Widget tidak lagi berulang saat pemutaran.** Tick posisi biasa tidak lagi memicu pembangunan ulang widget setiap 1,5 detik.
- **Pencarian sampul melewati lagu yang sudah ada sampulnya.** Baris dengan sampul lokal atau jarak jauh tidak lagi meminta MediaStore saat guliran pertama.
- **Pembukaan database hangat melewati indeks yang sudah ada.** Sebelas pernyataan idempoten tidak lagi dijalankan setiap peluncuran.
- **Laporan impor memakai satu pesan.** Jumlah yang dipulihkan dan dilewati tidak lagi saling menutupi.
- **Tag yang dipulihkan mempertahankan penanda sudah dipindai.** Pemindaian metadata berikutnya tidak menimpa tag hasil cadangan.

## Perbaikan bug

- **Cadangan v3 yang hanya berisi lagu berhasil diimpor** alih-alih ditolak sebagai tidak ada yang cocok.
- **Jumlah metadata mencerminkan perubahan nyata.** Pustaka lokal yang sudah benar tidak lagi melaporkan metadata dipulihkan.
- **Ketukan penanda mengabaikan pergantian lagu** sehingga tidak menjerumuskan lagu baru ke posisi lagu lama.
- **Koreksi lirik yang tertunda sampai ke database** sebelum edit atau keluar, dan dicoba ulang jika penulisan gagal.

## v4.6.0

Rilis besar untuk data dan penyempurnaan native: cadangan dengan identitas stabil, lokasi simpan yang terlihat pengguna, dan pendalaman aksesibilitas tanpa izin baru.

## Fitur baru

- **Format cadangan v3.** Tag manual, lirik biasa, lirik sinkron, koreksi waktu, favorit, dan penanda dicocokkan lewat jalur file ternormalisasi dengan cadangan nama file dan durasi, sehingga pemulihan bekerja di perangkat lain meski id MediaStore berubah.
- **Simpan cadangan ke lokasi pilihan.** Tombol Simpan ke file kini membuka pemilih file sistem dan menulis ke lokasi yang Anda pilih, bukan folder privat aplikasi yang tidak terlihat di aplikasi Files.

## Peningkatan

- **Ringkasan cadangan melaporkan hasilnya.** Hasil impor kini menghitung lagu cocok, metadata, lirik, lirik sinkron, offset, dan penanda.
- **Kurangi animasi dihormati lebih luas.** Gambar dan kontrol pemutar, batang EQ, mini player, sakelar daftar, dan gulir lirik mengikuti pengaturan OS.
- **Peringkat album dashboard memakai indeks.** Indeks ekspresi julianday menghindari pemindaian seluruh riwayat pada setiap cache miss.
- **Waktu lirik dan penanda lebih tangguh.** Koreksi yang tertunda ditulis saat keluar atau ganti lagu, pemuatan lirik memakai generasi, dan penanda tetap terikat pada lagu yang membuka sheet.

## Perbaikan bug

- **Waktu lirik tidak lagi hilang** saat keluar cepat dari pemutar atau saat edit masuk selama pemuatan.
- **Edit lirik menyegarkan pemutar yang terbuka** sehingga tidak ada teks atau offset lama.
- **Daftar penanda tidak berkedip kosong** setelah simpan atau hapus, dan pergantian lagu dari notifikasi tidak menempelkan penanda ke lagu yang salah.
- **Mengimpor LRC yang sudah dikoreksi mempertahankan koreksi waktunya.**
- **Baris waktu lirik dan pengaturan notifikasi muat di 320dp dengan teks besar.**

## v4.5.0

Rilis fitur besar dan penyempurnaan native: waktu lirik tersimpan, file .lrc lokal, penanda lagu, dan statistik album, dengan dukungan aksesibilitas yang lebih dalam.

## Fitur baru

- **Koreksi waktu lirik tersimpan.** Geseran 100 ms disimpan per lagu, bertahan setelah restart, dan dihapus saat lirik baru diambil.
- **File .lrc lokal berfungsi offline.** Impor file sidecar dari editor lirik atau bagikan lirik sinkron yang tersimpan.
- **Penanda lagu.** Simpan hingga 20 posisi putar per lagu dan lompat ke posisi itu dari pemutar.
- **Album teratas di dashboard.** Album diurutkan berdasarkan waktu dengar 30 hari terakhir dari data riwayat yang sudah ada.

## Peningkatan

- **Teks aksesibilitas tidak lagi diperkecil di daftar.** Tinggi baris mengikuti skala teks efektif, bukan membatasi teks baris di 1.5x.
- **Kontrol pemutar muat di layar kecil.** Baris tombol membungkus dan memakai target sentuh 44dp di perangkat sempit.
- **Kontrol EQ muat dengan teks besar.** Label pita dan pembacaan gain mengikuti skala teks, dan visualizer ikut tumbuh.
- **Kurangi animasi lebih luas dihormati.** Teks marquee dan indikator berhenti beranimasi saat OS meminta animasi dikurangi.
- **Akses notifikasi bisa diperbaiki kemudian.** Penolakan tetap bisa diminta lagi dan Settings membuka pengaturan sistem bila diperlukan.

## Perbaikan bug

- **Widget layar home tidak lagi menunjukkan jam putar palsu** setelah aplikasi dimatikan, karena mulai ulang kini memaksa status jeda yang sebenarnya ke widget.

## v4.4.0

Rilis performa dan kualitas tampilan: mulai lebih cepat, teks default lebih mudah dibaca, dan kontras baik di kedua tema, tanpa fitur baru.

## Peningkatan

- **Mulai aplikasi tanpa tunggu buatan.** Floor boot 600 ms dan transisi yang lebih panjang dihapus, sehingga layar pertama lebih cepat muncul.
- **Pemulihan sesi dingin tidak memblokir frame pertama.** Antrean dan sumber audio dipulihkan setelah gate boot, sementara aksi eksternal tetap menunggu kesiapan.
- **Pekerjaan koleksi menunggu tabnya.** Layar koleksi tidak lagi menyinkronkan playlist otomatis dan mendekode kolase di frame pertama.
- **Database dibuka sekali.** Future inisialisasi yang di-memoisasi menghilangkan pekerjaan buka dan migrasi ganda saat mulai.
- **Skala teks mengikuti baseline normal.** Kecil 0.85, normal 1.0, dan besar 1.15, dengan migrasi sekali saat pembaruan yang mempertahankan pilihan lama.
- **Teks utama dan tab lebih mudah dibaca.** Judul lagu, album, koleksi, label grafik, label EQ, dan label tab kini memakai ukuran native yang lebih besar.
- **Tombol dan grafik kosong mengikuti tema.** Radius khusus dihapus dan cincin grafik kosong memakai warna netral di kedua tema.

## Perbaikan bug

- **Teks tema gelap tidak lagi hitam.** ThemeData kini mengambil warna teks dari skema warna aktif, bukan tema kustom yang terbalik.
- **Pembaruan lirik mempertahankan metadata manual.** Judul, artis, album, dan cover yang diedit pengguna tetap tersimpan setelah ambil lirik.
- **Backoff metadata tidak membuang satu batch.** Saat menunggu batas laju, batch yang sama dicoba lagi, bukan dilewati.
- **Impor M3U menyelesaikan jalur relatif.** Segmen titik dinormalisasi dan nama playlist ganda mendapat akhiran angka.
- **Slider EQ mengikuti preset aktif.** Membuka equalizer dari layar lain tidak lagi menampilkan kurva lama.
- **Angka dashboard ikut diperbarui.** Entri putar baru langsung membatalkan cache agregat.
- **Pesan lirik diterima untuk baris sinkron.** Hasil yang hanya memiliki lirik sinkron tidak lagi dilaporkan tidak ditemukan.

## v4.3.2

Rilis stabilitas: perbaikan temuan audit mendalam pada pemutaran, backup, dan performa, tanpa fitur baru.

## Peningkatan

- **Alat cache cover tetap ringan.** Mengukur dan membersihkan cover tidak lagi mendekompresi semua lirik, dan pembersihan juga menghapus referensi cover jarak jauh agar cache tidak langsung penuh lagi saat digulir.
- **Daftar lagu mempertahankan urutan stabil.** Penjelajahan per halaman tidak lagi mengubah urutan secara diam diam setelah 60 detik.
- **Pencarian cover memakai satu klien MediaStore.** Guliran pertama pada pustaka besar melakukan lebih sedikit inisialisasi native.
- **Tile Quick Settings melepaskan callback controller** ketika sesi media ditangguhkan.

## Perbaikan bug

- **Antrean kosong benar-benar menghentikan audio.** Play all pada daftar kosong dan penghapusan lagu terakhir kini menghentikan kedua player, sehingga tidak ada lagu yatim yang tetap berbunyi.
- **Lanjut putar setelah buka ulang mengembalikan suara.** Putaran pertama setelah aplikasi dibuka kembali memasang ulang equalizer dan loudness, tidak terdengar kering sampai lagu berikutnya.
- **Seek dari notifikasi langsung tersimpan.** Seek dari notifikasi atau Android Auto kini menjaga crossfade dan menyimpan posisi seketika.
- **Sesi media menyoroti lagu yang tepat.** Indeks antrean dibatasi saat jendela antrean masih diperbarui, dan aksi kustom mengirim satu pembaruan, bukan dua.
- **Crossfade melepaskan callback efeknya.** Player siaga tidak menyimpan listener setelah dilepas, dan volume trim per lagu diterapkan kembali ke player yang benar setelah pengaturan dimuat ulang.
- **Penghapusan lagu di playlist langsung terlihat.** Lagu yang dihapus tidak lagi tertinggal di layar sampai halaman dibuka ulang.
- **Pemulihan backup melaporkan hasil yang benar.** Playlist yang sudah ada dianggap no-op yang sah, bukan kegagalan, dan waktu putar yang dipulihkan tidak bergeser ke jam yang salah.
- **Scan gagal tetap bisa diulang.** Scan perangkat yang ditolak atau gagal tidak lagi memblokir scan otomatis selama 30 menit.

## v4.3.1

Rilis stabilitas: perbaikan regresi tampilan dan fungsi yang dilaporkan setelah v4.0, tanpa fitur baru.

## Perbaikan bug

- **Splash tidak lagi menampilkan dua logo berbeda.** Splash Flutter kini memakai glyph panpipe krem polos yang sama dengan splash native, jadi pergantiannya mulus.
- **Glyph tidak lagi tergambar di seluruh aplikasi.** Background khusus splash menjaga background jendela tetap navy polos setelah mulai dan di perangkat lawas.
- **Onboarding tidak crash di frame pertama.** Indikator halaman kini menjaga controller sebelum PageView terpasang, dan lompat ke halaman tersimpan ditunda sampai siap.
- **Teks onboarding bisa digulir** pada ukuran aksesibilitas besar, tidak terpotong di layar kecil.
- **Sheet equalizer dalam aplikasi bisa digulir.** Semua preset, slider, dan tombol simpan bisa dijangkau di HP biasa.
- **Status loudness dan favorit diperbarui** setelah pulih backup dan dari aksi notifikasi.
- **Tipografi dan ukuran tombol native dikembalikan.** Ukuran teks Material 3 dan tinggi tombol bawaan menggantikan override ringkas yang membuat tampilan terasa sempit.

## v4.3.0

Android Auto lengkap dengan pemutaran dari daftar, plus mode pencarian offline baru dan perbaikan audit.

## Fitur baru

- **Cari berdasarkan lirik.** Filter Lirik baru mencocokkan teks tersimpan yang sudah dibersihkan dari timestamp, sehingga satu baris yang diingat bisa menemukan lagunya tanpa koneksi.

## Peningkatan

- **Android Auto bekerja sampai akhir.** Mengetuk lagu di Auto, Wear, atau Assistant kini memutarnya lewat `playFromMediaId` dengan slot id yang sama seperti antrean lokal.
- **Klien media eksternal bisa tersambung.** Izin tingkat signature dihapus dari layanan media dan penerima tombol agar Android Auto dan Wear bisa bind.
- **Label notifikasi mengikuti bahasa.** Acak dan ulang kini terlokalisasi seperti tidur dan favorit.

## Perbaikan bug

- **Pengaturan pemutaran hasil pulihan diverifikasi.** Id lagu dari backup dicek terhadap pustaka lokal sebelum gain atau lewati diterapkan, mencegah override ke lagu lain.
- **Preset EQ pabrik berlaku setelah pulih backup.** Rock, Jazz, dan preset bawaan lain langsung terdengar.
- **Favorit dari notifikasi bertahan saat start dingin.** Aksi menunggu pemulihan pemutaran sebelum mengubah lagu saat ini.

## v4.2.0

Integrasi native baru plus audit mendalam pada pemutaran dan pemulihan.

## Fitur baru

- **Android Auto.** Swara dideklarasikan sebagai aplikasi media untuk Android Auto, sehingga pencarian dan kontrol pemutaran bisa dipakai dari mobil lewat MediaSession yang sudah ada.
- **Aksi kustom di notifikasi.** Notifikasi media kini punya timer tidur 15 menit dan tombol favorit di samping kontrol acak, ulang, dan transport yang sudah ada.

## Peningkatan

- **Kurva EQ bernama tetap ada setelah restart.** Gain preset aktif diresolve dengan benar saat start dan setelah pemulihan backup, lalu langsung sampai ke DSP.
- **Pengaturan pemutaran langsung berlaku.** Mengedit gain lagu atau memulihkan backup kini memperbarui pemutar yang terdengar tanpa menunggu lagu berikutnya.

## Perbaikan bug

- **Crossfade yang dibatalkan mengembalikan volume.** Mematikan crossfade, membuat loop A-B, atau mengubah antrean saat fade tidak lagi membuat suara pelan.
- **Pemulihan saat start memakai trim tersimpan.** Lagu yang dipulihkan diresolve ulang setelah antrean dibangun.
- **Membatalkan pembaruan bukan error.** Snackbar kegagalan tidak muncul setelah Batal ditekan.
- **Jumlah pemulihan jujur.** Favorit yang sudah aktif tidak dihitung sebagai favorit baru.
- **Peta per pemutar tetap terbatas.** Trim dan flag sesi efek dihapus saat pemutar crossfade dilepas.

## v4.1.1

Rilis optimasi: fitur yang ada lebih cepat dimuat, lebih mulus digulir, dan lebih native, tanpa fitur baru.

## Peningkatan

- **Pustaka dimuat dengan memori lebih sedikit.** Lirik terkompresi didekode di isolate dari peta id-ke-teks ringkas, bukan dengan menyalin seluruh tabel lagu dua kali.
- **Pengaturan bereaksi secukupnya.** Bagian pemindaian pustaka hanya memantau enam kolom yang dipakai, sehingga pemindaian metadata tidak membangun ulang seluruh pohon Pengaturan.
- **Status EQ langsung.** Label Aktif/Tidak tersedia mengikuti kondisi DSP sebenarnya saat Pengaturan terbuka.
- **Sampul ditulis tanpa fsync.** Ekstraksi sampul tidak lagi memaksa sinkronisasi disk per lagu, mengurangi tersendat saat gulir pertama.

## Perbaikan bug

- **Izin pemasangan tidak buntu lagi.** Setelah izin memasang aplikasi diberikan, aksi Coba lagi memasang APK yang sudah terunduh; pemasangan sukses menghapus berkas cache.
- **Batal tidak menutup rute tambahan.** Handler Batal pada dialog pembaruan dijaga dan tidak lagi melaporkan pembatalan pengguna sebagai kegagalan.
- **Error impor lebih tepat.** Backup rusak tidak lagi mengklaim tidak ada lagu yang cocok.
- **Prompt izin menunggu transisi intro.** Tidak lagi menimpa perpindahan splash.
- **Chip kecepatan pemutar memenuhi target 48 dp** dan sejajar dengan kontrol di sekitarnya.

## v4.1.0

Update besar: pengaturan pemutaran per lagu dan per folder, plus backup preferensi lengkap, dengan audit native mendalam lain.

## Fitur baru

- **Pengaturan pemutaran per lagu dan per folder.** Atur penyesuaian volume dan titik lewati intro/outro untuk satu lagu, atau tentukan default folder yang diwariskan. Override tetap ada setelah pemindaian ulang dan langsung berlaku.
- **Backup preferensi.** Preset EQ bernama, kurva aktif, crossfade, kecepatan dan pitch, tema, serta preferensi pemutaran lain kini ikut dicadangkan dan bisa dipulihkan langsung dari file JSON di Pengaturan.

## Peningkatan

- **Ubin Quick Settings lebih mudah ditemukan.** Pengaturan menjelaskan cara menambahkannya, dan ubin menyambung ulang otomatis jika layanan pemutaran dimulai ulang.
- **Kurva EQ bernama tetap terpisah.** Mengedit kurva tersimpan tidak menimpa kurva Custom standalone, dan memilih ulang kurva tersimpan mempertahankan edit Anda.
- **MediaSession menyoroti lagu yang benar.** Item antrean aktif diterbitkan ulang bersama jendelanya, sehingga pengontrol eksternal tidak pernah menunjuk lagu yang salah.

## Perbaikan bug

- **Hentian timer tidur tidak memutar lagu tambahan.** Jeda tidur yang tertunda membatalkan crossfade sebelum lagu berikutnya masuk.
- **Rute dan volume jeda konsisten.** Semua penulisan volume lewat satu rantai yang sadar trim, termasuk penghentian tidur dan pemutar standby.
- **Backup versi lama tetap bisa dipulihkan.** Pemeriksaan versi kini menerima format lama, bukan menolak semua backup v1.

## v4.0.0

Rilis mayor: intro yang lebih halus dan mulus plus dua fitur baru yang terasa native, didukung audit mendalam pada pemutaran dan cache.

## Fitur baru

- **Preset EQ bernama.** Simpan, beri nama, panggil, ganti nama, dan hapus beberapa kurva 5 band. Preset aktif tetap ada setelah restart dan preset pabrik tidak berubah.
- **Ubin pemutaran Quick Settings.** Putar dan jeda dari panel notifikasi Android dengan judul serta status lagu langsung. Ubin berbicara langsung ke MediaSession dan tetap bekerja saat aplikasi di latar belakang.

## Peningkatan

- **Intro tanpa sambungan.** Mark tampil sejak frame pertama, splash native melakukan crossfade ke sana, dan satu gate langsung memudar ke Home atau onboarding tanpa spinner polos.
- **Gerak halus dan ramah aksesibilitas.** Animasi masuk memakai transformasi paint-only, reduce-motion dipatuhi di semua tempat lewat satu helper, dan onboarding punya titik kontinu, tata letak responsif, serta progres halaman yang tetap setelah tombol Back.
- **Izin setelah intro.** Prompt izin audio dan notifikasi ditanyakan sekali setelah onboarding, tidak pernah menimpa animasi splash.

## Perbaikan bug

- **Colokan headset ditangani sekali.** Perubahan rute lewat satu jalur jeda paksa, sehingga UI dan widget tetap sinkron dan tidak bisa resume di belakang timer tidur yang sudah berjalan.
- **Jeda dari notifikasi tidak dibatalkan fade.** Jeda atau berhenti eksplisit kini memaksa jeda walau fade manual sedang berjalan.
- **Pengaturan crossfade tetap ada setelah restart.** Flag aktif kini disimpan seperti preferensi pemutaran lainnya.
- **Bersihkan cache sampul menghapus semuanya.** Sampul remote, indeks memori, dan image cache ikut dihapus bersama sampul tersemat.
- **Pemindaian massal mematuhi jeda API.** Batch paralel menunggu saat 429 sebelum lanjut, bukan menghujani layanan.

## v3.12.3

Rilis audit: sisa celah kebenaran, aksesibilitas, dan desain pada fitur yang ada ditutup, tanpa fitur baru.

## Peningkatan

- **Skala tipografi bersama.** Tema teks Material 3 ringan kini mendefinisikan judul, subjudul, dan caption, dan kartu memakai radius 16 dp bersama.
- **Status proses lebih jelas.** Pencarian menampilkan bilah progres, penghitung duplikat menyatakan sedang memuat, dan error riwayat menyediakan tombol Coba lagi.
- **Kontrol lebih mudah diakses.** Tombol ikon yang tersisa punya tooltip terlokalisasi, toggle visibilitas tab menampilkan status centang, dan sampul album mengumumkan aksi Lihat lirik.
- **Grafik mengikuti tema.** Palet grafik dashboard, kartu streak, dan titik status kini mengikuti skema warna aktif.

## Perbaikan bug

- **Izin diingat setelah prompt selesai.** Permintaan yang gagal tidak lagi menekan prompt pada peluncuran berikutnya.
- **Pembaruan tidak bisa dimulai dua kali.** Aksi About dijaga dan dinonaktifkan saat pengecekan atau unduhan berjalan, dan Batal langsung menutup dialog.
- **Hapus massal melaporkan hasil nyata.** Lagu yang gagal dihapus tetap ada di pustaka dan tidak dihitung sebagai terhapus.
- **Centang timer tidur berubah sekali.** Handler ketukan bertingkat tidak lagi saling membatalkan, dan kedua mode meneruskan pengaturan ke pemutar.
- **Detail dan pembaruan gagal dengan aman.** Detail lagu tahan terhadap file terhapus dan error database, dan pembaruan tanpa laporan ABI tidak menebak APK yang salah.

## v3.12.2

Rilis desain dan pemolesan: layar yang ada mengikuti token Material 3 aplikasi dan interaksi terasa lebih halus, tanpa fitur baru.

## Peningkatan

- **Warna mengikuti tema.** Status error, kontrol nonaktif, dan ikon keadaan kosong memakai peran `colorScheme`, sehingga tampilan mengikuti aksen pilihan dan tetap benar di tema gelap serta AMOLED.
- **Bottom sheet seragam.** Semua sheet memakai bentuk 24 dp bersama, bukan override 20 dp per layar, dan ikon centang aksen berganti hitam/putih agar kontras.
- **Bilah sistem mengikuti tema.** Warna serta kecerahan ikon status bar dan navigation bar mengikuti tema terang, gelap, atau AMOLED setelah splash selesai.
- **Gerakan lebih halus.** Geseran dismiss yang pendek kini kembali dengan animasi, antrean menggulir ke lagu yang diputar, dan indikator playing turun perlahan saat jeda.
- **Kontrol diberi label.** Menu overflow dan tombol berikon kini punya tooltip terlokalisasi untuk TalkBack.

## Perbaikan bug

- **Urutan playlist tetap benar setelah diurut ulang.** Aksi geser mengganti daftar sumber, sehingga baris cache tidak menampilkan urutan lama atau menulis urutan salah pada geseran kedua.
- **Edit massal melaporkan hasil yang benar.** Penulisan database yang berhasil tidak lagi dilaporkan gagal saat pemuatan ulang pustaka error.
- **Kegagalan clipboard ditangani.** Menyalin atau menempel backup menampilkan umpan balik, bukan error async yang tak tertangani.
- **Saran pencarian dan timer tidur lebih baik.** Mengetuk saran pencarian langsung memakai teks tersebut, dan roda timer tidur tidak lagi bertarung dengan geseran sheet.

## v3.12.1

Rilis optimasi: fitur yang ada jadi lebih ringan, lebih lancar, dan lebih native di Android, tanpa fitur baru.

## Peningkatan

- **Antrean besar tetap responsif.** Hapus Up Next membuang ekor dalam satu operasi, menyimpan antrean sebagai playlist memakai satu sisipan massal, dan MediaSession hanya mempublikasikan jendela 40 lagu, bukan seluruh pustaka.
- **Dashboard dan pemindaian duplikat lebih hemat.** Dashboard membaca ringkasan lagu ringan dan mengambil baris lengkap hanya untuk lagu di peringkat, sementara hitungan duplikat mengirim kolom ringkas ke isolate tanpa lirik tiap lagu.
- **Navigasi native di semua halaman.** Halaman turunan memakai route Material standar dengan transisi Android bersama, bukan geser horizontal ala iOS. Area sentuh minimal 48 dp dan bilah sistem saat splash mengikuti warna navy.
- **Sampul album dihitung sekali.** Lagu sampul per album dipilih saat pengelompokan dibangun ulang, bukan lagi untuk setiap kartu yang terlihat pada setiap frame.

## Perbaikan bug

- **Menghapus lagu yang sedang diputar saat jeda tidak memutar file lama.** Sumber lagu pengganti dimuat dari awal sebelum pemutaran bisa dimulai.
- **Kegagalan pemulihan saat start tampil.** Pemulihan pemutaran yang gagal ditampilkan sekali, bukan dianggap sudah pernah dilihat.
- **Simpan antrean menangani nama ganda sebelum membuat.** Playlist dimuat sebelum pengecekan nama, sehingga nama yang sudah ada mendapat akhiran, bukan gagal disimpan.
- **Kolom database rusak tidak menyembunyikan lagu.** Kolom opsional bertipe bukan string menjadi null alih-alih melempar error di `Song.fromMap`.
- **Kegagalan async tidak mengganggu.** Siaran sesi efek punya batas waktu, penulisan preferensi dijaga, dan dialog pembaruan hanya ditutup jika masih terbuka.

## v3.12.0

Rilis audit mendalam dan fitur baru: data pustaka aman saat pemindaian ulang, pemutaran tetap sinkron, dan hadir alat DSP, backup, serta playlist otomatis baru.

## Fitur baru

- **Normalisasi kenyaringan.** `LoudnessEnhancer` bawaan mengangkat bagian yang pelan dengan target +6 dB; sakelarnya ada di Pengaturan dan diterapkan ke setiap sesi audio baru.
- **Playlist otomatis Forgotten Favorites.** Favorit yang tidak diputar selama 90 hari (atau belum pernah) dikumpulkan ke playlist yang memperbarui sendiri di samping Daily Mix dan Unplayed. Playlist otomatis kini punya penanda tersendiri, jadi mengganti nama tidak membuatnya jadi playlist biasa.
- **Simpan backup ke file.** Dialog ekspor backup bisa menulis file JSON bercap waktu ke Downloads, dan Pengaturan menampilkan waktu ekspor terakhir.

## Peningkatan

- **Skala teks sistem tetap dihormati.** Skala teks aplikasi mengalikan skala aksesibilitas OS, bukan menggantinya.
- **Lirik dan aksesibilitas.** Lirik sinkron mengikuti pemutar yang terdengar setelah crossfade, kontrol waktu lirik dan pilihan warna aksen punya area sentuh 48 dp, dan bilah A-Z bisa dilangkah lewat TalkBack.
- **Penguatan Android.** Layanan media browser dan penerima tombol media memerlukan `MEDIA_CONTENT_CONTROL`, minSdk sesuai Android 8.0 yang terdokumentasi, dan tombol transport layar kunci mencakup putar, jeda, dan berhenti.

## Perbaikan bug

- **File yang dipindah tetap menyimpan data pustaka.** Pemindaian ulang tidak lagi menghapus baris yang dipindah atau menggantinya saat MediaStore mengganti id, jadi favorit, playlist, dan riwayat tetap ada setelah pindah folder atau migrasi penyimpanan.
- **Timer tidur tidak bertarung dengan crossfade.** Fade membatalkan crossfade yang berjalan, membersihkan loop A-B, dan tidak pernah memajukan lagu setelah pemutaran berhenti.
- **Sesi mati pulih.** File yang gagal dimuat melompat ke lagu berikutnya, lagu yang dihapus keluar dari antrean, dan kegagalan pemulihan pemutaran memutar balik state alih-alih menampilkan mini player hantu.
- **Posisi seek dan notifikasi jujur.** Geseran slider tidak membanjiri seek native atau bertarung dengan A-B, tombol lompat dibatasi durasi asli, dan seek saat jeda memperbarui posisi notifikasi.

## v3.11.0

Rilis rebrand: Swara pakai logo panpipe bambu di mana-mana, dari launcher sampai splash screen.

## Peningkatan

- **Ikon aplikasi baru.** Tile gelap dengan panpipe gradien kuning ke hijau, tampil di launcher (round dan square), di notifikasi, di widget layar home, dan di splash screen. Semua kerapatan ikon diperbarui, dan `ic_stat_swara.xml` jadi siluet mono untuk notifikasi.
- **Identitas yang konsisten antara splash dan widget.** Splash screen Android 12+, art widget home, dan foreground launcher kini berbagi glyph panpipe dan panel bambu gelap, jadi cold start dan art widget cocok dengan ikon aplikasi.
- **Ikon tema dan ikon round.** Ikon adaptif kini membawa layer monokrom untuk ikon bertema Android 13+, dan varian ikon round terdaftar di manifest. Preview picker widget menampilkan art widget, dan splash di dalam aplikasi menempatkan mark persis di posisi splash bawaan.

## v3.10.0

Ronde audit mendalam berikutnya plus fitur baru: sheet detail lagu, tombol skip ±10 detik, batalkan pembaruan yang terverifikasi, dan laporan kelengkapan backup.

## Fitur baru

- **Sheet detail lagu.** Tahan lama lagu mana pun > Detail untuk melihat artis, album, genre, format, durasi, ukuran file, path, dan jumlah diputar. Path-nya teks yang bisa diseleksi sehingga bisa disalin untuk tiket dukungan.
- **Skip 10 detik di layar Now Playing.** Dua tombol baru mengapit tombol previous/next dan melompat 10 detik ke depan atau belakang.

## Peningkatan

- **Backup memberi tahu apa yang tidak bisa dipulihkan.** Lagu yang sudah tidak ada tidak lagi hilang diam-diam: anggota playlist, favorit, dan baris riwayat yang dilewati kini dihitung dan ditampilkan di samping pesan sukses.
- **Backup kini dipulihkan dengan benar ke instalasi baru.** Urutan playlist dipertahankan memakai createdAt dari export, dan folder yang sudah ada tidak pernah ditimpa (hanya yang kosong yang diisi).
- **Pemroses yang aman bisa dihentikan.** Dialog pembaruan kini memiliki tombol Batal untuk menghentikan unduhan kapan saja; stream unduhan juga memiliki timeout 30 detik per chunk.
- **Snackbar pengelolaan data memakai pesan generik yang dilokalkan**, bukan teks exception mentah.

## Perbaikan bug

- **Widget tidak menampilkan posisi tersimpan.** Push cold-restore kini memakai posisi tersimpan agar widget tidak pernah menampilkan 0:00.
- **Seek melewatkan re-push widget.** Diskontinuitas posisi me-re-push basis widget; chronometer tetap jujur sesudah seek slider dan loop A-B.
- **Urutan playlist terbalik sesudah restore.** Sekarang createdAt dari export dihargai saat restore.

## v3.9.0

Rilis pengerasan audit mendalam dan penyempurnaan di atas v3.8.0.

## Peningkatan

- **Widget home menampilkan waktu berjalan.** Widget menampilkan posisi dan, saat diputar, berdetak sendiri setiap detik tanpa aplikasi mendorong pembaruan; sesudah cold restore ia menampilkan posisi tersimpan, bukan 0:00.
- **Updater tangguh dan terverifikasi.** Updater memeriksa digest SHA-256 yang dipublikasikan GitHub untuk APK, memasang diam-diam saat cocok, dan meminta konfirmasi eksplisit selain itu; unduhan yang tidak terverifikasi atau tidak cocok dibuang sebelum installer terbuka. v3.9.0 juga menambah build x86_64 untuk emulator dan Chromebook.
- **Backup lengkap dan informatif.** Ekspor kini membawa folder playlist pulang-pergi (round trip), riwayat yang dipulihkan melaporkan berapa baris dilewati karena lagunya sudah tidak ada, dan UI restore memakai pesan khusus, bukan teks error mentah.

## Perbaikan bug

- **Waktu widget meleset sesudah seek.** Posisi widget kini didorong ulang setiap kali stream posisi melompat diskontinu (loop A-B, geser slider, restore), jadi chronometer tidak meleset dari playhead setelah seek.
- **Format Chronometer ditolak.** `%m:%s` bukan format Chronometer Android yang sah; widget kini memakai bentuk `%s` yang terdokumentasi dan terkompilasi.
- **Import bisa diam-diam menghilangkan baris riwayat tanpa peringatan.** Baris yang dilewati kini dihitung dan ditampilkan di samping pesan sukses (termasuk pemulihan folder playlist).
- **Ketidakcocokan digest dilaporkan sebagai kegagalan biasa.** Updater kini menampilkan pesan khusus saat APK yang diunduh tidak cocok dengan build penerbit, dan teks error mentah tidak lagi ditampilkan ke pengguna.

## CI

- **Setiap push menjalankan analyze dan test sebelum APK dibangun**; matriks 3 ABI (`arm`, `arm64`, `x86_64`) menjadi inti `build.yml` dan `build-apk.yml`.

## v3.8.0

Rilis penyempurnaan di atas v3.7.0: widget home yang mengukur sendiri waktunya, updater yang terverifikasi sepenuhnya, dan sisa perbaikan dari audit mendalam.

## Peningkatan

- **Widget home menampilkan waktu berjalan.** Widget menampilkan posisi lagu dan, saat diputar, berdetak sendiri setiap detik tanpa aplikasi meng-update-nya; sesudah cold restore ia menampilkan posisi tersimpan, bukan 0:00.
- **Memasang pembaruan yang tidak terverifikasi kini bertanya dulu.** Updater hanya memasang APK secara diam-diam saat digest penerbit cocok; jika tidak, aplikasi meminta konfirmasi eksplisit sebelum installer terbuka.
- **Folder playlist bertahan melewati backup.** Export sekarang membawa folder tiap playlist, dan import memulihkannya, jadi export-import backup tidak lagi menghilangkan organisasi folder playlistmu.
- **Sisa temuan audit.** Receiver noisy sekarang memakai cakupan broadcast terbatas di Android 13+, cache art notifikasi dibuang bertahap, dan status widget didorong ulang seketika sesudah art cache dihapus.

## Perbaikan bug

- **Widget sesudah cold restore menampilkan 0:00.** Widget kini memakai posisi tersimpan sebelum player mengeluarkan event posisi, jadi tampilan waktu benar begitu aplikasi terbuka.
- **Verifikasi update memblokir aplikasi.** Hashing APK untuk SHA-256 berjalan di background thread, bukan di main thread; cache tema Material You mengikuti perubahan palet warna, bukan hanya warna wallpaper awal.
- **Decode art widget dan onUpdate berjalan di main thread.** Keduanya kini berjalan di executor background, dan ketukan widget yang datang saat aplikasi keluar tidak lagi dilempar.

## v3.7.0

Pembaruan besar: widget home dengan sampul album, warna Material You, updater yang memverifikasi unduhan, dan audit mendalam yang memperbaiki semua anomali terkonfirmasi di pemutaran, backup, database, dan widget.

## Peningkatan

- **Widget di layar home sekarang menampilkan sampul album.** Cover lagu aktif tampil di sebelah judul dan artis, di-decode di background thread tanpa menyentuh main looper, dengan placeholder navy saat tidak ada sampul.
- **Material You.** Toggle baru di Settings → Appearance membuat Swara mengikuti warna aksen sistem Android 12+; dimatikan kembali ke palet bawaan, dan Android yang tidak mendukung kembali diam-diam ke palet itu.
- **Artwork yang sama untuk notifikasi, widget, dan splash.** Ketiganya sekarang memakai glyph gelombang azure dan tile navy yang sama.

## Perbaikan bug

- **Perubahan lagu tidak lagi merusak antrean sesudah crossfade.** Menghapus, mengurut ulang, atau mengacak antrean saat crossfade berlangsung kini membatalkan fade terlebih dahulu; sebelumnya fade bisa mendarat di lagu yang salah.
- **Slider dan ikon play/pause bertahan melewati crossfade.** Tiga stream di player kini di-re-key pada instance player yang audible, jadi tidak beku di track yang keluar.
- **Unduhan update diverifikasi.** Updater memeriksa SHA-256 digest yang dipublikasikan GitHub untuk APK, dan menolak instalasi jika tidak cocok; unduhan terpotong ditolak sebelum masuk installer.
- **Ketukan widget tidak pernah hilang.** Ketukan yang tiba sebelum handler Flutter terpasang di-buffer native lalu diputar ulang; cold start via widget dan shortcut sama-sama menunggu pemulihan pemutaran.
- **Restore backup tidak menggandakan riwayat.** Dedup riwayat dengar kini ada di dalam transaksi insert, dan pengecekan anggota playlist di-chunk supaya backup besar terimpor utuh.
- **Migrasi database setengah jadi tidak bisa ter-commit.** Migrasi skema kini memeriksa keberadaan kolom dengan `PRAGMA table_info` sebelum `ALTER TABLE`.
- **Dialog progress tidak nyangkut.** Dialog progress tertutup dan di-dispose walau settings hilang di tengah unduhan.
- **Antrean MediaSession tidak republish di setiap notify.** Badai drag-reorder bergabung menjadi satu republish 200 ms setelah antrean tenang.
- **Siaran efek sistem tidak lagi diduplikasi.** Aplikasi seperti Wavelet tidak menerima notifikasi OPEN berulang untuk state play yang sama.
- **Eviction cache art bertahap.** Cache art notifikasi membuang setengah tertua, bukan membersihkan semuanya sekaligus.
- **String widget mengikuti bahasa sistem.** Semua string widget kini tersedia dalam bahasa Indonesia.

## v3.6.3

Intro baru yang layak: splash sekarang mengkoreografikan mark, wordmark, dan loader, lalu berpindah ke aplikasi dengan fade lembut.

## Peningkatan

- **Animasi intro lebih halus.** Cold start kini memunculkan mark dengan fade sambil scale dari 0.88, wordmark "Swara" menyusul berjarak sedikit, dan loader diganti equalizer animasi kecil pengganti spinner; status bar dan latar menyatu dengan splash native, dan perpindahan ke aplikasi memakai fade lembut. Pengaturan reduced motion hanya mendapat opacity dan loader statis.

## v3.6.2

Ikon digambar ulang: huruf dibuang, gelombang suara kembali sebagai satu gerakan kontinu yang mengalir menjadi kepala panah play.

## Peningkatan

- **Ikon aplikasi baru.** Swara sekarang berupa satu gelombang suara azure di atas tile biru tinta yang mengalir menjadi kepala panah play, digambar dengan stroke yang sama, tanpa glow dan tanpa gradien. Mark yang sama dipakai untuk notifikasi, widget, dan splash screen.

## v3.6.1

Hotfix: layar antrean menampilkan halaman abu-abu kosong di v3.6.0.

## Perbaikan bug

- **Layar antrean terbuka sebagai halaman abu-abu kosong.** Antrean memakai scoped listener tanpa provider yang dibutuhkan terdaftar untuknya, sehingga layar gagal saat build. PlayerService kini terdaftar di provider tree aplikasi, dan layar antrean menyediakannya secara lokal seperti layar lainnya. Widget smoke test plus penjaga sumber mencegah regresi ini.

## v3.6.0

Ikon aplikasi baru plus sentuhan native: splash screen Android 12+, build rilis lebih kecil, dan audit performa mendalam.

## Peningkatan

- **Ikon aplikasi baru.** Swara sekarang berupa huruf "s" geometris dengan aksen titik suara azure di atas tile biru tinta. Mark terlihat lebih tajam di ukuran kecil, dan notifikasi serta widget memakai glyph mono yang sama.
- **Splash screen native di Android 12 dan yang lebih baru.** Cold start menampilkan tile navy dan glyph merek, bukan layar putih kosong; Android yang lebih lama tetap mendapat splash navy sederhana.
- **Ukuran instalasi lebih kecil.** Build rilis kini memakai R8 dan resource shrinking, dan native library dimuat langsung dari APK tanpa diekstrak terlebih dahulu.
- **Layar playlist, anak antrean, dan pencarian lebih jarang rebuild.** Baris playlist dan mini player hanya rebuild saat lagu atau status play miliknya berubah; antrean hanya rebuild saat antrean atau lagu aktif berubah; pencarian hanya rebuild saat pustaka benar-benar berubah.
- **Import backup dan pemutaran ulang cache iTunes berjalan di luar main thread.** Restore besar tidak lagi memblokir UI, dan bulk scan memutar ulang metadata cache tanpa tersendat.
- **Deteksi duplikat berjalan di luar isolate utama.** Layar Collections menampilkan jumlah duplikat begitu hasilnya siap, bukan dihitung saat startup.

## Perbaikan bug

- **Restore melakukan ratusan query per baris.** Favorit dan riwayat dengar yang diimpor dari backup kini diperiksa dengan batch query, jadi restore besar selesai dalam hitungan detik.

## v3.5.3

Rilis perbaikan: tombol equalizer sekarang selalu berfungsi, dan layar antrean terbuka seketika bahkan di pustaka yang sangat besar.

## Perbaikan bug

- **Layar antrean freeze dan memicu peringatan "tidak menanggapi".** Saat acak dimatikan, membuka antrean memaksa semua baris di atas lagu yang diputar dibangun dalam satu frame untuk menghitung posisi scroll-nya. Baris kini punya tinggi tetap yang bisa dihitung langsung oleh list, jadi melompat ke baris lagu yang diputar instan pada ukuran antrean berapa pun.
- **"Buka equalizer sistem" tidak melakukan apa-apa.** Saat tidak ada aplikasi equalizer sistem (Wavelet atau panel bawaan HP) terpasang, atau sesi audio belum ada, tombol langsung kembali tanpa umpan balik. Sekarang selalu jatuh kembali ke bottom sheet equalizer dalam aplikasi dengan preset dan editor 5-band custom.

## Peningkatan

- **Kontrol equalizer dipakai bersama.** Chip preset, slider band custom, dan visualizer band kini berada di satu widget yang dipakai Settings dan bottom sheet equalizer dalam aplikasi, jadi keduanya tidak pernah berbeda.
- **Copy equalizer lebih jelas.** Baris equalizer sistem mencantumkan bahwa ia jatuh kembali ke equalizer dalam aplikasi, dan sheet fallback menjelaskan kenapa ia ditampilkan.

## v3.5.2

Rilis hardening untuk updater dalam aplikasi dan widget layar home, plus beberapa kasus tepi cold-start.

## Perbaikan bug

- **Installer selalu membuka layar yang salah.** Instalasi baru tidak pernah bisa memasang pembaruan di tempat karena sistem memblokir sumber tidak dikenal secara diam-diam dan aplikasi tetap menampilkan sukses. Updater sekarang memeriksa izin `Install unknown apps`, membuka layar pengaturan Android yang benar bila belum diaktifkan, dan hanya menampilkan sukses setelah pemasang sistem benar-benar berjalan.
- **Ketukan widget tidak andal di ROM yang ketat.** Jalur penerima widget bisa terblokir oleh pembatasan aktivitas background Android. Tombol widget sekarang meluncurkan activity secara langsung dengan aksi sebagai intent extra, diputar ulang oleh Flutter saat cold start dan diteruskan ke engine yang hidup saat warm start.

## Peningkatan

- **Widget hanya update saat status berubah.** Seret slider selama memutar tidak lagi membangun ulang widget puluhan kali per detik; widget hanya berganti saat lagu atau status play benar-benar berubah.
- **Penjaga cold restore disetel sebelum seek.** Trek yang dipulihkan yang hampir berakhir tidak bisa lagi memicu crossfade, A-B repeat, atau maju otomatis sebelum pengguna menekan play.
- **Preferensi rusak tidak bisa membunuh pustaka.** Kegagalan membaca SharedPreferences kini kembali ke urutan A-Z alih-alih menggagalkan seluruh pemuatan database.
- **Ketukan sortir baru menang.** Mengetuk opsi sortir sesaat setelah startup tidak bisa lagi dikembalikan oleh pembacaan nilai tersimpan yang terlambat.
- **Fallback installer.** Bila pemasang sistem tidak bisa dibuka karena alasan apa pun, pengguna langsung dibawa ke halaman rilis GitHub, bukan berhenti di pesan error.

## v3.5.1

Rilis perbaikan bug: audit menyeluruh untuk menghilangkan anomali di player, pemindai, pembaruan aplikasi, dan pustaka.

## Perbaikan bug

- **Crossfade tidak pernah melanjutkan antrean.** Watchdog mematikan trek sebelum fade selesai, sehingga `next()` membatalkan fade dan memutar ulang dari 0; watchdog sekarang mengalah selama fade masih memegang trek, dan jalur jeda menghentikan pasangan yang sedang menyatu.
- **Scan metadata massal tidak menyimpan apa pun.** Judul, artis, cover, dan lirik yang di-refetch oleh bulk scan dan layar missing-art/missing-lyrics hilang saat reload berikutnya; sekarang tersimpan.
- **Cold restore membekukan semua otomasi.** Trek yang dipulihkan tidak pernah lanjut sendiri, tidak ada crossfade maupun A-B repeat sampai pengguna menekan play; penjaga cold-start sekarang terangkat oleh aksi pemutaran apa pun.
- **Pemulihan menggeser lagu.** Menghapus atau memindahkan satu lagu menggeser antrean yang dipulihkan sebanyak satu posisi; pemulihan kini berpatokan pada id lagu.
- **File yang dipindah kehilangan riwayat.** Lagu yang direname atau dipindah dianggap hilang dan dihapus beserta playlist, favorit, dan riwayat dengar; file yang dipindah kini dideteksi dari nama dan durasi dan barisnya dipertahankan.
- **Installer selalu gagal.** Intent install lacked FLAG_ACTIVITY_NEW_TASK; sekarang pemasang terbuka dan bisa memasang.
- **Antrean menampilkan data basi.** Edit rename/favorit tidak pernah sampai ke snapshot antrean; pustaka sekarang mendorong field terbaru ke baris antrean yang cocok.
- **Urutan sortir bisa diabaikan.** Pilihan sortir yang disimpan kini diterapkan secara deterministik sejak pemuatan pertama.

## Peningkatan

- **Upgrade database ke v10.** Placeholder "Tidak diketahui" diganti menjadi "Unknown" yang netral bahasa untuk genre dan region.
- **Updater memilih APK yang tepat.** Updater dalam aplikasi memilih split arm64, armeabi-v7a, atau x86_64 yang cocok dengan perangkat.

## v3.5.0

Izin di awal, jalur update langsung dari halaman About, tautan donasi untuk pengembang, dan default yang lebih halus.

## Fitur baru

- **Izin di awal.** Instalasi baru kini meminta akses musik dan izin notifikasi di awal aplikasi, bukan saat onboarding atau scan pertama.
- **Update dalam aplikasi.** Mengetuk baris versi di About memeriksa rilis GitHub terbaru dan, bila ada, mengunduh split APK yang cocok untuk perangkatmu dan memasangnya di tempat. Tanpa uninstall.
- **Bagian dukungan.** About kini menyediakan tautan donasi langsung: GitHub Sponsors, Saweria, SociaBuzz, dan BagiBagi.
- **Pengaturan player tetap tersimpan.** Pilihan shuffle dan repeat bertahan setelah aplikasi dibuka ulang; sebelumnya hanya crossfade, kecepatan, pitch, dan smart shuffle yang bertahan.

## Peningkatan

- **Text scale lebih rapat.** Small sedikit lebih kecil dari default, Normal tetap menjadi default 0.85, Large menjadi opsi teratas, dan extra-large dihilangkan.
- **Ikuti sistem secara default.** Instalasi baru mengikuti penampilan sistem; gelap bukan lagi default paksa.

## Perbaikan bug

- **Duplicate finder tampil saat ada yang ditemukan.** Kartu duplicate finder di Collections hanya muncul bila memang ada duplikat; tidak lagi tampil hanya janji kosong.

## v3.4.0

Rilis pengalaman native: pemutaran berlanjut di tempat terakhir, equalizer sistem yang sungguhan, widget layar home, dan crossfade yang tidak lagi melewatkan lagu.

## Fitur baru

- **Resume pemutaran.** Aplikasi terbuka kembali dalam kondisi paused di lagu dan menit:detik terakhir yang kamu dengar, seperti pemutar native.
- **Widget layar home.** Swara menampilkan lagu yang sedang diputar dengan kontrol sebelumnya, putar, dan berikutnya langsung di layar home.
- **Jeda saat headset dicabut.** Pemutaran jeda otomatis saat headset dicabut atau rute Bluetooth terputus.
- **Pintasan equalizer sistem.** Baris baru di Pengaturan membuka Wavelet atau equalizer bawaan HPmu untuk sesi ini, alur yang sama seperti equalizer bawaan HP.
- **Cover art bawaan file.** Cover yang tertanam di file audio diambil dan ditampilkan otomatis, tanpa fetch internet.

## Peningkatan

- **Equalizer dalam aplikasi kini DSP sungguhan.** Preset dan kurva 5 band kustom diterapkan lewat audio effect sistem pada sesi yang aktif; plugin lama tidak pernah mengembalikan hasil, jadi slider tidak mengubah apa pun.

## Perbaikan bug

- **Crossfade merusak lanjut otomatis.** Dengan crossfade aktif, lagu berhenti lanjut otomatis setelah beberapa lagu karena player yang dipakai ulang bisa berhenti memancarkan event completed; watchdog posisi kini menjamin antrean bergerak maju.
- **Layar player macet di lagu lama.** Memulai lagu baru bisa membuat player menampilkan judul sebelumnya; layar kini dibangun ulang per id lagu.

## v3.3.0

Rilis performa: daftar dan artwork kini tampil semulus pemutar native, dan proyek mengikuti satu proses rilis yang sama.

## Fitur baru

- **Daftar sehalus native.** Daftar library, pencarian, dan dashboard kini mendekode artwork sesuai ukuran tampilan, melewatkan pekerjaan layout per frame, dan hanya menggambar ulang bagian yang berubah, sehingga gulir tetap lancar di library besar.

## Peningkatan

- **Body rilis diambil dari changelog.** Rilis yang dibuat workflow build kini mencantumkan changelog, bukan catatan yang dikode mati, dan judul rilis adalah `Swara vX.Y.Z`.
- **Proyek Android dikomit.** Folder `android/` kini menjadi bagian dari repository, bukan diregenerasi dan di-patch CI di setiap build, jadi build reproducible dan workflow lebih pendek.

## Perbaikan bug

- **Avatar penulis salah.** Bagian Author di README kini menautkan avatar dan profil penulis yang benar.

## v3.2.0

Satu tema terpusat untuk seluruh aplikasi, sampul yang terbang dari mini player ke player, dan satu transisi halus yang sama di semua halaman.

## Fitur baru

- **Satu sistem desain.** File baru `lib/theme/app_theme.dart` menentukan app bar, kartu, dialog, baris daftar, tombol, snackbar, tab, pembatas, bottom sheet, dan transisi halaman di satu tempat; tema terang dan gelap sama-sama dibangun oleh fungsi yang sama, jadi keduanya tidak lagi bisa berbeda.
- **Sampul terbang ke player.** Mengetuk mini player membesarkan sampul kecilnya menjadi sampul besar di layar player, alih-alih bertukar dua gambar yang tidak berhubungan.
- **Satu transisi di mana-mana.** Layar terbuka dengan fade pendek dan geser ke atas kecil alih-alih zoom bawaan, dan player tetap punya gerakannya sendiri dari bawah.

## Peningkatan

- **Teks redup mengikuti tema.** Tujuh puluh warna abu-abu teks dan ikon yang ditulis tetap di lima belas file kini memakai warna sekunder tema, jadi menyesuaikan dengan latar terang, gelap, dan AMOLED serta warna aksen pilihanmu.
- **Snackbar mengambang.** Snackbar tidak lagi menempel di tepi bawah hanya karena sebuah layar lupa meminta perilaku mengambang.
- **Tab library menyatu.** Label terpilih dan tidak terpilih, serta garis tipis di bawah tab, kini datang dari tema alih-alih bawaan Material.
- **Bar progres mengikuti aksen.** Jalur pemuat dulu tetap ungu bawaan saat aksenmu teal atau oranye; kini memakai warna temamu.

## Perbaikan bug

- **Satu abu-abu redup.** Tiga abu-abu berbeda untuk jenis teks yang sama kini hilang; semuanya memakai satu warna bertema yang, khususnya di latar hitam AMOLED, tetap terbaca.
- **Satu bentuk.** Dialog, sheet, dan baris selalu satu bentuk; sudut yang digayakan per layar membuat popup sejenis terlihat berbeda tergantung dari mana ia terbuka.

## v3.1.0

Scan metadata kini hanya berjalan saat kamu memulainya sendiri, dan bisa dihentikan kapan pun tanpa kehilangan pekerjaan yang sudah diambil.

## Fitur baru

- **Scan metadata manual.** Scan metadata tidak pernah jalan sendiri; dulu aplikasi menyalakan pengambilan metadata di latar belakang beberapa detik setelah dibuka, diam-diam memakai kuota internet dan jatah rate limit iTunes untuk lagu yang sedang tidak kamu lihat, dan mulai sekarang scan hanya jalan saat kamu menjalankannya sendiri dari menu library, Settings, atau layar folder.
- **Scan bisa dihentikan.** Setiap scan bisa dihentikan, dengan kontrol berhenti di mana pun scan sedang berjalan: header library, tile Settings, layar cover hilang, layar lirik hilang, dan layar folder; batch yang sedang berjalan diselesaikan dan semua yang sudah diambil tetap disimpan, jadi menghentikan scan tidak pernah membuang hasil yang sudah didapat.
- **Notifikasi penghentian.** Saat scan berakhir lebih awal karena kamu menghentikannya, aplikasi menyebut scan-nya dihentikan dan semua yang sudah diambil tetap ada, alih-alih melaporkan seluruh pekerjaan sebagai selesai.

## Peningkatan

- **Startup lebih ringan.** Pengambilan metadata otomatis di latar belakang yang berjalan lima detik setelah aplikasi dibuka kini dihapus, jadi membuka Swara tidak lagi memulai permintaan jaringan dengan sendirinya; musik tetap langsung muncul dari basis data lokal, dan pemindaian berkas lokal yang menjaga lagu baru tetap terlihat tidak berubah.
- **Verifikasi.** 201 test lolos, termasuk guard baru yang gagal jika ada layar yang menjalankan scan metadata sendiri atau jika kontrol berhenti dihapus; flutter analyze: no issues; README Inggris dan Indonesia diperbarui untuk mencerminkan perilaku manual ini.

## Perbaikan bug

- **Progres scan folder akurat.** Progres scan folder kini mengikuti pekerjaan yang sebenarnya; dulu dihitung terhadap semua lagu dalam folder meski yang diproses hanya lagu yang belum discan, sehingga bisa tersendat sebelum penuh, dan kini memakai jumlah target yang benar.

## v3.0.0

Rilis hardening besar tanpa layar baru: lebih aman dipasang, lebih ringan dari dependensi lama, dan sudah melewati audit keamanan yang bersih.

## Peningkatan

- **Backup dimatikan.** Library lokal kamu tidak bisa lagi ditarik keluar dari HP lewat adb; manifest Android dulu mengizinkan backup secara bawaan, yang berarti siapa pun dengan akses fisik dan USB debugging bisa mengekstrak seluruh basis data SQLite (library, favorit, dan riwayat dengar lengkapmu) dengan satu perintah, dan backup kini dimatikan termasuk backup cloud dan transfer antar perangkat, karena Swara tidak punya akun dan tidak ada yang layak diekspor.
- **Audit keamanan bersih.** Audit keamanan menyeluruh atas kode bersih di titik yang penting; riwayat Git selama 133 commit tidak memuat kunci API atau token yang bocor, setiap panggilan eksternal (iTunes, lrclib, lyrics.ovh) sudah memakai HTTPS dan tidak pernah HTTP polos, dan seluruh akses basis data memakai parameterized query alih-alih konkatenasi string sehingga tidak ada jalur SQL injection, dengan riwayat dengar, playlist, dan cache metadata semuanya diperiksa.
- **Hardening tercetak sendiri.** Build kini mencetak hardening-nya sendiri, dan pipeline CI menampilkan manifest yang sudah diperkuat di setiap run, jadi regresi akan terlihat di log build alih-alih terkirim diam-diam.
- **Dependensi diperbarui.** Enam dependensi diperbarui dalam rentang amannya, termasuk lapisan basis data (sqflite 2.4.5), pemilih berkas, penyimpanan preferensi, dan pengelola cache, yaitu pustaka yang berjalan di setiap pemindaian dan setiap pemuatan layar.
- **R8 sengaja tidak diaktifkan.** Minifikasi R8 penuh sengaja tidak diaktifkan; flag obfuscation Flutter hanya menutupi kode Dart, dan menyalakan minifikasi penuh akan membuat R8 ikut memangkas kelas native yang dicapai plugin seperti on_audio_query lewat refleksi dan JNI, yang membuat crash di HP fisik dan tidak di tempat lain, jadi APK tetap ramping lewat obfuscation dan pemisahan per arsitektur alih-alih mempertaruhkan ukuran yang dihemat.
- **Verifikasi.** 196 test lolos, tidak berubah setelah pembaruan dependensi; flutter analyze: no issues; manifest yang sudah diperkuat dicetak di setiap run CI.

## Perbaikan bug

- **Tanpa perubahan fungsional.** Perbaikan pemindaian dan lirik dari v2.9.10 sampai v2.9.13 semuanya sudah termasuk di build ini.

## v2.9.13

Lirik sinkron dan lirik biasa kini datang dari satu pencarian lrclib dalam satu permintaan.

## Fitur baru

- **Satu pencarian lrclib.** Lirik sinkron dan lirik biasa kini datang dari satu permintaan lrclib, karena lrclib mengembalikan kedua bentuk itu dalam satu respons, bukan dua permintaan terpisah ke dua layanan berbeda.
- **Lirik sinkron tetap tampil.** Saat sebuah sumber hanya menyediakan bentuk ber-timestamp, aplikasi membuang timestamp-nya untuk membangun tampilan biasa, sehingga panel lirik tidak pernah kosong.
- **Lirik sinkron untuk cache.** Pencarian lrclib kini melengkapi tampilan sinkron untuk lagu yang sudah ada di cache, jadi entri lama tidak terjebak tanpa lirik bergulir.

## Peningkatan

- **Setengah permintaan lirik.** Satu permintaan jaringan menggantikan dua per lagu, karena lrclib sendiri kini melayani keduanya, yang memangkas separuh permintaan saat pemindaian metadata.
- **Lirik di thread latar.** Seluruh pengambilan lirik via HTTP kini berjalan di luar thread utama; pencarian lrclib pindah ke isolate latar belakang seperti lyrics.ovh, jadi pemindaian atau pengambilan lirik tidak lagi membekukan antarmuka, dan klien HTTP bersama yang dulu duduk di thread utama kini hilang karena setiap permintaan punya klien sendiri di dalam isolate-nya.
- **Verifikasi.** 196 test lolos, termasuk guard baru yang mengunci satu permintaan dan urutan cadangan; flutter analyze: no issues.

## Perbaikan bug

- **Penyimpanan lirik atomik.** Kegagalan pengambilan lirik tidak lagi membuat lagu setengah jadi, karena jalur biasa dan jalur sinkron kini berbagi satu helper penyimpanan ber-batas, sehingga sebuah payload tidak pernah tertulis tanpa batas dan kegagalan tulis cache tidak lagi mengganggu pengambilan yang sudah berhasil.
- **lyrics.ovh hanya cadangan.** lyrics.ovh tetap hanya sebagai cadangan dan ditanyakan saat lrclib tidak punya entri untuk sebuah lagu, yang menjaga lagu yang belum tercakup lrclib tetap berfungsi alih-alih kehilangan lirik.

## v2.9.12

Scan diperbaiki setelah ketidakcocokan tipe membuatnya gagal untuk semua lagu.

## Peningkatan

- **Verifikasi.** 191 test lolos, termasuk guard baru untuk ketidakcocokan tipe isolate; flutter analyze: no issues.

## Perbaikan bug

- **Scan berfungsi lagi.** Scanner latar belakang mengirim kerjanya ke isolate terpisah, dan salah satu nilai yang menyeberang batas itu berupa daftar folder yang dikecualikan yang dibaca kembali sebagai list padahal aslinya sebuah set; ketidakcocokan tipe melempar error sebelum satu lagu pun diperiksa, sehingga library tetap kosong meski izin sudah diberikan dan musik ada di HP, dan nilai itu kini diubah bentuknya alih-alih di-cast sementara pengirim mengirim list biasa yang tidak ambigu.
- **Kegagalan nilai terisolasi.** Nilai yang tidak terduga tidak lagi menjatuhkan seluruh scan, karena scanner merendahkan nilai daftar-folder-kecualikan yang tak terduga menjadi set kosong, jadi ketidakcocokan hanya mengorbankan filter folder, bukan semua lagu.
- **Guard test ditambahkan.** Guard test kini mengunci kegagalan yang persis sama dengan memeriksa cast yang membuat scan gagal, sehingga ia tidak bisa kembali diam-diam.

## v2.9.11

Jalan pintas "Buka Pengaturan" kini andal muncul saat izin musik ditolak, lanjutan fokus dari v2.9.10 hanya dengan perubahan kebenaran.

## Peningkatan

- **Verifikasi.** 188 test lolos, termasuk guard baris rusak yang menjaga satu lagu buruk tidak mengosongkan seluruh library; flutter analyze: no issues.

## Perbaikan bug

- **Buka Pengaturan andal.** Tombol "Buka Pengaturan" di layar "Belum ada musik" kini benar-benar muncul saat akses musik ditolak; dulu keputusannya bergantung pada pencocokan teks di dalam pesan error yang bisa gagal diam-diam, dan aplikasi kini melacak penolakan itu secara eksplisit sehingga jalan pintasnya muncul secara andal.
- **Cek dua izin.** Penolakan izin kini diperiksa di izin audio maupun izin penyimpanan lama, yang diandalkan perangkat lama yang jatuh ke penyimpanan; dulu perangkat itu melaporkan status yang salah sehingga jalan pintasnya tidak pernah muncul.
- **Cek izin anti-crash.** Pemeriksaan izin tidak lagi bisa membuat scan gagal karena punya guard-nya sendiri, sehingga kegagalan di sana hanya merendah ke pesan biasa alih-alih kehilangan hasil scan sepenuhnya.

## v2.9.10

Deteksi musik diperbaiki sehingga library tidak lagi kosong meski izin penyimpanan sudah diberikan, hanya perubahan kebenaran dan diagnosa.

## Peningkatan

- **Verifikasi.** 188 test lolos, termasuk guard baru yang mengunci penanganan baris rusak; flutter analyze: no issues.

## Perbaikan bug

- **Library blank diperbaiki.** Satu lagu dengan path file kosong (yang bisa dilaporkan MediaStore di scoped storage) dulu membuat seluruh pemuatan gagal dan lagu lain ikut hilang; loader kini melewati baris itu alih-alih menjatuhkan seluruh library.
- **Path kosong disaring.** Scanner dulu langsung menyisipkan lagu tanpa path file ke database, dan itu pemicu bug library blank; lagu seperti itu kini disaring saat pemindaian di thread terpisah.
- **Scan gagal menjelaskan diri.** Layar "Belum ada musik" dulu menyembunyikan alasan scan menemukan nol lagu; kini ia menampilkan errornya, dan kalau izin musik ditolak permanen ia menawarkan tombol langsung ke pengaturan aplikasi.

## v2.9.9

Gerbang lint permanen dan guard context async yang lebih ketat, tanpa mengubah apa yang kamu lihat dan dengar.

## Peningkatan

- **Gerbang analyzer permanen.** Proyek kini mengaktifkan flutter_lints plus prefer_single_quotes dan sort_child_properties_last lewat analysis_options.yaml baru, sehingga masalah gaya dan kebenaran ketahuan sebelum rilis di setiap perubahan.
- **Verifikasi.** 185 test lolos dan flutter analyze: no issues, kini ditegakkan oleh analysis_options.yaml yang di-commit.

## Perbaikan bug

- **Guard mounted ditambahkan.** Empat belas lokasi context setelah await kini punya guard mounted yang benar, jadi snackbar, dialog, dan navigasi setelah jeda async memastikan widget masih hidup, menghilangkan satu kelas crash laten saat layar ditutup sementara kerja masih berjalan.
- **Temuan lint diselesaikan.** Empat puluh dua temuan lint di seluruh kode sudah diperbaiki, sebagian besar const constructor, quote tunggal, rename local yang menimpa, dan komentar yang di-hoist; tidak ada yang mengubah perilaku runtime.

## v2.9.8

Rilisan pemangkasan beban murni tanpa fitur baru dan tanpa perubahan perilaku, meringankan kerja saat scroll dan cari.

## Peningkatan

- **Normalisasi pencarian di-cache.** Normalisasi pencarian kini berjalan sekali per baris dan sekali per query, dan pass toleran salah ketik tidak lagi membangun regex ulang atau menormalisasi query untuk setiap lagu, sehingga beban per ketukan berkurang separuh.
- **View playlist di-cache.** Layar detail playlist mengurutkan dan menyaring sekali saja, bukan sekali per rebuild, dengan view terurut dan total durasinya di-cache per daftar sumber, mode sort, dan query, sehingga update keyboard, favorit, dan pemutaran tidak lagi mengurutkan ulang seluruh playlist.
- **Sort pakai code unit.** Sort membandingkan code unit, bukan regular expression, dan cek tingkat sort judul yang dulu memakai regex per perbandingan kini langsung membaca rentang ASCII karakter pertama.
- **Daftar terfilter di-cache.** Favorit serta daftar artwork dan lirik yang hilang di-cache per versi pustaka, jadi layar-layar itu tidak lagi membangun ulang daftar tersaring di setiap notifikasi progres pemindaian.
- **Sentuhan art cache dibatasi.** Cache artwork memperbarui timestamp file paling sering tiap 10 menit per cover, bukan lagi satu panggilan filesystem per tile hanya untuk menjaga urutan cache.
- **Regex scan di-hoist.** Parsing nama file hasil pemindaian dan grouping duplikat meng-hoist regex-nya, sehingga pemindaian penuh tidak lagi mengkompilasi pola per file.
- **Verifikasi.** 185 test lolos, termasuk guard baru yang mengunci regex yang di-hoist, view playlist dan daftar favorit yang di-cache, serta sentuhan art cache yang di-throttle; flutter analyze: no issues.

## Perbaikan bug

- **Tanpa perubahan perilaku.** Semua optimasi di rilis ini bersifat internal; hasil pencarian, urutan sort, favorit, serta daftar artwork dan lirik yang hilang tetap berperilaku persis seperti sebelumnya.

## v2.9.7

Rilisan pemangkasan beban murni tanpa fitur baru, meringankan search, sort, dan update baris.

## Peningkatan

- **Matching pencarian di isolate.** Fuzzy match dan pass salah ketik pindah ke isolate latar, jadi tidak lagi berjalan di frame saat kamu mengetik, dan teks per lagunya dibangun sekali per versi pustaka alih-alih setiap ketukan.
- **Update satu baris.** Favorit, rename, dan refresh metadata satu lagu kini menambal baris itu di memori alih-alih query ulang, sort ulang, dan membangun ulang semua konsumen.
- **Pemutar berbasis indeks.** Layar pemutar mencari lagu yang diputar lewat indeks, bukan memindai seluruh pustaka di setiap notifikasi pemutaran.
- **Sort dihitung sekali.** Key sort dihitung sekali per lagu, jadi sort tidak lagi mengecilkan kedua sisi di dalam setiap perbandingan, yang dulu mengalokasikan ratusan ribu string per pemuatan.
- **Verifikasi.** 178 test lolos, termasuk guard baru yang mengunci jalur isolate untuk pencarian, tambal baris di memori, dan lookup indeks; flutter analyze: no issues.

## Perbaikan bug

- **Favorit tetap sinkron.** Perubahan favorit kini menaikkan versi pustaka yang menjadi gate daftar favorit, menjaga layar Favorit tetap sinkron dengan update in-memory yang lebih ringan.

## v2.9.6

Scan lebih cepat dan refresh metadata per lagu.

## Fitur baru

- **Refresh satu lagu.** Menu lagu kini punya aksi "Scan metadata" yang mengambil judul, cover, genre, dan lirik untuk satu lagu itu saja tanpa menyentuh pustaka lain.

## Peningkatan

- **Scan di thread latar.** Cek folder, fallback judul, dan penyiapan tulisan kini berjalan di isolate latar, jadi UI tetap responsif saat ribuan lagu discan.
- **Lookup di thread latar.** Lookup iTunes dan lirik tidak lagi berjalan di thread utama, jadi pengambilan metadata tidak lagi memblokir frame saat scan massal.
- **Startup lebih ringan.** Pass metadata latar mulai 5 detik setelah frame pertama, bukan berjalan inline.
- **Verifikasi.** 169 test lolos dan flutter analyze: no issues.

## Perbaikan bug

- **Error build diperbaiki.** Guard `mounted` yang hilang membuat build CI gagal.
- **Perlindungan captive portal.** Hanya jawaban yang benar-benar terlihat seperti iTunes atau lyrics.ovh yang disimpan sebagai miss "tidak ditemukan", sedangkan halaman HTML, respons 5xx, dan kejutan lain tetap bisa dicoba ulang alih-alih mengunci lagu selama 90 hari.
- **Kecualian folder tersembunyi.** Kecualian folder tersembunyi berperilaku persis seperti sebelumnya di jalur isolate baru, termasuk path bergaya Windows.
- **Test lintas line ending.** Guard pemeriksaan sumber tidak lagi bergantung pada line ending, jadi lolos di checkout Windows juga.

## v2.9.5

Scrolling lebih ringan untuk pustaka besar dan teks default lebih kecil.

## Peningkatan

- **Scrolling pustaka lebih mulus.** Scroll listener tidak lagi memanggil `setState` di setiap fling, jadi scrolling pustaka besar tidak lagi membekukan atau mengganggu penanganan gesture di daftar dengan ribuan lagu.
- **Teks default lebih kecil.** Aplikasi dibuka dengan skala teks default 0.85 sehingga lebih banyak baris muat di layar tanpa scroll.
- **Pencarian cover di memori.** Indeks cover dibangun sekali saat startup, jadi scrolling tidak lagi menyentuh disk per frame.
- **Verifikasi.** 169 test lolos dan flutter analyze: no issues.

## v2.9.4

Rilis stabilitas: pembacaan database tidak lagi crash pada baris yang korup.

## Perbaikan bug

- **Cast data korup.** Cast `as int` tanpa guard pada data database yang korup menyebabkan crash di tujuh tempat; kini dijaga sehingga baris korup dilewati, bukan crash.

## v2.9.3

Rilis perbaikan keamanan: temuan audit keamanan diperbaiki, termasuk URL injection, validasi content-type, dan path traversal.

## Peningkatan

- **Perbaikan audit.** URL injection diblokir, cover yang diunduh diverifikasi dari content-type-nya, dan path traversal di restore backup ditolak.

## v2.9.2

Memperbaiki streak pendengaran yang putus di malam pergantian DST, 404 captive portal yang mengunci lagu sebagai tidak ditemukan, dan dashboard yang mengabaikan folder tersembunyi.

## Peningkatan

- **Verifikasi.** 169 test lolos dan flutter analyze: no issues.

## Perbaikan bug

- **Streak DST diperbaiki.** Perhitungan streak memakai pengurangan 24 jam, yang bisa jatuh di jam 23 pada malam pergantian daylight saving time dan memotong streak satu hari lebih awal.
- **404 captive portal.** Captive portal (WiFi hotel, bandara, kampus) bisa mengembalikan 404 dengan body HTML untuk URL iTunes, yang dulu diperlakukan sebagai hasil "lagu tidak ada di iTunes" yang definitif dan mengunci metadata setiap lagu yang terdampak sebagai tidak tersedia selama 90 hari; kini hanya respons yang benar-benar terlihat seperti iTunes yang dicatat sebagai miss.
- **Folder tersembunyi di dashboard.** Lagu dari folder tersembunyi dulu masih ikut dihitung, ditampilkan di "belum pernah diputar", dan "putar semua" akan memulai lagu yang sengaja disembunyikan; dashboard kini menghormati folder tersembunyi.

## v2.9.1

Rilis stabilitas: crash saat startup, pengaturan yang tidak tersimpan, dan lagu yang hilang setelah scan kini diperbaiki.

## Perbaikan bug

- **Crash saat startup.** Perbaiki crash yang terjadi saat membuka aplikasi.
- **Pengaturan tersimpan.** Pengaturan kini tersimpan dengan benar.
- **Lagu hilang.** Lagu yang hilang setelah scan kini terdeteksi.

## v2.9.0

Pencarian yang memaafkan salah ketik, sehingga salah ketik kecil tetap menemukan lagu yang benar.

## Fitur baru

- **Pencarian tahan salah ketik.** Pencarian kini memaafkan huruf tertukar dan kesalahan tunggal, jadi "fadde" atau "wlaeker" menemukan "Faded" dan "Walker", dengan hasil yang cocok persis selalu didahulukan agar tebakan yang hanya mirip tidak bisa mendorong lagu yang benar-benar kamu ketik ke bawah daftar.
- **Saran ejaan saat kosong.** Jika pencarian tidak mengembalikan apa pun dan ada kata yang mirip, layar kosong menawarkan kata itu sebagai saran satu ketukan.

## Peningkatan

- **Kata pendek persis.** Kata empat huruf atau lebih pendek dicocokkan persis, karena satu kesalahan saja akan cocok dengan hampir seluruh kamus.
- **Batas kesalahan per panjang.** Kata lima dan enam huruf boleh satu kesalahan, dan kata tujuh huruf atau lebih boleh dua.
- **Huruf tertukar dihitung satu.** Huruf yang tertukar dihitung sebagai satu kesalahan, sedangkan Levenshtein biasa menghitungnya dua dan memaksa toleransi yang terlalu longgar sampai pencarian tidak berguna.
- **Batas dua kesalahan.** Lebih dari dua kesalahan tidak ditebak, karena saran yang salah lebih buruk daripada tidak ada saran, dan hasil yang salah lebih buruk daripada tidak ada hasil.
- **Verifikasi.** 169 test lolos, termasuk suite khusus untuk jarak edit, aturan toleransi, dan logika saran.

## v2.8.0

Rilis ini menghadirkan kontrol waktu lirik, equalizer lebih halus, dan dashboard lebih tenang.

## Fitur baru

- **Kontrol waktu lirik.** Lirik sinkron sekarang membaca tag offset standar dari file .lrc, yang dipakai banyak lagu, plus dua tombol untuk menggeser lirik 100 ms ke arah mana pun; koreksinya kembali ke nol saat lagu berganti, karena pengaturan waktu yang disetel untuk satu lagu tidak berarti apa-apa di lagu berikutnya.

## Perbaikan bug

- **Lirik panjang scroll.** Lirik panjang sekarang ikut bergulir ke baris aktif: highlight bisa berubah sementara teks yang terlihat membeku, semakin sering semakin panjang liriknya, karena baris di luar viewport tidak pernah dibangun.
- **Slider EQ stabil.** Slider equalizer tidak lagi melawan dirinya sendiri: menggeser satu band memicu puluhan tulisan yang saling menimpa dan gambar ulang tiap pixel, sehingga kurva bisa berhenti di campuran nilai.
- **Status EQ jujur.** Equalizer memberi tahu apakah ia bekerja: Pengaturan kini menampilkan EQ aktif atau EQ tidak tersedia di perangkat ini, bukan berpura-pura.
- **Acak ingat riwayat.** Acak pintar ingat lagu yang belum kamu dengar lama: setelah tiap app ditutup, separuh peringkat ini mati sehingga semua lagu terlihat sama-sama lama tidak diputar.
- **Notifikasi stabil.** Notifikasi tidak lagi bisa beku selamanya: permintaan stop dari Android atau headset dulu melepas handler untuk sisa sesi, setelah itu judul, posisi, dan tombol acak berhenti bergerak.
- **Hitungan dashboard akurat.** Hitungan dashboard kini sesuai dengan yang kamu lihat: lagu dari folder tersembunyi masih ikut dihitung, ditampilkan, dan bisa diputar, sehingga dashboard bisa mengklaim lebih banyak lagu daripada yang library perlihatkan.
- **Pindah playlist jelas.** Memindahkan playlist ke folder tidak lagi bisa gagal diam-diam: perpindahan yang gagal dulu menutup dialog tanpa pesan apa pun.
- **Pengaturan tersimpan.** Pengaturan selalu tersimpan: dua ketukan cepat bisa membuat nilai tersimpan tidak sesuai dengan layar sampai app ditutup.

## Peningkatan

- **Cover di luar thread.** Cover playlist dibuat di luar thread utama: menggabungkan empat gambar resolusi penuh di UI isolate membekukan app beberapa detik, dan cache lama hanya membandingkan jumlah lagu sehingga lagu yang tertukar memakai cover basi.
- **Cover di memori.** Pencarian cover hanya di memori, diindeks sekali saat app mulai.
- **Collage atomik.** Penulisan collage bersifat atomik, jadi proses yang mati di tengah tidak lagi meninggalkan cover setengah jadi yang terbaca utuh.
- **139 test.** 139 test mencakup parsing offset lirik, serialisasi equalizer, pelepasan handler, sidik jari collage, dan filter folder dashboard.

## v2.7.1

Crossfade dan equalizer akhirnya bekerja di rilis ini.

## Perbaikan bug

- **Transisi mulus.** Crossfade tidak lagi rusak di setiap transisi: lagu yang selesai memunculkan event penyelesaian normal di tengah fade-nya sendiri, yang memicu lagu berikutnya, membatalkan fade, dan memulai ulang lagu yang sedang masuk dari detik nol, sehingga yang terdengar adalah lompatan bunyi, bukan transisi halus; sekarang handler penyelesaian menyingkir selagi fade berjalan.
- **Equalizer berfungsi.** Equalizer sekarang benar-benar mengubah suara: plugin audio tidak pernah menjawab perintahnya sendiri, jadi setiap perubahan preset dan slider kehabisan waktu dan tidak ada gain yang sampai ke output; sekarang perintah dikirim tanpa menunggu, kesiapan dikonfirmasi lewat panggilan yang benar-benar menjawab, dan level band dikirim dalam dB tanpa dikali dua, yang membuat HP kamu diminta +40 dB, di luar rentang yang diizinkan.
- **Repeat one bersih.** Repeat one tidak lagi menyisakan suara kedua: saat ada crossfade, player lain tetap memutar lagu yang sedang fade dengan suara pelan di belakang.
- **Duplikat lebih akurat.** Pencari duplikat tidak lagi menghapus rekaman berbeda: versi studio dan versi live lagu yang sama dianggap duplikat, dan hapus semua duplikat menghapus versi live beserta anggota playlist dan riwayatnya; album dan durasi kini ikut dicocokkan, dan setiap penghapusan diperiksa.
- **Daily Mix responsif.** Daily Mix dan Unplayed mengikuti perubahanmu: menyembunyikan folder atau scan ulang kini memperbaruinya, bukan tetap memuat lagu tersembunyi sampai app ditutup.
- **Folder tersembunyi dihormati.** Most Played menghormati folder tersembunyi: lagu dari folder yang kamu sembunyikan tidak lagi muncul dan bisa diputar di sana.
- **Loop A-B bertahan.** Pasang loop A-B saat crossfade jalan sekarang bertahan, bukan hilang sedetik kemudian.
- **Tanpa akses disk.** Cover album tidak lagi menyentuh disk saat scrolling, karena pencarian cover berjalan di setiap rebuild tiap baris.

## Peningkatan

- **Edit massal satu batch.** Edit massal satu batch, bukan satu muat ulang per lagu: mengedit 500 lagu sebelumnya memuat ulang seluruh pustaka 500 kali dan membuat app beku.
- **Cover di memori.** Pencarian cover hanya di memori, dengan satu indeks yang dibangun saat app mulai.
- **127 test.** 127 test mencakup regression test baru untuk balapan crossfade, satuan equalizer, pencocokan duplikat, batch edit massal, dan penanganan folder tersembunyi.

## v2.7.0

Rilis ini menghentikan scan yang menghapus metadata kamu.

## Perbaikan bug

- **Metadata aman.** Scan ulang tidak lagi menghapus metadata hasil enrich: setiap scan device menulis ulang lagu yang sudah dikenal sebagai baris baru yang hanya berisi tag dari file, dan SQLite REPLACE menghapus baris lama sebelum insert, sehingga setiap tarik ke bawah untuk refresh dan setiap scan otomatis saat app dibuka menghapus album cover, genre, region, dan lirik hasil enrich plus mengundo edit metadata manual; sekarang lagu yang sudah ada hanya menerima fakta yang benar-benar berasal dari file, seperti path dan durasinya.
- **Tidak ada balapan scan.** Dua scan yang tumpang tindih tidak lagi bisa menghapus lagu yang baru ditambahkan: dua scan yang jalan bersamaan membandingkan tabel lagu dengan snapshot device masing-masing, sehingga scan yang lebih lambat menghapus lagu yang baru saja di-insert scan yang lebih cepat beserta anggota playlist dan riwayat listenednya; scan kedua sekarang diabaikan selama satu berjalan, dan pembersihan memakai snapshot yang diambil sebelum scan dimulai.
- **Ambil dari internet menyimpan.** Ambil dari internet sekarang benar-benar menyimpan: di Edit Metadata tombolnya mengisi form dengan nilai baru tapi tidak menulis apa pun ke database, jadi begitu layar ditutup semua hilang padahal snackbar tetap bilang berhasil; sekarang hasilnya disimpan, request benar-benar ke jaringan bukan memutar cache yang bisa sudah 30 hari, dan aplikasi memberi tahu kalau permintaan dilewati karena rate limit.
- **Ketukan Riwayat jalan.** Ketuk baris di Riwayat tidak lagi gagal diam-diam: memutar lagu yang file-nya hilang melempar error yang tidak tertangani, jadi ketukannya tidak terjadi tanpa pesan apa pun.
- **Angka dashboard segar.** Bersihkan riwayat kini menyegarkan angka dashboard, karena kartu ringkasan di-cache 10 menit sementara daftar detail selalu diambil segar, jadi satu layar bisa menampilkan dua versi angka yang berbeda.

## Peningkatan

- **Notifikasi lebih ringan.** Notifikasi tidak lagi membangun ulang seluruh antrean tiap perubahan state: media session membuat satu objek per lagu antrean sebelum sempat mengecek apakah antrean berubah, dan itu boros saat menggeser volume atau mengubah kecepatan.
- **Rescan jujur.** Rescan manual jujur soal rate limit, bukan melaporkan berhasil padahal tidak ada yang diambil.
- **119 test.** 119 test mencakup regression suite baru untuk mencegah metadata terhapus, balapan antar scan, dan rescan yang tidak menyimpan supaya tidak bisa kembali lagi.

## v2.6.2

Rilis ini menghadirkan penulisan playlist lebih ringan dan import M3U lebih aman.

## Perbaikan bug

- **Import M3U akurat.** Import M3U tidak lagi menambah lagu yang salah: kalau sebuah entry hanya cocok dari nama file dan beberapa lagu punya nama sama, aplikasi mengambil yang pertama secara acak, dan nama yang ambigu kini dilaporkan sebagai tidak cocok, bukan ditebak.
- **Lagu fade-in aman.** Bersihkan antrean tetap menyisakan lagu yang sedang fade-in, karena menekan tombol itu saat crossfade berjalan bisa menghapus lagu yang sedang terdengar.
- **Durasi header akurat.** Durasi pustaka di header selalu akurat, karena sekarang dijumlahkan sekali per pemuatan dan disesuaikan saat lagu dihapus.

## Peningkatan

- **Satu transaksi.** Menambah banyak lagu ke playlist kini satu transaksi, bukan membaca ulang seluruh playlist dan posisi baris untuk tiap lagu, sehingga merge, tambah massal, atau import M3U tidak lagi berjalan kuadratik dan pemilihan besar tidak terasa lambat.
- **Update pustaka sekali.** Hapus duplikat memperbarui pustaka sekali, bukan membangun ulang peta baris dan peta A-Z untuk tiap baris yang dihapus.
- **Restore backup efisien.** Restore backup mengecek id lagu dengan satu query dan memasukkan anggota playlist dalam satu transaksi, bukan satu round trip per anggota.
- **Header lebih ringan.** Header tidak lagi menjumlahkan ulang seluruh durasi tiap rebuild, dan itu sumber utama tersendat saat scan metadata.
- **114 test.** 114 test mencakup pencocokan path M3U dan kasus nama file ambigu, supaya lagu yang salah tidak bisa kembali diam-diam.

## v2.6.1

Rilis ini berisi perbaikan audit untuk v2.6.0.

## Perbaikan bug

- **Riwayat aman.** v2.6.0 menghapus riwayat lebih dari 12 bulan secara otomatis saat upgrade database, dan karena total di dashboard dihitung dari riwayat itu tanpa filter tanggal, Total listened, Top songs, Top artists, dan grafik jam bisa menyusut tanpa jejak; sekarang pembersihan jadi aksi yang kamu jalankan sendiri di Pengaturan, dan dialognya menyebutkan terus terang bahwa angka tersebut akan turun.
- **Pragma benar-benar berlaku.** WAL dan pragma lain dijalankan dari dalam transaksi migrasi, tempat SQLite menolak pergantian journal mode dan kegagalannya ditelan; sekarang keduanya dijalankan sebelum transaksi dan hasilnya diverifikasi.
- **Startup tidak tertahan.** Prune jalan di dalam transaksi migrasi meski komentarnya bilang fire and forget, sehingga database ikut tertunda.
- **Perbandingan tanggal benar.** Perbandingan tanggal pada pembersihan riwayat kini benar, jadi entri hasil restore backup dengan offset timezone tidak lagi berisiko terhapus.
- **Index cocok dengan sort.** Index artis dan album memakai collation berbeda dari query, jadi SQLite mengabaikannya dan setiap sort tetap full scan; index juga dicoba ulang setiap buka, sehingga index yang gagal sekarang akan pulih sendiri.
- **Index A-Z selalu baru.** Lompat A-Z dan hasil search tidak lagi basi saat metadata berubah tanpa jumlah lagu berubah, misalnya setelah scan metadata.
- **Jadwal tidur andal.** Ada flag sisa yang bisa menghentikan playback setelah lagu pertama, dan sheet tidak memperbarui tampilan saat sesi terjadwal dimulai selagi sheet terbuka.
- **Kecepatan diingat.** Kecepatan dan nada diingat setelah app ditutup, dan menggeser slider tidak lagi membangun ulang seluruh layar player tiap frame.
- **Pilih semua aman.** Operasi pilih semua dibatasi jumlahnya, penulisan massal diproses bertahap, dan pesan hasil sekarang melaporkan apa yang benar-benar terjadi, bukan jumlah yang diminta.
- **Baris tidak meluber.** Baris list tidak lagi meluber saat pengaturan ukuran teks dinaikkan.
- **Search lebih stabil.** Hasil search tidak lagi dibangun ulang seluruhnya tiap play atau pause, dan kerja pengelompokan di-cache, tidak diulang tiap update progres scan.

## Peningkatan

- **Paritas lokalisasi dijaga.** Paritas lokalisasi dijaga test: setiap key English harus ada di Indonesian dengan placeholder yang sama.
- **Test regresi prune.** Test regresi mencegah pembersihan riwayat otomatis agar tidak kembali lagi.

## v2.6.0

Rilis ini menghadirkan daftar penuh, kontrol kecepatan, dan acak pintar.

## Fitur baru

- **List penuh.** Semua list sekarang menampilkan seluruh isi tanpa tombol Load more, dan scroll tetap halus di pustaka besar.
- **Lompat A-Z instan.** Lompat A-Z instan lewat peta huruf di memori, dan shuffle atau putar selalu mencakup semua lagu.
- **Lompat ke kini.** Tombol lompat ke lagu yang sedang diputar muncul saat lagu itu berada di luar layar.
- **Pilih semua.** Kamu bisa memilih semua baris langsung dari bar multi-select.
- **Kecepatan dan nada.** Kecepatan putar 0.5x sampai 2.0x plus kontrol nada, berlaku langsung dan bisa direset, tersedia dari chip di player.
- **Acak pintar.** Acak pintar memprioritaskan lagu yang jarang diputar dan lama tidak diputar.
- **Jadwal tidur harian.** Jadwal tidur harian menjalankan sleep timer 30 menit secara otomatis pada jam pilihan.
- **Tombol Putar semua.** Tombol Putar semua dan Acak kini tersedia di layar Album, Artis, dan Genre.

## Peningkatan

- **Database lebih cepat.** Database berjalan di mode SQLite WAL dengan pragma yang dioptimasi, baca memory mapped, plus index baru untuk artis, album, judul, dan waktu putar.
- **Riwayat dipangkas.** Riwayat pendengaran dibersihkan otomatis (12 bulan, dengan batas baris) agar database tetap kecil.
- **Search lebih ringan.** Search tidak lagi memakai paging: hasil dirender lazy dengan debounce 250 ms dan penjaga hasil basi.
- **Thumbnail lebih kecil.** Cover di semua list di-decode pada ukuran kecil, menghemat memori dan mengurangi lag.

## Perbaikan bug

- **Link browser kembali.** Cari lirik di Google (dan link developer) kembali bisa membuka browser, karena aplikasi tidak bisa melihat browser apa pun di Android 11 ke atas tanpa deklarasi package visibility, dan sekarang tidak lagi bergantung pada pengecekan canLaunch yang selalu gagal di sana.

## v2.5.0

Gabungkan playlist, buat equalizer custom, dan ganti ke tema AMOLED hitam pekat.

## Fitur baru

- **Gabung playlist.** Gabungkan satu playlist ke playlist lain, lewati yang duplikat.
- **Lirik hilang.** Daftar lirik yang hilang dengan fetch ulang massal.
- **Crossfade bisa diatur.** Durasi crossfade bisa diatur dari 0 sampai 12 detik.
- **Equalizer custom.** Equalizer custom 5-band.
- **Tema AMOLED.** Opsi tema hitam pekat AMOLED.
- **Shortcut dan ukuran teks.** Shortcut launcher dan pengaturan ukuran teks tersedia.

## v2.4.1

Perbaikan resume yang bisu, preset equalizer yang terdengar, dan kredit developer yang jujur.

## Perbaikan bug

- **Resume bisu.** Pause lalu resume tidak lagi bisu; resume tidak lagi celup lewat volume nol, dan play yang gagal melaporkan error lalu retry.
- **Preset terdengar.** Equalizer kini memakai skala millibel yang benar, jadi preset benar-benar terdengar.
- **Shuffle se-library.** Shuffle dan putar di Semua Lagu mencakup seluruh library, bukan cuma baris ter-render, dan lompat A-Z memuat halaman bila perlu.
- **Kredit jujur.** About menampilkan versi asli plus kredit developer yang rapi dengan logo.

## v2.4.0

Ulangi segmen lagu untuk latihan dan aksi cepat dari ikon aplikasi.

## Fitur baru

- **Ulangi A-B.** Ulangi segmen lagu mana pun untuk latihan.
- **Edit massal.** Ubah genre dan artist banyak lagu sekaligus.
- **Shortcut launcher.** Acak favorit dan lanjutkan mendengarkan langsung dari ikon app.
- **Ukuran teks.** Atur ukuran teks dari kecil sampai sangat besar.

## Peningkatan

- **Artwork lebih mulus.** Artwork tampil lebih mulus dengan image update tanpa kedip.

## v2.3.2

Equalizer yang lebih andal dan logo resmi aplikasi.

## Fitur baru

- **Logo resmi.** Ikon launcher dan logo splash Swara resmi.

## Peningkatan

- **UI lebih mulus.** Rebuild list selektif dan countdown terisolasi membuat UI lebih mulus.

## Perbaikan bug

- **Equalizer macet.** Ganti preset equalizer tidak lagi macet; call plugin kini timeout, bukan hang.
- **Resume bisu.** Pause lalu resume tidak lagi bisu karena operasi volume diserialisasi.
- **Antrean akurat.** Antrean notifikasi tetap benar dengan lagu duplikat dan reorder.

## v2.3.1

Perbaikan stabilitas mendalam di scan library, timer, lirik, dan startup.

## Perbaikan bug

- **Scan lebih aman.** Scan ulang library tidak lagi menghapus metadata hasil enrich dan edit manual.
- **Sleep timer.** Sleep timer kini jalan dengan crossfade aktif, dan repeat-one tetap konsisten.
- **Ketuk cepat.** Ketuk cepat tidak lagi memutar lagu yang berbeda dari yang tampil.
- **Retry lirik.** Gagal lirik saat offline di-retry, bukan diabaikan 90 hari.
- **Kontrol aksesibel.** Tombol repeat jadi button aksesibel, dan mini player serta chip sort punya ripple.
- **Startup lebih cepat.** Startup tidak lagi tertahan dialog izin notifikasi.

## v2.2.0

Equalizer yang benar-benar berfungsi dan perkakas library yang baru.

## Fitur baru

- **Equalizer beneran.** Equalizer yang berfungsi dengan 9 preset membentuk suara putar, tidak lagi sekadar visual.
- **Pencari duplikat.** Temukan lagu duplikat dan bersihkan sekaligus.
- **Cover hilang.** Daftar cover yang hilang dengan fetch ulang massal.
- **Folder playlist.** Susun playlist ke dalam folder.
- **Pencarian toleran.** Pencarian memaafkan kesalahan kecil, "faded alan walker" ketemu untuk "faded - alan walker".

## v2.1.0

Bagikan kartu rekap tahunan sebagai gambar dan nikmati antrean yang lebih pintar.

## Fitur baru

- **Rekap bisa dibagikan.** Bagikan kartu rekap tahunan sebagai gambar.
- **Antrean jadi playlist.** Simpan antrean putar sebagai playlist sekali ketuk.
- **Jadwal tidur.** Sleep timer pada jam tetap setiap malam.
- **Multi-select diperluas.** Multi-select diperluas ke hasil pencarian dan favorit.
- **Sortir album.** Album bisa diurutkan.
- **Kontrol antrean asli.** Notifikasi dan lockscreen kini memakai antrean asli dengan next/previous yang benar.

## v2.0.0

Semua sejak v1.6 dalam satu tonggak: aplikasi bilingual dengan Inggris sebagai bahasa utama, smart playlist, lirik sinkron, backup dan restore, rekap tahunan, plus build yang jauh lebih ringan dan cepat.

## Fitur baru

- **UI English-first.** Antarmuka Inggris kini jadi default, dengan Bahasa Indonesia di Pengaturan (390+ string terlokalisasi).
- **Smart auto-playlists.** Daily Mix dan Unplayed dibuat secara otomatis.
- **Lirik sinkron.** Lirik LRC tersinkron dengan highlight mengikuti lagu.
- **Sleep timer.** Sleep timer dengan fade-out yang lembut.
- **Backup dan restore.** Backup dan restore data lewat JSON.
- **Onboarding.** Alur onboarding saat pertama dibuka.
- **Rekap tahunan.** Rekap tahunan, streak, dan genre teratas bulan ini.
- **Import dan berbagi.** Import M3U, berbagi lagu, dan kolase cover playlist.

## Peningkatan

- **Di balik layar.** APK per arsitektur, list paging SQL, player lazy, fetch metadata ditunda dengan cache, lirik gzip, dan nol masalah `flutter analyze` dengan 75 test lolos.

## v1.9.1

Rilis ini menghadirkan import M3U, berbagi lagu, dan streak.

## Fitur baru

- **Import M3U.** Import playlist dari file .m3u/.m3u8, dicocokkan ke library.
- **Berbagi lagu.** Bagikan lagu (info plus file audio) dari menu lagu.
- **Streak harian.** Dashboard menampilkan streak harian dan genre teratas bulan ini, dengan agregat ter-cache.
- **Cold start lebih cepat.** Inisialisasi paralel di balik splash screen membuat cold start lebih cepat.

## Peningkatan

- **Cover remote di-cache.** Cover art remote di-cache di disk (LRU 100MB), bukan diunduh ulang tiap buka app.
- **Playlist on-demand.** Data playlist dimuat saat dibutuhkan, dan font ikon yang tak terpakai dibuang.

## v1.9.0

Rilis ini menghadirkan playlist pintar dan lirik sinkron.

## Fitur baru

- **Smart playlist otomatis.** Smart playlist otomatis Daily Mix (25 lagu segar tiap hari, bisa diacak ulang) dan Unplayed dirawat otomatis.
- **Lirik sinkron.** Lirik sinkron (LRC) dengan highlight mengikuti lagu dan auto-scroll, plus toggle tampilan biasa.
- **Sleep timer memudar.** Sleep timer memudarkan volume, bukan berhenti mendadak.
- **Backup dan restore.** Export dan import playlist, favorit, dan riwayat sebagai JSON, plus info ukuran dan bersih-bersih cache cover album.
- **Onboarding pertama.** Rilis ini menghadirkan onboarding saat pertama dibuka.
- **Toggle notifikasi jelas.** Tombol shuffle/repeat notifikasi kini jelas aktif atau tidak.
- **UI dipoles.** Padding konsisten, loading skeleton, empty state rata tengah, dan touch target 48px memoles UI.

## Peningkatan

- **Cache lirik lebih lama.** Hasil fetch lirik di-cache lebih lama, dan lirik sinkron tersimpan lokal.

## v1.8.3

Rilis ini membuat pemakaian data lebih hemat dan memori lebih ringan.

## Fitur baru

- **Playlist on-demand.** Data playlist kini dimuat saat dibutuhkan, bukan saat startup.

## Peningkatan

- **Negative cache lirik.** Lirik yang tidak ketemu diingat (negative cache 90 hari), bukan di-fetch ulang tiap buka lagu.
- **Satu HTTP client.** Satu HTTP client bersama untuk semua traffic metadata (koneksi tidak diulang-ulang).
- **Cover ukuran tampil.** Cover album di-decode sesuai ukuran tampil (thumbnail untuk tile, penuh hanya di player).

## v1.8.2

Rilis ini membuat instalasi lebih ramping dan baterai lebih hemat.

## Fitur baru

- **Hanya arsitektur HP.** Kini hanya arsitektur HP yang dipublish (arm64 + armv7), tidak ada lagi build khusus emulator di download.
- **Widget test pertama.** Widget test pertama hadir di antara total 67 test.

## Peningkatan

- **Metadata di-cache.** Respons metadata di-cache di disk (30 hari, miss 90 hari) sehingga install ulang tidak fetch ulang semuanya.
- **Lirik terkompresi.** Lirik disimpan terkompresi gzip di database.
- **Position stream tidur.** Position stream tidur saat pause, dan sync notifikasi lebih sedikit kerja redundan.
- **Widget image bawaan.** Dependency image-caching yang berat dibuang, diganti widget image bawaan.

## v1.8.1

Rilis ini menghadirkan download lebih ringan dan startup lebih cepat.

## Fitur baru

- **APK per arsitektur.** Download build kecil sesuai HP, bukan satu APK universal.
- **List panjang berhalaman.** List panjang (Semua Lagu, Search) dirender per halaman 200 dengan tombol Muat lagi.
- **Unit test pertama.** Unit test pertama hadir: 46 test untuk parsing nama file dan helper formatting.

## Peningkatan

- **Download lebih kecil.** Download jauh lebih kecil via split-per-ABI, obfuscation, resource dipangkas, dan R8 keep rules dipersempit.
- **Tampil lebih cepat.** Daftar lagu muncul tepat setelah frame pertama; fetch metadata berat ditunda dan backoff saat rate limit.
- **Player kedua lazy.** Player audio kedua kini dibuat lazy hanya saat crossfade aktif.
- **Sync lebih ringan.** Sync notifikasi melewati kerja redundan tiap detik, dan animasi indikator berhenti saat pause.

## Perbaikan bug

- **Build CI jujur.** Step build CI tidak lagi menelan failure asli.

## v1.8.0

Rilis ini menjadikan English bahasa default aplikasi, dengan Bahasa Indonesia sejauh satu ketukan di Pengaturan.

## Fitur baru

- **Default English.** UI aplikasi kini default English; ganti ke Bahasa Indonesia kapan saja di Pengaturan, diingat antar sesi.
- **Section Bahasa.** Section Bahasa baru di Pengaturan menawarkan opsi English dan Bahasa Indonesia.

## Peningkatan

- **Lokalisasi ARB.** Seluruh ~390 string user-facing pindah ke file lokalisasi ARB (satu sumber utama, tidak lagi tercecer di tiap layar).
- **Komentar kode English.** Komentar kode diterjemahkan ke English di seluruh codebase.

## Perbaikan bug

- **Pesan terlokalisasi.** Pesan validasi, error, dan konfirmasi kini ikut bahasa yang dipilih, termasuk error level provider.
- **intl di-bump.** intl di-bump mengikuti kebutuhan flutter_localizations.

## v1.7.0

Rilis ini bersih-bersih besar di balik layar: kebocoran player diperbaiki, query database dioptimalkan, dan aksi massal jadi instan.

## Fitur baru

- **Favorit massal.** Pilih banyak lagu dan favoritkan semuanya dalam satu aksi.
- **Status error dashboard.** Dashboard menampilkan status error dengan tombol coba lagi, tidak loading selamanya saat database gagal.
- **Label sleep-timer live.** Label sleep-timer mode jumlah lagu ter-update secara live.

## Peningkatan

- **Query tersering satu JOIN.** Query lagu tersering kini satu JOIN, tidak lagi memuat seluruh library ke memori, dengan index database baru untuk sorting dan query dashboard.
- **Folder satu query.** Layar folder cukup satu query lalu grouping di memori (sebelumnya satu full scan per folder).
- **Pencarian di-debounce.** Input pencarian di-debounce dan hasil dihitung sekali per build.
- **Dashboard paralel.** Dashboard memuat semua statistik secara paralel.
- **Edit lirik dihormati.** Auto-fetch lirik tidak lagi menimpa edit manual judul/artis/album.
- **Migrasi Flutter 3.47.** Kode dimigrasikan ke API Flutter 3.47 (RadioGroup, onReorderItem, withValues).
- **Analisis bersih.** Aplikasi terverifikasi dengan nol masalah `flutter analyze`.

## Perbaikan bug

- **Kebocoran player diperbaiki.** Kebocoran audio player dan stream-subscription diperbaiki (dispose benar, ikon play/pause tidak macet setelah crossfade).
- **Race antrean diperbaiki.** Race antrean saat menambah lagu ke antrean kosong diperbaiki.
- **Player crossfade diperbaiki.** Repeat/shuffle/speed kini tidak bekerja ke player internal yang salah saat crossfade.
- **Crash diperbaiki.** Crash dari judul/artis kosong, baris database korup, dan file art hilang di notifikasi diperbaiki.
- **Teks EQ diperbaiki.** Teks EQ yang menyesatkan diperbaiki (itu preset visual, tidak mengubah suara asli).
- **Service mati dihapus.** Notification service mati yang mereferensikan dependency yang sudah dibuang dihapus.

## v1.6.0

Rilis ini menghadirkan tab perpustakaan yang bisa dikonfigurasi dan koleksi yang didesain ulang.

## Fitur baru

- **Tab perpustakaan konfigurabel.** Halaman "Musik" berganti nama menjadi **Perpustakaan**, dengan tab yang bisa dikonfigurasi: **Lagu, Album, Artis, Folder, Genre** (aktif/nonaktif dan drag-and-drop lewat sheet pengaturan).
- **Tab Album baru.** Tab **Album** baru menampilkan grid cover art 2 kolom.
- **Koleksi didesain ulang.** Koleksi kini menampilkan 4 kartu akses cepat berwarna (**Favorit, Baru Ditambahkan, Baru Diputar, Paling Sering Diputar**) di atas daftar playlist.
- **Halaman Search baru.** Halaman **Search** baru (ikon kaca pembesar di AppBar) dengan filter: **Lagu, Album, Artis, Folder, Genre**.
- **Header collapsible.** Header collapsible hadir di semua halaman: tombol Mulai Putar + Acak naik saat di-scroll.
- **Popup A-Z.** Popup huruf A-Z pada scrollbar mengikuti posisi jari, dengan animasi fade-out.
- **Timer tidur dibangun ulang.** Timer tidur dibangun ulang dengan drum picker ala iOS (jam/menit atau jumlah lagu), countdown besar, dan tombol berhenti serta tutup.
- **Multi-select lagu.** Multi-select lagu via long-press: favoritkan atau tambahkan ke playlist sekaligus.
- **10 warna aksen.** 10 warna aksen kustom tersedia dan tersimpan antar sesi.
- **Preset EQ.** Preset EQ (Flat, Pop, Rock, Classical, Jazz, Electronic, Hip-Hop, Bass Boost, Vocal) hadir dengan visualizer animasi.
- **Dashboard dirombak.** Dashboard tidak lagi menduplikasi Koleksi: grafik aktivitas 7 hari, Top 5 lagu + artis, distribusi genre, lagu yang belum diputar.

## Peningkatan

- **Scan satu kali.** Musik langsung muncul dari database lokal; scan device hanya berjalan bila perlu atau setelah 30 menit.

## v1.4.0

Pemutaran di background kini memakai foreground service asli Android dengan MediaSession, jadi kontrol di notifikasi dan lockscreen akhirnya bekerja dengan benar.

## Fitur baru

- **Foreground service.** Kontrol musik kini memakai foreground service Android asli dengan MediaSession: kontrol di notifikasi dan lockscreen (play/pause/next/previous) akhirnya bekerja dengan benar, menggantikan notifikasi ikon biasa lama yang bisa membuat musik berhenti sendiri di background.
- **Label sleep timer hidup.** Hitung mundur sleep timer kini tampil langsung di halaman player (menit:detik atau jumlah lagu tersisa).

## Perbaikan bug

- **Indikator sedang diputar.** Indikator "sedang diputar" di Semua Lagu terupdate seketika saat lagu berganti; sebelumnya baru setelah keluar dan kembali ke halaman.
- **Indikator di mana-mana.** Folder, Playlist, dan Favorit kini menampilkan indikator "sedang diputar"; sebelumnya tidak.
- **Tanpa toast konfirmasi.** Notifikasi konfirmasi sleep timer yang menutupi tombol kontrol player dihapus.
- **Player lebih bersih.** Teks "Ketuk cover untuk lihat lirik" dihapus agar player lebih bersih.

## v1.3.0

Rilis ini adalah perombakan stabilitas mendalam: pemindaian yang aman dan tidak pernah menghapus pustaka secara tak terduga, sleep timer kustom yang berfungsi, dan repeat yang sadar crossfade.

## Peningkatan

- **Sortir di mana-mana.** Sortir A-Z, Z-A, Artis, dan Baru Ditambahkan kini tersedia di Folder, Favorit, dan Playlist.
- **A-Z di koleksi.** Navigasi A-Z di scrollbar kini tersedia di Folder dan Favorit.
- **Ingat sortir.** Pilihan sortir diingat per halaman.
- **Scan hanya manual.** Scan metadata tidak lagi berjalan otomatis saat buka aplikasi, hanya saat diminta.
- **Gerak lebih halus.** Transisi dan animasi item lebih halus di semua halaman.
- **Pelindung data scan.** Scan tidak pernah menghapus pustaka bila MediaStore tiba-tiba kosong (misalnya setelah reboot atau izin baru).
- **Judul stabil.** Judul lagu panjang tidak lagi berkedip saat ada notifikasi masuk.

## Perbaikan bug

- **Sleep timer kustom.** Sleep timer kustom (jam dan menit) kini benar-benar bisa diatur.
- **Sleep timer menghentikan.** Sleep timer benar-benar menghentikan musik; sebelumnya itu me-pause player yang salah.
- **Repeat dengan crossfade.** Repeat-one kini bekerja saat crossfade aktif.
- **Cocokkan awalan folder.** `/storage/Music` tidak lagi menampilkan lagu dari `/storage/Music2` dan folder bernama mirip.
- **Refresh folder.** Metadata folder ter-update langsung setelah scan, tanpa perlu keluar dari folder.
- **Reorder playlist.** Drag reorder playlist tidak lagi berkedip.
- **Hasil pencarian kosong.** Tombol Putar dan Acak nonaktif saat hasil pencarian kosong, mencegah crash RangeError.
- **Acak benar-benar acak.** Shuffle selalu mulai dari lagu yang benar-benar acak.
- **Notifikasi background.** Notifikasi kontrol musik lebih responsif di background.
- **Favorit saat simpan.** Status favorit tidak lagi ter-reset saat menyimpan edit metadata.
- **Kebocoran memori.** Perbaiki memory leak di halaman edit metadata dan error tersembunyi saat navigasi ke halaman yang sudah ditutup.

## v1.2.1

Tombol favorit akhirnya benar-benar toggle dan crossfade berjalan terus antar lagu, bukan hanya di transisi pertama.

## Perbaikan bug

- **Toggle favorit.** Tombol Favorit di menu titik tiga kini benar-benar toggle; sebelumnya selalu menambah, jadi lagu tidak pernah bisa di-unfavorite dari sana.
- **Crossfade berkelanjutan.** Crossfade kini berjalan terus antar lagu; sebelumnya hanya transisi pertama yang bekerja.
- **Crash dashboard.** Perbaiki crash dashboard saat menampilkan grafik 7 hari.
- **Acak selalu aktif.** Shuffle selalu mengaktifkan; sebelumnya bisa mematikan shuffle bila sudah aktif.
- **Baru ditambahkan.** Sort "Baru ditambahkan" kini memakai waktu tambah pustaka yang sebenarnya.
- **Cover ter-cache.** Album art kini di-cache lokal, tidak diambil ulang setiap saat.
- **Scan metadata per batch.** Scan metadata massal berjalan per batch: lebih cepat dan ramah ke API gratis.
- **Path tidak wajar.** Perbaiki potensi crash saat memindai file dengan path tidak wajar.

## v1.2.0

Navigasi cepat A sampai Z dan antrean putar yang bisa diatur membuat pustaka besar lebih cepat dijelajahi.

## Fitur baru

- **Lompat A-Z.** Navigasi cepat A sampai Z penuh, melompat ke huruf terdekat yang tersedia.
- **Antrean putar.** Antrean yang bisa diatur: seret untuk mengubah urutan, swipe kiri untuk menghapus.
- **Menu per lagu di semua tempat.** Menu per lagu yang lengkap (putar berikutnya, playlist, rename, edit, hapus) kini juga ada di Folder dan Favorit.
- **Tombol putar dan acak.** Tombol Mulai Putar dan Acak di Folder, Playlist, dan Favorit, tidak hanya di Semua Lagu.
- **Tampilan lirik.** Ketuk lirik untuk kembali ke tampilan cover; tombol edit lirik selalu terlihat.
- **Judul berjalan.** Judul lagu panjang otomatis bergulir rapi di halaman player.
- **Folder benar-benar tersembunyi.** Folder tersembunyi kini benar-benar tidak muncul di Semua Lagu.

## Perbaikan bug

- **Mini player.** Mini player kini langsung muncul begitu musik mulai, dari halaman mana pun.
- **Kontrol notifikasi.** Notifikasi kontrol musik kini punya izin dan tombol ikon yang benar.

Catatan: notifikasi kontrol musik masih dalam penyempurnaan dan bisa tidak stabil di beberapa perangkat.

## v1.1.0

Gestur, sleep timer, dan tema: rilis ini mengubah pemutar jadi pengalaman layar penuh yang bisa dioper dengan gestur yang mudah diingat.

## Fitur baru

- **Gestur swipe.** Swipe ke bawah di player untuk minimize; swipe kiri/kanan untuk lagu berikut/sebelumnya.
- **Lirik sekali ketuk.** Ketuk cover album untuk melihat lirik seketika; cari lirik lewat Google bila auto-fetch tidak menemukan.
- **Sleep timer dan kecepatan.** Sleep timer dengan durasi kustom; kontrol kecepatan 0.5x sampai 2x.
- **Cari dan sortir.** Pencarian lagu real-time; sortir A-Z/Z-A/genre/tanggal.
- **Folder dan rescan.** Sembunyikan folder dari library; scan ulang metadata per lagu atau sekaligus.
- **Pengaturan dan tema.** Halaman pengaturan dengan tema terang/gelap; animasi mulus di mana-mana.

## Perbaikan bug

- **Putar pertama.** Player kini langsung muncul saat pertama kali diputar; sebelumnya perlu putar dua kali.

## v1.0.0

Rilis pertama pemutar musik offline untuk Android, dibangun dengan Flutter: pindai koleksi dan aplikasi melengkapi judul, artis, album art, genre, dan lirik lewat internet, sementara semua data dengar tetap tersimpan lokal dan bisa diakses offline.

## Fitur baru

- **Pemutaran offline.** Pindai dan putar musik langsung dari penyimpanan HP.
- **Metadata otomatis.** Judul, artis, album art, genre, dan lirik diambil lewat internet saat diminta.
- **Dashboard.** Jam dengar 7 hari terakhir, lagu dan artis tersering, distribusi genre dan region.
- **Dasar pustaka.** Jelajah per folder; playlist kustom, favorit, dan baru diputar.
- **Kontrol pemutaran.** Shuffle, repeat (mati/semua/satu), dan sleep timer; edit metadata manual.
