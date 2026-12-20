# Privacy Policy

Swara is an offline music player. Your library, playlists, listening history and settings stay on your device. There is no account, no analytics, no advertising and no tracking, and the developer does not collect any personal data.

## What is stored on your device

- Song paths and metadata read from your files, plus favorites, ratings, labels and notes.
- Playlists, queue presets and smart collection rules.
- Listening history and the statistics built from it.
- Lyrics, album art and metadata cached from scans.
- Settings such as theme, language, equalizer profiles and playback positions.
- Backups you export, saved where you choose.
- A local diagnostics log (at most 256 KB) with errors, used only when you share it.

Deleting the app or clearing its data removes all of it. Backups you saved elsewhere are yours to delete.

## What leaves your device

Swara only connects to the internet when you start an action:

| Action | What is sent | To |
|--------|--------------|----|
| Metadata or lyrics scan | Song title, artist and album as search terms | iTunes Search API (Apple), lrclib |
| Album art download | The image request for a matched song | Apple's image servers |
| Update check and APK download | A normal HTTPS request | GitHub |
| Spotify playlist export | The sign-in and playlist data you asked to export | Spotify |
| Opening a link | The page you chose | Your browser (Google search, GitHub, donation pages) |
| Sharing a file | The file you picked, through the system share sheet | The app you choose |

These services see your IP address and the request, as any website would. Their own privacy policies apply to them. Swara has no server of its own and sends nothing to the developer.

Scans never start on their own, and you can stop one at any time. No song file is uploaded anywhere: only the search terms above are sent.

## Permissions

- Music and image access, to scan and play your files, and to show album art.
- Notifications and a media foreground service, so playback controls work and music keeps playing with the screen off.
- Internet, for the optional actions listed above.
- Install permission, only when you update the app from an APK.

## Children

Swara collects no data from anyone, including children.

## Changes

This policy lives in the open source repository, so every change is visible in its history at [github.com/nekonaru/swara](https://github.com/nekonaru/swara).

## Contact

Questions or concerns: open an issue at [github.com/nekonaru/swara/issues](https://github.com/nekonaru/swara/issues).
