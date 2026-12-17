# Photo Puzzle 15

The classic sliding "15" puzzle with photographs — a 2026 remake of the old Cordova "Photo Puzzle 15" app
(`com.maxsoft.photopuzzle`, the original page is kept in `legacy/`).

- **Acrylic 3D tiles** with the photo printed on top, on a smoked-glass tray that shows a ghost of the picture,
  over a blurred, slowly drifting copy of the photo with bokeh. Tiles lift, lean and squash; a tile that reaches its
  home glows gold and rings a kalimba note; the solved picture fuses into one sheet with a shine sweep, fireworks
  and confetti.
- **46 photographs** (Unsplash) in four albums: Nature, Travel, Animals, Flowers. Four sizes: 3×3, 4×4, 5×5, 6×6.
- Stars for few moves, best moves/time per picture and size, a daily picture, peek at the whole picture (hold the
  eye), optional numbers, ghost image, statistics, auto-saved game, RU / EN, portrait and landscape,
  touch (tap or swipe a whole row) / mouse / keyboard / gamepad.

Live: https://maxims.top/photopuzzle/ (Web build + `PhotoPuzzle15.apk` + `PhotoPuzzle15.exe`). Google Play:
https://play.google.com/store/apps/details?id=com.maxsoft.photopuzzle

## Tools

- Godot 4.8: `C:\Users\msves\OneDrive\Рабочий стол\Godot_v4.8-stable_win64.exe`
- Python 3.12 with numpy, scipy, pillow, requests; ffmpeg (for `tools/make_audio.py`)

## Run and test

```
godot --path .                                              # play
godot --path . -- --autotest                                # unit tests + screenshots -> renders/game/, renders/autotest.log
python tools/make_photos.py                                 # download photos -> assets/photos/*.jpg + thumbs/
python tools/make_audio.py                                  # re-synthesize the sounds
python tools/make_icon.py                                   # app icon (Android adaptive layers too)
```

Flags: `--lang=en|ru`, `--mute`.

## Build & deploy

```
godot --headless --path . --export-release "Windows Desktop" build/windows/PhotoPuzzle15.exe
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-release "Android" build/android/PhotoPuzzle15.apk   # release, upload key
scp build/web/* build/android/PhotoPuzzle15.apk build/windows/PhotoPuzzle15.exe store/privacy.html ubuntu@severance.lol:/var/www/maxims/photopuzzle/
```

### Google Play

```
godot --headless --path . --export-release "Android Play" build/play/PhotoPuzzle15.aab   # Gradle build, upload key
godot --path . -- --store --lang=en                         # store screenshots -> renders/store/ (also --lang=ru)
godot --path . -- --card --w=2048 --h=1000                  # feature graphic source (also --w=1650 --h=929)
python tools/play_store.py                                  # screenshots + feature graphic -> store/play/, store/card.jpg
```

Needs `android/build` (Godot 4.8 Android build template, with `android/build/.gdignore` and `android/.build_version`)
and the upload key `~/.android/d2048-upload.jks` wired in `.godot/export_credentials.cfg` (git-ignored).
Bump `version/code` and `version/name` in both Android presets (and `config/version`) for every Play release.

Play Console: app id 4976176242007859600 (developer 5957945224586801272), default listing en-US plus ru-RU
("Фото Пазл 15"). 2.0.0 (code 20000) went to production review on 2026-12-17 together with new texts, icon,
feature graphic and screenshots. Uploading in the built-in browser (its file upload takes ≤10 MB): serve the folder
with a local CORS server on 127.0.0.1:8765, then in the page `fetch()` the file into a `File` and either set it on
the release page's `input[type=file]` (+ `change` event) or fire `dragenter/dragover/drop` with a `DataTransfer` on
a listing slot (an empty slot's "Добавьте ассеты…" element, or two parents above its "Объектов: N из M" label).
Drop screenshots one at a time to keep their order.

## Layout

- `scripts/main.gd` flow, menu demo, input, solving, saving; `puzzle.gd` the rules (pure, unit-tested)
- `scripts/board_view.gd` tray + tiles + all tile animations; `fx.gd` sparks, rings, fireworks
- `scripts/world.gd` camera fitting, lights, glow, photo background; `photos.gd` the picture list and loading
- `scripts/hud.gd` all UI; `ui.gd` theme; `icon.gd` vector icons; `game.gd` settings, progress, strings; `sfx.gd` audio
- `shaders/` tile, tray, photo sheet, background, logo, rounded thumbnails, ring
- `tools/` photo download, sound synthesis, icon, Play art
