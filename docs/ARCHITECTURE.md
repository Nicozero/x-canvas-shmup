# Architecture notes

- Ship artwork is visual-only and must import/export without gameplay metadata.
- Ship configuration owns level identity, weapon slots, muzzle points, thruster points, and equipment rules.
- Weapon definitions own trigger mode, projectile graph, cooldown/charge behavior, and VFX references.
- Progression state owns only the current LV1–LV5 runtime level.

## Planned systems

### Hangar
Compact five-level preview list. Selecting a level opens one unified ship editor with ship canvas and weapon slots.

### Standalone pixel/VFX editor
A separate Godot project under editor/ is planned. It exports image assets and metadata-free sprite sheets. The game attaches muzzle positions and gameplay settings independently.

### Orientation
Android supports sensor-based portrait and landscape orientation. The logical playfield remains portrait (480×854) and upright in either device orientation. Keep the viewport aspect ratio: in landscape, center the portrait playfield without stretching or rotating ships, bullets, enemies, HUD, or controls. Side-panel UI can use the unused horizontal space in a later responsive-layout pass. Gameplay coordinates should ultimately use a playfield abstraction rather than hardcoded portrait coordinates.

### Weapon framework
Basic always-on weapons and trigger-based advanced weapons share modular projectile and effect resources. Weapon cost caps are deferred until the weapon catalog and progression can be tested.
