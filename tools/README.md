# X-Canvas tools

## Sprite Studio

A compact, native Godot editor at `scenes/sprite_studio.tscn`, implemented independently under `scripts/sprite_studio/`.

Current features: pencil, eraser, flood fill, checkerboard transparency, pixel grid, 16–128 square canvas presets, color swatches, undo/redo, PNG import, and transparent PNG export (up to 256 × 256).

There is no Pixelorama runtime dependency. The previous editor remains untouched as an archived fallback under `scripts/ui/pixel_editor.gd` and `scripts/ui/editor_components/`; do not use those files as the base for new work.

Future additions should be limited to X-Canvas needs such as ship preview and blueprint export.
