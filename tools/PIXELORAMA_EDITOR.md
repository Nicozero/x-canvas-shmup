# New editor foundation

## Decision

Use Pixelorama v1.2.4 as the base for the replacement sprite editor. This is a clean, separate project in `tools/pixelorama`, not a rewrite or extension of the archived editor.

The selected release declares Godot 4.7 in its `project.godot`. The current upstream development branch targets Godot 4.8, so it is not used for this Godot 4.7 game.

## Scope

Pixelorama supplies the actual editor foundation and its own drawing, selection, transform, palette, layer/cel, animation, import, and export workflows. X-Canvas-specific ship workflows will be added as a separate integration layer after the base editor is established.

The root game project and the existing editor scripts remain unchanged by this integration. The existing editor is retained as an archive/fallback and is not a dependency of the new editor.

## Integration constraints

- Keep Pixelorama in its own Godot project root. Do not merge its `project.godot` or autoloads into the game project.
- Keep upstream license and copyright notices intact.
- Pin upgrades to a reviewed upstream release compatible with Godot 4.7.
- Ship-art interchange should use transparent PNG exports first; game-specific metadata and blueprint integration are a separate follow-up.
- Do not couple the new editor to the archived editor's document schema or component scripts.

## Source

Pixelorama v1.2.4, MIT License:
https://github.com/Orama-Interactive/Pixelorama/tree/v1.2.4
