# Notes for coding agents

- Read `README.md` (tools, test, build, deploy) and `decisions.md` first; log new choices there and problems in `issues.md`.
- Everything is code: meshes (`scripts/meshes.gd`), UI (`scripts/hud.gd`, `ui.gd`, `icon.gd`), sounds
  (`tools/make_audio.py`). There are no hand-edited scenes besides `scenes/main.tscn`.
- Rules live in `scripts/puzzle.gd` (pure, unit-tested by `--autotest`). All text goes through `Game.t()` with EN + RU.
- Photos are `.jpg` files with `importer="keep"` and are decoded at runtime (`Photos.texture()`); add new ones through
  `tools/make_photos.py` and `Photos.LIST` (with EN + RU titles), and credit them in `assets/CREDITS.md`.
- 3D MSAA: off on Android only (`world.gd` + `project.godot` `msaa_3d.android=0`).
- After every change: `--autotest`, look at `renders/game/*.png`, commit, export Windows / Web / Android and deploy
  to `ubuntu@severance.lol:/var/www/maxims/photopuzzle/`.
- Google Play: app id 4976176242007859600 (developer 5957945224586801272), listings en-US (default) and ru-RU
  ("Фото Пазл 15"); 2.0.0 (code 20000) went to production review on 2026-12-17. The built-in browser's file upload
  takes ≤10 MB, so serve the folder with a local CORS server on 127.0.0.1:8765, `fetch()` the file into a `File` in
  the page and either set it on the release page's `input[type=file]` (+ `change` event) or fire
  `dragenter/dragover/drop` with a `DataTransfer` on a listing slot (an empty slot's "Добавьте ассеты…" element, or two
  parents above its "Объектов: N из M" label). Drop screenshots one at a time to keep their order.
