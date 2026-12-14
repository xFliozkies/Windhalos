# World generation and streaming

One unit is one metre. Y is up, positive X is east and **negative Z is north**. The journal negates Z. Water in the main basin is at Y = 0. Seed 74 spawns at (0, 9) in X/Z.

## From coordinates to land

[The grove profile](../game/world/bench.gd) defines the hollow, path, common trees, guide structures and bell near (6, −23). [Atlas](../game/world/atlas.gd) extends that profile for the journey. The blend toward the regional field runs from radius 42 to 105 m. Outside the hollow, independent FastNoiseLite fields control warped continental relief, fine detail, ridges, valleys, climate and moisture. Selected lowland cells flatten at relic sites. These heights are independent of the harvest record.

Scalar sampling uses 8,192 m noise domains. Hash offsets and 576 m overlaps keep queries bounded. Keep scalar inputs as floats until a local position is needed. The signed integer chunk keys still impose a finite range. Godot’s hash and noise behavior are part of reproducibility.

[Batch](../game/world/batch.gd) builds position, normal, color and index arrays from the field, with skirts and shared boundary slopes. Color channels carry path, hue and Emerald strength for [the land shader](../game/world/land.gdshader). Generation also builds object transforms, coarse footprints, channels and grass instance buffers. Large neighboring footprints are sampled before trimming nearby small plants. Grass has its own random sequence. Read [biome authoring](BIOMES.md) before changing draw order.

![Mushrooms, fan palms and broad roots at eye level](../media/forest.webp)

## From a cell to the scene

1. [Stream](../game/world/stream.gd) predicts 0.56 seconds ahead. Movement over 10 m from the last plan triggers a fresh queue. Cell centers are 48 m apart. A level-zero tile covers ±24 m from its center.
2. `plan` orders cells by distance. The grid has 80, 36, 16, 8 or 5 subdivisions per side, with transitions at 74, 113, 250 and 425 m and extra slack on retreat. Removal starts beyond the preset limit plus 75 m.
3. WorkerThreadPool calls `generate` for terrain and placement data. Up to eight jobs run during loading and four thereafter. `backdrop` separately samples a 2,304 m terrain shell. A 96 × 96 occupancy texture hides covered parts of it.
4. `tick` waits for finished tasks. Only the main thread calls `attach`, uses the mutable [mesh catalog](../game/catalog.gd), attaches nodes, creates collision bodies and builds stream ribbons. Old nodes retire after replacement. Outstanding jobs are joined on exit.
5. `pilot.approach` waits for the next cell’s level-zero surface. The 1.74 m capsule has a 0.282 m radius. Near terrain uses layer 2, solid objects use layer 1. Freestanding stone uses full detail for contact. Trees use simplified wood. Rendering distance and nearby collision are separate.

At 384 m on either local horizontal axis, `rebase` advances the integer anchor by whole patches. The pilot, camera, horizon, active chunks, field effects and markers must shift consistently. `map_x` and `map_z` recover global coordinates. Local shader patterns and particles can shift at a rebase. [Save keys](SAVES.md) use cell centers and local offsets so changes survive unloading.

The title’s **Visual benchmark** uses [a bounded garden](../game/world/garden.gd), the common profile and a separate decoration pass. Use the streamed journey for biome and persistence work.
