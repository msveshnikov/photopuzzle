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
