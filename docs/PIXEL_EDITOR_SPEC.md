# Pixel Editor UX and Feature Specification

## Direction

Use Pixilart's mobile pixel-art workflow as a feature and usability reference, without copying its branding, artwork, icons, or exact screen layout. The X-Canvas editor remains an offline-first tool inside the Godot game.

Primary target: Android touch screens. Desktop mouse support remains available.

## Core workspace

- A large central pixel canvas with nearest-neighbor scaling.
- Compact, scrollable tool rail so controls remain usable on narrow portrait screens.
- Clear foreground/background color controls and a compact swatch palette.
- A collapsible frame strip at the bottom for animation work.
- Contextual tool options rather than permanently showing every setting.
- Undo/redo controls that are easy to reach with one hand.
- Keep the existing dark R&D Lab visual theme.

## Feature roadmap

### Phase 1 — reliable drawing foundation

- Pencil, eraser, eyedropper.
- Straight line and rectangle tools.
- Flood fill with a bounded, iterative algorithm.
- Horizontal and vertical mirror drawing.
- Optional pixel grid and checkerboard background.
- Brush size and opacity controls.
- Pixel-perfect stroke cleanup as an optional toggle.
- Robust undo/redo, with one history snapshot per completed action.
- Touch-safe canvas navigation: one-finger draw, deliberate two-finger pan/zoom, and no gesture overlap with undo.

### Phase 2 — animation

- Frame strip with add, duplicate, delete, and reorder.
- Per-frame duration and playback preview.
- Previous/next onion skin with adjustable opacity.
- Export animated GIF or sprite sheet where supported by Godot/runtime APIs.
- Frame count and canvas-size safeguards for mobile memory.

### Phase 3 — layers and reusable art

- Add, duplicate, rename, reorder, hide, and lock layers.
- Layer opacity and a small initial set of blend modes.
- Selection, move, flip, and rotate operations.
- Reusable stamps/brush shapes stored locally.
- Import tracing/reference image without baking it into exported artwork.

### Phase 4 — palette and image operations

- Named palettes, recent colors, and palette import/export.
- Color replace, grayscale, invert, brightness/contrast, and simple dithering.
- Preview destructive operations before applying them.

### Phase 5 — game integration

- Export transparent PNGs at native resolution.
- Export sprite sheets and metadata for animation.
- Send ship art to Hangar/Blueprint workflows and projectile art to the Bullet Workshop.
- Keep art data separate from gameplay configuration and weapon behavior.

## Mobile interaction rules

- Minimum comfortable touch targets; avoid dense desktop-style toolbars.
- Never use two-finger gestures for undo because that conflicts with navigation.
- Keep the active tool and selected color visibly indicated.
- Keep canvas navigation independent from drawing actions.
- Support portrait and landscape layouts without stretching pixel art.
- Avoid modal dialogs for common actions such as color choice, undo, and frame selection.

## Performance and stability requirements

- Preserve the cached Image/ImageTexture rendering path; never draw each artwork pixel as an individual UI primitive.
- Update the texture only when pixels change.
- Avoid rebuilding the canvas texture for tool, palette, or selection changes.
- Keep flood fill and transforms iterative and bounded by canvas dimensions.
- Limit history memory; use a documented cap and avoid unnecessary full-frame copies.
- Reuse frame/layer buffers where practical.
- Do not add per-frame allocations or disk I/O to process hot paths.
- Test on a real Android device before expanding the feature set.
- Do not claim performance improvements until measured.

## Delivery gates

1. Validate the current editor in Godot 4.7 before feature expansion.
2. Implement Phase 1 in small commits and test each tool.
3. Validate touch behavior and undo/redo on Android.
4. Add animation only after drawing and history are stable.
5. Add layers and image operations only after memory use is measured.
