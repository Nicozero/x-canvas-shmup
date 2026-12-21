# X-Canvas tools

## Pixelorama-based sprite editor

The new sprite editor lives in the `tools/pixelorama` Git submodule. It is a separate Godot project based on the upstream Pixelorama v1.2.4 release, which targets Godot 4.7.

This editor is intentionally independent from the archived in-game editor. Do not reuse or migrate scripts, scenes, UI components, document/history classes, or other implementation from `scripts/ui/pixel_editor.gd` or `scripts/ui/editor_components/` into this editor.

### Get the source

Clone the repository with submodules:

```sh
git clone --recurse-submodules https://github.com/Nicozero/x-canvas-shmup.git
```

For an existing clone:

```sh
git submodule update --init --recursive
```

### Open and run

Open `tools/pixelorama/project.godot` directly with Godot 4.7. The editor is a standalone tool project; the root `project.godot` remains the X-Canvas game.

### Upstream and license

- Upstream: https://github.com/Orama-Interactive/Pixelorama
- Pinned release: v1.2.4
- Pinned upstream commit: `f3cb9ab2065042ba6b31beee4204221ff9006d50`
- License: MIT. The upstream copyright and license are retained in the submodule.

Keep the upstream source pinned until a deliberate upgrade is reviewed against the game's Godot version and mobile targets.
