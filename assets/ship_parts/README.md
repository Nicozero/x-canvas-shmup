# Ship Parts Asset Library

The library uses texture atlases. Source sheets remain unchanged; editor designs reference regions by stable IDs and store per-instance transforms separately.

## Import status

Six source images have been inventoried in the project Library and their verified dimensions are recorded in `catalog/parts.json`. The binary images have **not** been committed to this repository yet.

The `ships_human` sheet is the 384×1216 image containing red, blue, yellow, and green ships.

## Next steps

1. Import the binary sheets at the paths listed in the catalog.
2. Catalogue transparent sprite bounds and assign stable part IDs.
3. For animated sprites, record frame rectangles/order, FPS, loop mode, and pivot.
4. Use nearest-neighbor filtering for pixel-art rendering.
