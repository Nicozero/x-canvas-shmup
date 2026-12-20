# Ship Parts Asset Library

All source sheets are stored as immutable texture atlases. The R&D editor and Hangar should reference atlas IDs and source rectangles; transforms, mirroring, rotation, and recoloring belong to individual blueprint instances.

## Imported atlases

- `ships_human.png` — 384×1216; red, blue, yellow and green ship variants.
- `ships_asteroids.png` — 304×576.
- `ships_biomech.png` — 192×704.
- `ships_saucer.png` — 672×896.
- `ships_void.png` — 320×960.
- `modular_ships.png` — additional modular sheet; the original file was PNG data incorrectly named `.webp`, now corrected. Region slicing pending.

All images use nearest-neighbor filtering for pixel-art display. The catalog at `catalog/parts.json` is the source of truth for atlas paths and part metadata.

## Integration status

The player ship now renders a region from the human atlas instead of a placeholder polygon. Its initial preview rectangle is a provisional slice and should be refined as the atlas is fully indexed. No animation frame metadata has been guessed.
