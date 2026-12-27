# Nightweave artwork

All Nightweave SVG artwork in this directory is original to the game. There are no external sprite packs, fonts, shaders, or network dependencies in the arena renderer.

Moonmint and brass denote the players, loot and friendly fire. Plum silhouettes with vermilion faces denote enemies; coral dashed, filling zones warn of an imminent hostile burst. Shape and motion are redundant cues for color. The marks, fungal clusters and fallen stems are non-interactive ground scenery.

The arena draws the authoritative simulation frame, keyed by stable entity IDs. It does not own hitboxes, controls, pause state, or game progression. Its interpolation, visual effects and idle motion follow the simulation clock and respect the shared freeze.
**Mandatory world-space camera, orientation, proportions and animation rules:** [Visual standard](../docs/ART_DIRECTION.md). Read this before creating or modifying any arena artwork.
