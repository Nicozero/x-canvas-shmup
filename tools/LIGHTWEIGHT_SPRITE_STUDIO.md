# Lightweight Sprite Studio

Pixelorama was evaluated, but the full application is too large and complex for an embedded game editor. It is not included as a dependency.

The replacement is a fresh, compact Godot implementation:
- Scene: `scenes/sprite_studio.tscn`
- Controller: `scripts/sprite_studio/sprite_studio.gd`
- Canvas: `scripts/sprite_studio/sprite_canvas.gd`

It does not import, extend, or copy the archived editor's UI, canvas, document, history, or component scripts. The old editor remains untouched as an archive/fallback. The R&D Lab opens Sprite Studio.

Current features: pencil, eraser, flood fill, color swatches, square canvas presets, undo/redo, PNG import/export. Ship preview and blueprint integration are future additions to this new codebase.
