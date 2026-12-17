# Issues and workarounds

- Solved sheet in landscape came out too tall: an autowrap label is measured at zero width on the first layout →
  no autowrap on the info line, `size.y = 0` before `reset_size()` and one more layout on the next frame.
- `--check-only -s` reports `Game` / `Sfx` as unknown identifiers: autoloads are not loaded in that mode, ignore.
- Godot imports `.png` files inside `build/` → `.gdignore` in build/, renders/, store/, legacy/, tools/.
- Suno download needs download credits (the free plan has none) → the user downloaded the MP3s by hand (fixed).
