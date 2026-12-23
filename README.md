<div align="center">
  <img src="assets/swara-mark.png" alt="Swara logo" width="120" />
  <h1>Swara: Offline Music Player</h1>
  <p><b>Play the music on your phone without internet, with metadata and lyrics fetched on demand,<br/>
  plus an analytics dashboard of your listening habits.</b></p>

  <a href="https://github.com/nekonaru/swara/releases"><img src="https://img.shields.io/github/v/release/nekonaru/swara?style=flat-square&color=blue" alt="Release" /></a>
  <a href="https://github.com/nekonaru/swara/actions/workflows/build.yml"><img src="https://github.com/nekonaru/swara/actions/workflows/build.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/Flutter-3.47-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Platform" />
  <img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="License" />
  <img src="https://img.shields.io/badge/Status-Active-brightgreen?style=flat-square" alt="Status" />
</div>

<br />

**English** | [Bahasa Indonesia](README.id.md)

> [!NOTE]
> Swara plays music straight from your phone storage. Core playback and library work fully offline. The network is only touched when you start a metadata or lyrics scan, when you tap "Check for updates", or when you open the Google lyrics search link. None of those happen on their own.

---

## Table of Contents

- [About](#about)
- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Display Language](#display-language)
- [Data Sources](#data-sources)
- [Privacy](#privacy)
- [Project Structure](#project-structure)
- [Development](#development)
- [Testing](#testing)
- [Continuous Integration](#continuous-integration)
- [FAQ](#faq)
- [Author](#author)
- [Disclaimer](#disclaimer)
- [License](#license)

---

## About

**Swara** is a lightweight Flutter app that plays music straight from your phone storage - no account, no ads, no internet needed for anything the player does day to day. It scans your collection once, then completes titles, artists, album art, genres and even lyrics over the internet whenever you start a scan yourself. A scan never starts on its own and can be stopped at any time. Your listening activity is summarized in an analytics dashboard, and everything works fully offline afterwards; the only other network calls are checking for app updates and opening the Google lyrics search link, both only when you ask.

> _"Your music collection, played in peace, even without internet."_

---

## Features

### Playback

| Feature | Description |
|---------|-------------|
| **Offline playback** | Scan and play music directly from phone storage |
| **Resume playback** | Picks up the last song at the same minute:second when the app opens again |
| **Per-song resume** | Every song continues from where it last stopped, even when the queue moved on |
| **Song bookmarks** | Save up to 20 named playhead positions per song, rename them, and jump back after a restart |
| **Headset unplug** | Playback pauses automatically when the headset is unplugged or the Bluetooth route is lost |
| **Background playback** | Real Android foreground service with MediaSession: notification and lockscreen controls (play/pause/next/previous) |
| **Home screen widget** | Album art, play/pause/prev/next controls, a progress bar and a favorite star, a self-ticking elapsed-time chronometer, and a tappable up-next queue on the home screen |
| **Quick Settings tile** | Play/pause from Android's notification shade with live track title and state, even when the app is backgrounded |
| **Android Auto** | Browse recent songs, playlists, folders, songs and the current queue with paging, plus voice play, all offline through Swara's MediaSession |
| **Notification actions** | Start a 15 minute sleep timer, favorite the current song, or jump 10 seconds back and forward directly from the media notification |
| **Shuffle and repeat** | Shuffle, repeat off / all / one, plus sleep timer by duration or song count |
| **Mini player** | Always visible on every page with a live progress line; playback speed and pitch control on the player screen |
| **Clean player controls** | Large centered play/pause with previous and next, a secondary row (shuffle, repeat, favorite, sleep timer, queue), and everything else under More |
| **Skip 10 seconds** | Seek back and forward from the media notification, headset buttons and Android Auto |
| **Song details** | Long-press any song for artist, album, genre, format, duration, size, file path and play count |
| **Playback settings** | Per-song and per-folder volume trim plus skip intro/outro points, inherited from folder defaults |
| **Smart shuffle** | Biases playback toward rarely played and long unplayed songs |
| **Forgotten Favorites** | Self-updating playlist of favorite songs unplayed for 90 days, rebuilt with the library |
| **A-B repeat** | Loop any song segment for practice |

### Sound

| Feature | Description |
|---------|-------------|
| **Real equalizer** | 9 presets shaping actual playback sound via the system DSP, plus a button that opens the system equalizer (Wavelet or the built-in one) |
| **Named EQ presets** | Save, name and recall multiple custom 5-band curves; the active one survives restarts |
| **Loudness normalization** | Native loudness DSP lifts quiet passages with a gentle target gain; toggle in Settings |
| **EQ profiles** | Pin a preset to a folder or genre; it applies automatically when a matching song starts, folder first |
| **ReplayGain** | Track gain tags are read once and applied, so loud songs come down to a consistent level |
| **Crossfade control** | Adjustable 0-12s transition plus custom 5-band EQ (same DSP path) |
| **Speed and pitch** | Playback speed 0.5x to 2.0x plus pitch control with live apply and reset |

### Sleep Timer

| Feature | Description |
|---------|-------------|
| **Gentle sleep timer** | Volume fades out instead of stopping abruptly |
| **Bedtime schedule** | Sleep timer for a fixed clock time every night |
| **Daily sleep schedule** | Auto start a 30 minute sleep timer at a chosen time every day |

### Metadata and Lyrics

| Feature | Description |
|---------|-------------|
| **On-demand metadata** | Titles, artists, album art, and genres via the iTunes Search API, from a scan you start yourself |
| **Stop any scan** | Metadata scans never start on their own, and every one of them can be stopped halfway with nothing lost |
| **Per-song metadata refresh** | "Scan metadata" in the song menu refetches one song from the internet |
| **On-demand lyrics** | Fetched via lrclib with lyrics.ovh as fallback, editable manually, Google search fallback |
| **Manual editing** | Fix metadata and lyrics per song when the scan gets it wrong |
| **Real file rename** | "Rename song" renames the actual music file where the OS allows it; if the OS refuses, only the library title changes and the app says so |
| **Tag writeback** | The metadata editor can also write title, artist and album to the OS media database, with a clear fallback when the OS refuses |
| **Synced lyrics** | Line-by-line lyrics that follow the song, with plain view fallback |
| **Lyric timing** | Reads the offset tag from .lrc files, lets you nudge lyrics by 100 ms, remembers the correction per song, and resets it in one tap |
| **Local .lrc files** | Import a sidecar .lrc file from your own storage or share the stored synced lyrics back out, fully offline |

### Library and Search

| Feature | Description |
|---------|-------------|
| **Multi-select** | Long-press to select many songs, then favorite or add to playlist in bulk |
| **Folder browsing** | Browse by source folder, hide folders from the library |
| **A-Z navigation** | Finger-following letter scrollbar for fast jumps |
| **Search** | Real-time search by title, artist, album, folder, or genre, with debounced input |
| **Lyrics search** | Search across stored lyrics offline with the Lyrics filter, timestamps stripped |
| **Forgiving search** | Finds "faded alan walker" for "faded - alan walker" |
| **Typo tolerant search** | Finds songs despite swapped or mistyped letters, with a "did you mean" hint |
| **Share songs** | Share the currently playing info plus audio file |
| **Embedded cover art** | Cover art stored inside the audio file is extracted and shown automatically, no network needed |
| **Folder cover art** | cover.jpg or folder.jpg beside the audio file is used when no embedded cover exists, cached locally, one-time image access requested |

### Library Maintenance

| Feature | Description |
|---------|-------------|
| **Duplicate finder** | Find and remove duplicate songs, keep one per group, restore library data with one tap |
| **Missing covers** | List songs without art with one-tap refetch |
| **Missing lyrics** | List songs without lyrics with one-tap refetch |
| **Bulk edit** | Edit genre and artist across many songs at once |
| **Batch organize** | One-tap library cleanup from Tools: trims titles, strips track numbers and file extensions, and replaces Unknown artist and album with the folder name, previewed before anything is written |

### Queue and Playlists

| Feature | Description |
|---------|-------------|
| **Play queue** | Add songs to play next or at the end, reorder and remove |
| **Save queue** | Save the play queue as a playlist in one tap |
| **Playlists and favorites** | Custom playlists, favorites, recently played |
| **Smart auto-playlists** | Daily Mix (25 fresh songs every day) and Unplayed, maintained automatically |
| **Rule-based playlists** | Define your own offline conditions on tags, favorites, play count and dates, with editable built-in rules |
| **Smart collections** | Save rule-based collections on the Collections screen; they are evaluated when opened, so the list is always current |
| **Playlist covers** | Auto-generated collages from member album art |
| **Playlist folders** | Group playlists into folders |
| **Merge playlists** | Combine another playlist in, skipping duplicates |
| **M3U import/export** | Import playlists from .m3u files, export them back out |

### Statistics

| Feature | Description |
|---------|-------------|
| **Dashboard** | Last-7-days chart, top songs, artists and albums, genre and region distribution |
| **Yearly recap** | Top songs, artists, and hours of the current year, shareable as an image, plus a full screen Swara Wrapped with a year picker |
| **Listening streaks** | Day streak and top genre of the month on the dashboard |

### Data and Backup

| Feature | Description |
|---------|-------------|
| **Backup and restore** | Export and import playlists, favorites and history, plus manual tags, plain lyrics, synced LRC, timing corrections and bookmarks matched by file path across devices, with an optional password for an encrypted backup |
| **Save backup to file** | Save a timestamped JSON backup to a location you pick with the system file picker and see the last export date in Settings |
| **Spotify export** | Build a private Spotify playlist from local songs, or export CSV/JSON; direct send uses your own Spotify app Client ID |
| **Song notes** | Private note per song, searchable and never written to the audio file |
| **Achievements** | Local badges for streak, library size, genres and goals |
| **Launcher icon variants** | Default, Wave and Note icons switched from Settings |
| **Widget per instance** | Each placed widget has its own up-next count and compact style |
| **Shuffle tuning** | Sliders for rarity and freshness weighting |
| **Queue presets** | Save and restore named play-order snapshots |
| **Karaoke lyrics** | Large synced lines with tap-to-stamp timing |
| **User labels** | Name songs, filter by label, label in bulk, rename, merge and color labels |
| **Star ratings** | Rate songs 1 to 5 and use ratings in play modes, Auto DJ, browse, and voice commands |
| **Fair shuffle** | Optional rule that avoids playing the same artist back to back |
| **Auto DJ** | Build a queue from unplayed, top-rated, and favourite songs with a preview first |
| **Similar songs** | Local suggestions by artist, genre, label, and duration |
| **Listening archive** | Daily listening series, insights, streak, history, and CSV export |
| **Restore preview** | See how many songs in a backup match this library before applying it |
| **Library trash** | Removals are staged locally with restore or confirmed permanent deletion |
| **Advanced search** | Filter by genre, added year and label, with saved recent queries |
| **Timed lyrics editor** | Full screen LRC editor: stamp lines at the live playhead, nudge, edit and shift them, and keep the offset |
| **Listening reports** | Hourly and weekday listening distributions and a daily goal |
| **Backup verification** | Dry-run a backup to count its entries, plus M3U export and a diagnostics log |
| **Explicit consent** | Nothing is deleted automatically: scans and startup never remove songs or data, and every removal asks for confirmation first |
| **Local snapshots** | Keep up to five automatic app-private snapshots, restore one from Settings, and get a recovery offer at boot when the library drops sharply |
| **Share audio into Swara** | Send audio files from other apps to copy them into your library and rescan automatically |
| **History cleanup** | Optional, you-confirmed cleanup of old listening history in Settings |

### Appearance and Language

| Feature | Description |
|---------|-------------|
| **English and Indonesian UI** | English by default; switch to Bahasa Indonesia in Settings |
| **Themes** | Light, dark, or follow system, Material You (Android 12+), plus 10 accent colors, all styled from one shared theme |
| **Smooth motion** | One calm page transition everywhere, the mini player artwork flying into the player, and the player tinting itself to the playing cover |
| **AMOLED black** | Pure-black dark theme option |

### Performance

| Feature | Description |
|---------|-------------|
| **Full lists, no Load more** | Every list renders in full while staying smooth, A-Z jump is instant, shuffle covers every song |
| **Faster database** | WAL mode, tuned pragmas, and matching indexes so sorting and jumping stay instant |
| **Smooth on huge libraries** | Search, sorting, and single-row updates run off the main thread, with cached derived views and hoisted regexes, so nothing stutters |
| **Fluid scrolling** | Artwork decodes at display size, lists never re-sort or re-group in the build path, and startup decodes lyrics for the whole library off the main thread |

### App

| Feature | Description |
|---------|-------------|
| **In-app update check** | Tap the version in About to check the latest GitHub release; the APK is verified against its published SHA-256 digest, and installing an unverified build asks for confirmation first |
| **Support links** | The About page offers donation links: GitHub Sponsors, Saweria, SociaBuzz, and BagiBagi |

---

## Requirements

| Dependency | Minimum Version | Notes |
|------------|-----------------|-------|
| **Flutter** | 3.47 | Stable channel, required only to build from source |
| **JDK** | 17 | Required only to build from source |
| **Android SDK** | API 36 | Required only to build from source (the Flutter 3.47 template targets API 36) |
| **Android device or emulator** | Android 8.0 (API 26) | Required to run the app |

> [!TIP]
> If you only want to use the app, you do not need Flutter, JDK, or the Android SDK. Download the APK from the [Releases](https://github.com/nekonaru/swara/releases) page instead.

### Never used a terminal? Start here

<details>
<summary><b>How to open a terminal on Windows</b></summary>

1. Press the **Windows** key, type `PowerShell`, then press **Enter**
2. A blue window opens. That is where you type commands
3. Every `flutter ...` or `git ...` command in this guide is typed in that window, followed by **Enter**

</details>

---

## Installation

### Option A: Download the APK (easiest)

1. Open the [Releases](https://github.com/nekonaru/swara/releases) page
2. Download the APK matching your device (`app-arm64-v8a-release.apk` for most modern phones, `app-armeabi-v7a-release.apk` for older 32-bit phones, `app-x86_64-release.apk` for emulators and Chromebooks)
3. Open it on your phone, allow installs from unknown sources if asked
4. Allow audio access when the app first opens

> [!IMPORTANT]
> Grant audio access when asked, otherwise Swara cannot see your music. Grant notification permission as well so background playback controls can appear.

### Option B: Build from source (for development / to read or change the code)

#### 1. Get the project code

<details>
<summary><b>I have Git installed</b></summary>

```bash
git clone https://github.com/nekonaru/swara.git
cd swara
```

</details>

<details>
<summary><b>I don't have Git</b></summary>

1. Open the repository page on GitHub
2. Click the green **`Code`** button, choose **`Download ZIP`**
3. Extract the ZIP to a folder of your choice
4. In the terminal, go into the extracted folder, for example:

```bash
cd Downloads/swara-main
```

</details>

#### 2. Install dependencies and verify

```bash
flutter pub get
flutter analyze
```

> [!IMPORTANT]
> `flutter analyze` must report **No issues found**.

#### 3. Build the APK

Copy the Gradle init script first, once per machine. Some plugins ship without a `namespace`, which newer Android Gradle Plugin versions refuse. CI copies the same file:

```bash
mkdir -p "$HOME/.gradle/init.d"
cp android/gradle-init/fix-namespace.gradle "$HOME/.gradle/init.d/"
```

Or run `scripts/setup_android.sh`. On Windows (PowerShell):

```powershell
New-Item -ItemType Directory -Force "$env:USERPROFILE\.gradle\init.d" | Out-Null
Copy-Item android\gradle-init\fix-namespace.gradle "$env:USERPROFILE\.gradle\init.d\"
```

Then build:

```bash
flutter build apk --release
```

The result is at `build/app/outputs/flutter-apk/app-release.apk`.

---

## Usage

### First launch

1. Allow audio access when asked
2. The app scans your music once and saves it to a local database
3. Start a metadata scan from the library menu or Settings; it fetches in small batches and you can stop it at any time

> [!NOTE]
> Metadata and lyrics scans only run when you start them. Once they finish, everything works offline.

### Everyday use

- Browse **Library** (Songs, Albums, Artists, Folders, Genres tabs, configurable)
- Tap a song to play; use the mini player to control from any page
- Swipe down on the player to minimize it
- Long-press songs for multi-select (favorite or add to playlist in bulk)
- Open **Dashboard** to see your listening statistics

---

## Display Language

The app UI (menus, buttons, messages, and settings) is available in **English** (default) and **Bahasa Indonesia**.

1. Open **Settings**
2. Under **Language**, pick **English** or **Bahasa Indonesia**
3. The choice is remembered between sessions

---

## Data Sources

Swara goes online only when you start a scan, an update check, or open a Google search link yourself. The public services it uses are:

| Purpose | Source |
|---------|--------|
| Titles, artists, album art, genres | iTunes Search API |
| Lyrics | lrclib, with lyrics.ovh as fallback |
| Lyrics last resort | Google search fallback |
| App update check and APK download | GitHub Releases |

> [!NOTE]
> These are public databases, so local or indie songs are often missing there. Use Edit Metadata / Edit Lyrics on the song to fix it manually.

---

## Privacy

Swara has no account, no analytics, no ads and no tracking. Your library, playlists, history and settings stay on your device, and the only network calls are the ones you start yourself (metadata and lyrics scans, update checks, Spotify export, links you open). The full policy, including what is stored locally and what leaves the device, is in [`PRIVACY.md`](PRIVACY.md).

---

## Project Structure

```
swara/
├── lib/
│   ├── main.dart                 # entry point, providers, MaterialApp + locale
│   ├── l10n/
│   │   ├── app_en.arb            # English strings (source of truth)
│   │   ├── app_id.arb            # Indonesian strings
│   │   └── gen/                  # generated localizations (do not edit by hand)
│   ├── models/                   # Song, EQ presets and profiles, smart rules, wrapped summary
│   ├── providers/                # library, playlist, theme, language state
│   ├── screens/                  # all pages (library, player, dashboard, ...)
│   ├── services/                 # player, database, scanner, metadata, audio handler
│   ├── theme/                    # single source of truth for all visual defaults
│   ├── utils/                    # formatting, song options menu, transitions
│   └── widgets/                  # mini player, sleep timer, scrollbar, ...
├── l10n.yaml                     # localization config
├── android/                      # committed Android project (manifest, icons, gradle config)
├── scripts/
│   └── release_body.py           # assembles the release body from the changelogs
├── .github/
│   └── workflows/
│       └── build.yml             # CI: build APK on every push, publish the GitHub release on v* tags
├── pubspec.yaml
├── CHANGELOG.md                  # version history (English)
├── CHANGELOG.id.md               # version history (Bahasa Indonesia)
├── PRIVACY.md                    # privacy policy (English)
├── PRIVACY.id.md                 # privacy policy (Bahasa Indonesia)
├── LICENSE
├── README.md                     # main documentation (English)
└── README.id.md                  # documentation (Bahasa Indonesia)
```

---

## Development

### Adding a new user-facing string

1. Add the key to `lib/l10n/app_en.arb` (English) and `lib/l10n/app_id.arb` (Indonesian)
2. Run `flutter gen-l10n`
3. Use it via `AppLocalizations.of(context)!.yourKey`

> [!WARNING]
> Files inside `lib/l10n/gen/` are generated. Do not edit them by hand, change the `.arb` files and run `flutter gen-l10n` instead.

---

## Testing

Verification before every push, both must be clean:

```bash
flutter analyze
flutter test
```

| Check | Requirement |
|-------|-------------|
| `flutter analyze` | Must report **No issues found** (zero errors, zero warnings) |
| `flutter test` | Must pass the full suite |

Lints are enforced through `analysis_options.yaml` (flutter_lints plus `prefer_single_quotes` and `sort_child_properties_last`).

---

## Continuous Integration

| Workflow | Purpose |
|----------|---------|
| `build.yml` | Build APK on every push to main, publish the GitHub release assembled from the changelogs on v* tags |

The release workflow builds the committed `android/` project and attaches the split APKs to the release. The notification icons live in `android/app/src/main/res/drawable/`.

---

## FAQ

<details>
<summary><b>Music stops when the app goes to background?</b></summary>

Make sure battery optimization is turned off for Swara (Autostart / unrestricted background on XOS, MIUI, and similar skins), and that notification permission is granted.

</details>

<details>
<summary><b>Some songs show "Unknown Artist" or have no lyrics?</b></summary>

Auto-fetch depends on public databases (iTunes, lrclib, lyrics.ovh). Local or indie songs are often missing there. Use Edit Metadata / Edit Lyrics on the song to fix it manually.

</details>

<details>
<summary><b>How do I change the language?</b></summary>

Settings, section **Language**, pick English or Bahasa Indonesia. English is the default.

</details>

---

## Author

<div align="center">

| [![Nicolas Dwi Dharma](https://github.com/nekonaru.png?size=100)](https://github.com/nekonaru) |
|:---:|
| **Nicolas Dwi Dharma** |
| [github.com/nekonaru](https://github.com/nekonaru) |

</div>

---

## Disclaimer

Swara is an independent open-source project and is not affiliated with or endorsed by Apple, lrclib, lyrics.ovh, or Google. Metadata and lyrics come from public databases and may be incomplete or inaccurate, which is why every song can be edited manually.

---

## License

Distributed under the **MIT License**. See [`LICENSE`](LICENSE) for more information.
