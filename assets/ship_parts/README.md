# Ship Parts Atlas Library

The first source sheet is registered as `atlas_01` in `catalog/parts.json`.

## Storage model

- Keep each source sheet as one shared atlas texture.
- Do not create one PNG per ship part.
- The editor uses free-rectangle selection: a selected part is stored as an atlas ID and pixel rectangle (`x`, `y`, `width`, `height`).
- A player's canvas/design stores references and transforms, while the source atlas remains unchanged.
- Use nearest-neighbor filtering for pixel-art rendering.
- Add future sheets as `atlas_02`, `atlas_03`, etc. and register each page in the catalog.

## Initial atlas

- Source dimensions: 1536 × 1152.
- Source artwork contains multiple color variants, modular ship components, and assembled ship examples.
- The processed working copy removes the connected blue background while retaining the original source upload unchanged.
- The binary atlas image still needs to be added at `assets/ship_parts/atlases/atlas_01.png`; the GitHub connector available in this session can create text files but cannot transfer the local binary image bytes directly.

## Editor behavior

The editor should let players select any rectangular region, then move, rotate, flip, recolor, layer, and reuse it on the canvas. The initial canvas size is 64 × 64, with custom sizes supported. Saving a design must not modify the shared atlas.
