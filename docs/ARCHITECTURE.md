# Architecture notes

- Ship artwork is visual-only and must import/export without gameplay metadata.
- Ship configuration owns level identity, weapon slots, muzzle points, thruster points, and equipment rules.
- Weapon definitions own trigger mode, projectile graph, cooldown/charge behavior, and VFX references.
- Progression state owns only the current LV1–LV5 runtime level.
- The R&D Lab is an in-game tool suite; the Pixel Editor and asset workshops are not separate applications.

## Performance requirements

- Android is the primary performance target. Prefer predictable frame time and responsive touch input over expensive visual effects.
- Avoid per-pixel draw loops in interactive editors. Render pixel art through cached textures and update the texture only when artwork changes.
- Do not rebuild UI trees, load assets, or allocate large temporary arrays in _process() or per-input-event hot paths.
- Use touch-stroke interpolation so fast drags do not leave gaps; record undo state once per stroke, not once per sampled point.
- Reuse preloaded textures and packed data where practical. Avoid repeated disk reads during gameplay.
- Keep gameplay updates proportional to active objects. Pool frequently spawned projectiles/effects once those systems exist, and cap simultaneous effects.
- Use nearest-neighbor filtering for pixel art. Keep transparent artwork and gameplay metadata separate.
- Profile on a real Android device before declaring a performance target met. Check editor drawing, atlas browsing, gameplay with many projectiles, memory use, and scene transitions.

## Planned systems

### Hangar and Blueprint Archive
The Hangar manages active ships and loadouts. The Blueprint Archive stores reusable ship and weapon designs independently from the R&D tools that create them.

### R&D Lab
The in-game R&D Lab contains the Pixel Editor, asset library, and bullet workshop. It exports visual assets separately from gameplay configuration.

### Orientation
Android supports sensor-based portrait and landscape orientation. The logical playfield remains portrait (480×854) and upright in either device orientation. Keep the viewport aspect ratio: in landscape, center the portrait playfield without stretching or rotating ships, bullets, enemies, HUD, or controls. Side-panel UI can use the unused horizontal space in a later responsive-layout pass. Gameplay coordinates should ultimately use a playfield abstraction rather than hardcoded portrait coordinates.

### Weapon framework
Basic always-on weapons and trigger-based advanced weapons share modular projectile and effect resources. Weapon cost caps are deferred until the weapon catalog and progression can be tested.

## Validation gate before feature work resumes

1. Run the project in Godot 4.7 and resolve all parse/runtime errors.
2. Test editor drawing, undo/redo, resize, import/export, and saved projects on Android.
3. Test portrait and landscape layout, including touch controls.
4. Profile gameplay under a representative projectile/effect load.
5. Fix measured bottlenecks before adding more features.
