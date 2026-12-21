# Pixel Editor UX and Feature Specification

## Direction

Use Pixilart's mobile pixel-art workflow as a feature and usability reference, without copying its branding, artwork, icons, or exact screen layout. The X-Canvas editor remains an offline-first tool inside the Godot game.

Primary target: Android touch screens. Desktop mouse support remains available.

## Core workspace

- A large central pixel canvas with nearest-neighbor scaling.
- A compact radial tool selector replaces a long toolbar. Tap its central tool button to open the wheel; drag toward a tool to highlight it and release to select. A tap on a wheel segment also selects it.
- The radial selector must support cancellation by releasing outside the wheel, provide a clear active-tool indicator, and use generous touch hit areas. On desktop, mouse click/drag and keyboard shortcuts remain available.
- A Photoshop-style color panel: foreground/background color chips, a large saturation/value field, hue strip, numeric/hex color entry, swatches, recent colors, and named editable palettes. Keep the compact swatch row visible; open the full panel only on demand.
- Keep tool options contextual to the selected radial tool rather than crowding the canvas.
- A collapsible frame strip at the bottom for animation work.
- A live ship preview alongside or below the canvas depending on available screen width. It composites the current sprite onto a ship preview without modifying the source artwork; support transparent-art preview, zoom, and a simple neutral preview background.
- Preview placement must adapt to portrait and landscape layouts. On narrow screens it becomes a collapsible tab/panel so the pixel canvas remains the primary workspace.
- Contextual tool options rather than permanently showing every setting.
- Undo/redo controls that are easy to reach with one hand.
- Keep the existing dark R&D Lab visual theme.

## Feature roadmap

### Workspace interaction details

- Radial menu opens from a dedicated tool button; the wheel must not open on ordinary canvas touches.
- Drag-select should highlight the candidate tool before release, with haptic feedback only if supported and user-enabled.
- Palette color picking should not steal or reinterpret canvas gestures. Closing the palette returns focus to the canvas.
- Ship preview updates only when the artwork or preview configuration changes; do not rebuild it every frame.
- The ship preview is a visualization aid, not a replacement for the native-resolution pixel canvas.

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

- [x] Add, duplicate, rename, reorder, hide, and lock layers.
- [x] Render visible layers around the active editable layer and include visible layers in the ship preview/export.
- Layer opacity and a small initial set of blend modes.
- Selection, move, flip, and rotate operations.
- Reusable stamps/brush shapes stored locally.
- Import tracing/reference image without baking it into exported artwork.

### Phase 4 — palette and image operations

- Photoshop-style color field and hue strip, foreground/background swap, hex/RGB entry, named palettes, recent colors, and palette import/export.
- Color replace, grayscale, invert, brightness/contrast, and simple dithering.
- Preview destructive operations before applying them.

### Phase 5 — ship preview and game integration

- Preview the current sprite in a ship silhouette/slot with configurable placement and scale.
- Support previewing the selected ship part in context while keeping the exported art separate.
- Export transparent PNGs at native resolution.

- Export sprite sheets and metadata for animation.
- Send ship art to Hangar/Blueprint workflows and projectile art to the Bullet Workshop.
- Keep art data separate from gameplay configuration and weapon behavior.

## Implemented local blueprint workflow

- [x] Save named projects into `user://blueprints` as layered JSON plus a transparent PNG preview.
- [x] Browse saved projects in the Blueprint Archive, preview them, reopen them in the editor, and delete entries.
- [x] Keep the older single-layer project JSON format loadable for compatibility.
- Storage remains local to the running Godot installation; it is not synced to GitHub or cloud storage.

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
2. Implement the radial selector, color panel, and responsive workspace as isolated UI components; test touch hit areas and gesture cancellation.
3. Implement Phase 1 drawing tools in small commits and test each tool.
4. Validate touch behavior, undo/redo, palette interaction, and ship preview on Android.
5. Add animation only after drawing and history are stable.
6. Add layers and image operations only after memory use is measured.


## Modular editor architecture

The editor UI is being split into small, replaceable components. The main
`pixel_editor.gd` script is the composition root: it owns the document workflow
and connects component signals, but should not contain the implementation of
individual visual controls.

Current extracted components:

| Component | Script | Responsibility |
|---|---|---|
| Pixel canvas | `scripts/ui/editor_components/pixel_canvas.gd` | Pixel drawing input, zoom/pan, shape tools, fill/replace, layer overlays |
| Radial tool selector | `scripts/ui/editor_components/radial_tool_selector.gd` | Tool selection UI and touch/mouse gesture handling |
| Gameplay preview | `scripts/ui/editor_components/gameplay_preview.gd` | Gameplay-aspect preview and ship texture display |

Component boundaries:

- Components expose signals for user actions and public methods for data updates.
- Components must not reach into the editor root or access its document arrays.
- The editor root connects signals and supplies values such as active tool, paint
  color, layer context, and preview image.
- Layout and styling should be moved into dedicated toolbar, palette, layer-panel,
  and timeline components in subsequent refactors.
- Document data and undo/redo should ultimately live in a separate editor-document
  model so UI components can be rearranged or replaced without changing editing
  behavior.

This separation is intentional: future changes to buttons, tool menus, panel
layout, and preview presentation should be localized to the corresponding
component rather than requiring edits throughout one large script.


Additional extracted UI components:

| Component | Script | Signals / interface |
|---|---|---|
| Toolbar | `editor_toolbar.gd` | Radial menu, undo, redo, import, export; active-tool label |
| Palette | `editor_palette.gd` | Color selection and canvas resize requests |
| Layer panel | `editor_layer_panel.gd` | Layer selection, add/delete, reorder, lock, visibility |
| Timeline | `editor_timeline.gd` | Frame navigation, add frame, clear frame; frame counter |
| Document model | `editor_document.gd` | Authoritative canvas/layer/frame state, active selection, compositing, resizing, deep snapshots |
| History | `editor_history.gd` | Bounded frame snapshots, undo/redo stacks, capability checks |

The editor root now acts as the composition root: it instantiates these panels,
connects their signals to document operations, and supplies current frame/layer
state. Their controls and styling are kept in their own scripts.


### Document and history extraction

- The editor coordinator now delegates pixel-buffer creation, image conversion,
  layer compositing, and canvas resizing to `EditorDocument`.
- `EditorHistory` owns bounded full-document undo/redo snapshots, including
  canvas dimensions, every layer and frame, active layer/frame, and document
  name. Each stack is capped at 40 states and an estimated 24 MiB of pixel data.
- Drawing actions snapshot once at stroke start. Frame creation, layer
  operations, canvas resizing, and PNG import also record document states.
- `EditorDocument` now owns the live canvas dimensions, layer array, active
  layer, active frame, frame buffers, and document name. It exposes validation,
  layer selection, state capture/restore, compositing, and resize operations.
- `pixel_editor.gd` is now the UI composition root and uses thin compatibility
  accessors to read/write model state while existing UI callbacks are migrated
  incrementally. Save/load serialization remains in the coordinator for now.


The next validation step is to open the project in Godot 4.7 and check parser
output, then exercise project load/save, layer switching, frame edits, canvas
resize, PNG import/export, and full-document undo/redo before further refactors.
