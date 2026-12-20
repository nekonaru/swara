# Kebijakan Privasi

Swara adalah pemutar musik offline. Pustaka, playlist, riwayat mendengarkan dan pengaturanmu tetap di perangkatmu. Tidak ada akun, tidak ada analitik, tidak ada iklan dan tidak ada pelacakan, dan pengembang tidak mengumpulkan data pribadi apa pun.

## Yang disimpan di perangkatmu

- Jalur lagu dan metadata dari filemu, plus favorit, rating, label dan catatan.
- Playlist, preset antrean dan aturan koleksi pintar.
- Riwayat mendengarkan dan statistik yang dibangun darinya.
- Lirik, sampul album dan metadata yang di-cache dari pemindaian.
- Pengaturan seperti tema, bahasa, profil equalizer dan posisi pemutaran.
- Cadangan yang kamu ekspor, disimpan di tempat yang kamu pilih.
- Log diagnostik lokal (paling besar 256 KB) berisi error, hanya dipakai saat kamu membagikannya.

Menghapus aplikasi atau data-nya menghapus semuanya. Cadangan yang kamu simpan di tempat lain adalah milikmu untuk dihapus.

## Yang keluar dari perangkatmu

Swara hanya terhubung ke internet saat kamu memulai suatu tindakan:

| Tindakan | Yang dikirim | Ke |
|----------|--------------|----|
| Pemindaian metadata atau lirik | Judul lagu, artis dan album sebagai kata pencarian | iTunes Search API (Apple), lrclib |
| Unduh sampul album | Permintaan gambar untuk lagu yang cocok | Server gambar Apple |
| Cek pembaruan dan unduh APK | Permintaan HTTPS biasa | GitHub |
| Ekspor playlist Spotify | Data login dan playlist yang kamu minta ekspor | Spotify |
| Membuka tautan | Halaman yang kamu pilih | Browsermu (Google search, GitHub, halaman donasi) |
| Membagikan file | File yang kamu pilih, lewat lembar bagikan sistem | Aplikasi yang kamu pilih |

Layanan tersebut melihat alamat IP dan permintaanmu, seperti situs web mana pun. Kebijakan privasi mereka sendiri berlaku untuk mereka. Swara tidak punya server sendiri dan tidak mengirim apa pun ke pengembang.

Pemindaian tidak pernah berjalan sendiri, dan kamu bisa menghentikannya kapan saja. Tidak ada file lagu yang diunggah ke mana pun: hanya kata pencarian di atas yang dikirim.

## Izin

- Akses musik dan gambar, untuk memindai dan memutar filemu, serta menampilkan sampul album.
- Notifikasi dan foreground service media, agar kontrol pemutaran berfungsi dan musik tetap berjalan saat layar mati.
- Internet, untuk tindakan opsional di atas.
- Izin instalasi, hanya saat kamu memperbarui aplikasi dari APK.

## Anak-anak

Swara tidak mengumpulkan data dari siapa pun, termasuk anak-anak.

## Perubahan

Kebijakan ini ada di repositori open source, jadi setiap perubahan terlihat di riwayatnya di [github.com/nekonaru/swara](https://github.com/nekonaru/swara).

## Kontak

Pertanyaan atau masukan: buka issue di [github.com/nekonaru/swara/issues](https://github.com/nekonaru/swara/issues).
