# Decisions

Choices made without asking, with the reason.

- **Full remake in Godot 4.8** of the Cordova app (`legacy/www`). Same Google Play app: package
  `com.maxsoft.photopuzzle`, version 2.0.0 (code 20000, above the Cordova 1.0.9 / 10009).
- **No own-photo picker** (the user's call): Godot has no gallery picker on Android, and bundled pictures keep the
  app free of permissions. Instead 46 hand-picked Unsplash photos (the old app's list plus more) in four albums,
  shipped in the game (1024 px JPEG + 256 px thumbs, about 9 MB), so it works offline with no INTERNET permission.
- **Photos are not imported** (`importer="keep"`) and are decoded at runtime from the JPEG bytes: the pack stays
  small (no VRAM-compressed copies) and the same files serve the gallery thumbnails. Four full pictures are cached.
- **2.5D:** a real 3D tray seen from 64°, rounded acrylic tiles with the photo printed on top (almost unlit, so the
  picture keeps its colours) and a darker bevel; the camera fits the tray into whatever part of the screen the HUD
  leaves free. The background is the same photo, blurred, with a slow Ken Burns drift and bokeh.
- **Moves count tiles moved:** sliding a whole row at once counts each tile. Stars: par = max(Manhattan distance of
  the start, n²) × (1.5 + 0.5n) for ★★★, twice that for ★★, solved for ★.
- **Shuffle:** a random permutation with the parity fixed (always solvable), re-rolled until it is far enough from
  solved and few tiles are already home; the shuffle is shown as tiles hopping to their places.
- **Juice:** lift + lean on slide, squash on landing, wobble + bump on a blocked tap, gold glow + spark burst + a
  kalimba note (rising pentatonic scale with the number of tiles home) when a tile reaches its place, solve
  sequence (last tile flies in, glow wave, photo sheet fades in with a shine sweep, fireworks, confetti, stars).
- **Daily picture:** the same photo and the same shuffle for everyone that day (seed from the date), 4×4.
- **Music:** two Suno tracks (menu "Postcards", game "Sliding Pieces"); the account had no download credits, so
  the user downloads them; until then the synthesized ambient tracks from 2048 Galaxy are used.
- **Renderer:** Mobile on desktop, Compatibility on Web and Android (same as the other games). Linear tonemap
  (the photos must not be tone-mapped), glow only above 1.05 for the gold highlights.
- **Android:** no INTERNET permission, only VIBRATE. Site APK = release, arm64, signed with the Play upload key;
  Play AAB = Gradle build, armeabi-v7a + arm64, target SDK 36.
- **Upload key:** the Cordova `signing.keystore` has the same SHA1 (29:92:C3:12…) as 2048 Galaxy's key, so the
  credentials file points at `~/.android/d2048-upload.jks`.
