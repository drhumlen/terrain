# TerrainViz

A procedural 3D terrain generation and atmospheric exploration sandbox built with **Godot 4.8** (Forward+).

Every world is generated from a single seed with interleaved mountains, valleys, ocean islands, alpine rivers, volcanic cones, snowfields, lush meadows, living weather, wildlife, and a full day-night lighting cycle.

## Highlights

- **Procedural world & biomes:** Seeded `1150m × 1150m` terrain with interleaved mountain peaks, valleys, ocean islands, flowing alpine rivers, and volcanic mountains with downhill lava, ash, and smoke.
- **Lighting & sky:** Continuous 24-hour sun and moon arcs with golden hour, blue hour, volumetric fog and god rays, nebulae, and night-time northern lights (aurora).
- **Cloud-driven weather:** Large volumetric clouds form from rising vapor, drift across the sky, and shrink as they precipitate—rain and snow only fall beneath active rain or snow clouds.
- **Water & physics:** Refractive water with temperature-tinted ponds (icy blue to warm green), waves, swimming, splash ripples, glowing underwater corals, and throwable rocks that ripple based on size and speed.
- **Living world:** Chunked 3D grass that bends underfoot, sweeping wildflower drifts, unique procedurally generated trees (including festive snowy pines and sakura-tinted dead trees), snowmen, and roaming wildlife (crows, songbirds, rabbits, deer, bears, and foxes).
- **Mountain treasures & destruction:** Glittering, highly reflective ruby, emerald, and amethyst crystals (some glowing in the dark) plus gold, silver, and copper ore veins. Swing your sword to shatter gems, ores, snowmen, placed torches, boulders (2 hits), pebbles, moss, bushes, and flowers into tumbling debris.
- **Paragliding & wind:** Forward-gliding wing physics with banking turns, dive-for-speed, swoop lift on flare, aerodynamic stalls, ridge turbulence, and rising thermal updrafts over warm water and volcanoes.
- **Procedural audio:** Synthesized ambient soundscape and SFX with no external audio files—wind, rain, shore waves, night crickets/grasshoppers, distant owls and toads, varied birdsong, crow caws, surface-aware footsteps, sword swings, and object breaks.

## Requirements

- **Godot 4.8** (Forward+ renderer)

## Running

Open the project in Godot, or launch directly from the terminal:

```bash
godot --path .
```

Optional seed arguments:

```bash
godot --path . -- --seed=42
godot --path . -- --seed 12345
godot --path . -- --random-seed
```

On the first run from a fresh clone, Godot will automatically rebuild its local `.godot/` cache.

## Controls

| Action | Keyboard / Mouse | Controller (PS5) |
| --- | --- | --- |
| Move / Steer glider | `WASD` / Arrow keys | Left Stick |
| Look / Orbit | Mouse drag | Right Stick (inverted Y by default) |
| Jump / Toggle paraglider | `Space` (tap twice to glide) | Cross (`X`) |
| Sprint | `Shift` | `L1` (hold) |
| Dive (while gliding) | `C` / `Ctrl` | `L3` (hold) |
| Flare / Swoop (while gliding) | `S` / `Down` | Left Stick Down |
| Sword swing (destroys objects) | `Left Click` / `E` / `J` | Circle (`O`) |
| Throw rock (hold to charge) | `R` / `Right Click` | `R1` (hold to charge) |
| Launch firework (`10 ct`) | `K` | `R3` |
| Place / remove torch | `T` / `G` | D-Pad Right / Left |
| Toggle lantern | `L` | Square |
| Scrub time of day | HUD panel | `L2` (back) / `R2` (forward) |
| Cycle camera mode | `F` / `V` | Triangle |
| Zoom camera | Mouse wheel | D-Pad Up / Down |
| Toggle control panel | `H` | Options |
| Step world seed ±1 | `]` / `PageUp` / `+` and `[` / `PageDown` / `-` | — |

In **Free Fly** camera mode: `WASD` moves, `E`/`Space` rises, `Q` descends, and `Shift` speeds up.
