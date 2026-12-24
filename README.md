# Music Me

A sky-blue music player for macOS, Windows, Linux (and a web preview). Songs are found and
played on the user's own device with yt-dlp; the optional server in `backend/` only keeps
recents, playlists and favourites in sync (and Spotify import).

Website & downloads: https://ranasheikh11.github.io/music-me/

## Automatic builds

`.github/workflows/build.yml` runs on every push to `main`:

| Job | Result |
|---|---|
| macos / windows / linux | builds the desktop app → `MusicMe-macOS.zip`, `MusicMe-Windows-Setup.exe` (Inno Setup installer, script in `windows/installer/`), `MusicMe-Windows.zip` (portable), `MusicMe-Linux.tar.gz` |
| web | analyze + tests, then `flutter build web` |
| release | publishes GitHub Release `v1.0.<run number>` (latest) with the three files, keeps the 5 newest, then checks each download link returns 200 |
| pages | publishes `site/` (landing page) at the root and the web app at `/app/` on GitHub Pages |

The landing page (`site/index.html`) links to `releases/latest/download/<file>`, so the
buttons always point at the newest build. CI fails if the page and the file names drift apart.

One-time setup on GitHub: **Settings → Pages → Source: GitHub Actions**.
(Pushes need the repo's *Actions* to be allowed to write releases: Settings → Actions → General →
Workflow permissions → *Read and write*.)

## Run locally

```bash
flutter pub get
flutter run -d macos      # or windows / linux / chrome
flutter test
```
