# World generation and streaming

One unit is one metre. Y is up, positive X is east and **negative Z is north**. The journal negates Z. Water in the main basin is at Y = 0. Seed 74 spawns at (0, 9) in X/Z.

## New journeys

[Geology](../game/world/geology.gd) assigns seeded 1,024 m groups to new journeys. It samples Shattered Peaks, Stump Badlands and Tibesti Massif from Hesiod heightfields. Their relief tapers over 192 m to a shared lowland surface. The starting hollow blends into that surface. Plains favor grass, sparse honey and crimson maples, small rocks and flower patches. Mountain slopes add green trees, ferns and myrtle, with grass and exposed rock at higher elevations.

The terrain data in `game/world/geology/` comes from the companion terrain editor's 512 × 512 Hesiod exports. Each file contains row-major unsigned 16-bit little-endian samples. The generator assigns a separate relief in metres to each group.

## Highlands saves

[Highlands](../game/world/highlands.gd) wraps the [Fold 1 field](../game/world/fold.gd). The 768 m starting radius retains Atlas. A smooth apron attenuates its fine relief through 1,800 m and transitions to the regional field between 1,200 and 6,000 m. Beyond that radius the height is identical to Fold 1. See the [terrain guide](TERRAIN.md) for scale bands, owner lookup, height compression and example coordinates.

Outside the grove, low valleys continue to use Atlas placement. Cells centred at or above 45 m get seeded groves, stone, bells, forage, flowers and grass according to slope and height. Interactive transforms use independent streams from density-controlled meadow cover. Tree cover thins from 1,050 to 2,150 m. The mountain shader uses a shared 3,600 m reference elevation with broad rock and snow transitions. Each generation job owns its Fold caches. Only the main thread builds mesh resources, attaches nodes and updates the occupancy mask.

The journey camera defaults to 1.5 km. Highlands use two terrain grids with half-widths of 1,152 and 2,304 m to cover the configurable view distance as the traveler moves. Outer grids leave a hole for the previous grid and share its border. The previous shell stays visible while the main thread stages one replacement ring per frame. Near chunks and collision still use the normal 48 m stream. Distant peaks and steep faces are approximate. The flight ceiling follows local ground with 252 m of headroom.

## Atlas and the starting region

[The grove profile](../game/world/bench.gd) defines the hollow, path, common trees, guide structures and bell near (6, −23). [Atlas](../game/world/atlas.gd) extends that profile for the journey. The blend toward the regional field runs from radius 42 to 105 m. Outside the hollow, independent FastNoiseLite fields control warped continental relief, fine detail, ridges, valleys, climate and moisture. Selected lowland cells flatten at relic sites. These heights are independent of the harvest record.

Scalar sampling uses 8,192 m noise domains. Hash offsets and 576 m overlaps keep queries bounded. Keep scalar inputs as floats until a local position is needed. The signed integer chunk keys still impose a finite range. Godot’s hash and noise behavior are part of reproducibility.

[Batch](../game/world/batch.gd) builds position, normal, color and index arrays from the field, with skirts and shared boundary slopes. Color channels carry path, hue and Emerald strength for [the land shader](../game/world/land.gdshader). Generation also builds object transforms, coarse footprints, channels and grass instance buffers. Large neighboring footprints are sampled before trimming nearby small plants. Grass has its own random sequence. For rendering, each grass patch follows the height and interpolated normal of its ground triangle. The 20 floats per instance hold the transform, a color with path coverage in red and four custom values for hue and footprint clearance. This adjustment leaves object transforms and wildflower placement intact. Read [biome authoring](BIOMES.md) before changing draw order.

![Mushrooms, fan palms and broad roots at eye level](../media/forest.webp)

## From a cell to the scene

1. [Stream](../game/world/stream.gd) predicts 0.56 seconds ahead. Movement over 10 m from the last plan triggers a fresh queue. Cell centers are 48 m apart. A level-zero tile covers ±24 m from its center.
2. `plan` orders cells by distance. The grid has 80, 36, 16, 8 or 5 subdivisions per side, with transitions at 74, 113, 250 and 425 m and extra slack on retreat. Removal starts beyond the preset limit plus 75 m.
3. WorkerThreadPool calls `generate` for terrain and placement data. Up to eight jobs run during loading and four thereafter. `backdrop` separately samples a 2,304 m terrain shell. Highlands adds the outer rings described above. A 96 × 96 occupancy texture hides covered parts of it.
4. `tick` waits for finished tasks. Only the main thread calls `attach`, uses the mutable [mesh catalog](../game/catalog.gd), attaches nodes, creates collision bodies and builds stream ribbons. Old nodes retire after replacement. Outstanding jobs are joined on exit.
5. `pilot.approach` waits for the next cell’s level-zero surface. The 1.74 m capsule has a 0.282 m radius. Near terrain uses layer 2, solid objects use layer 1. Freestanding stone uses full detail for contact. Trees use simplified wood. Rendering distance and nearby collision are separate.

At 384 m on either local horizontal axis, `rebase` advances the integer anchor by whole patches. The pilot, camera, horizon, active chunks, field effects and markers must shift consistently. `map_x` and `map_z` recover global coordinates. Local shader patterns and particles can shift at a rebase. [Save keys](SAVES.md) use cell centers and local offsets so changes survive unloading.

The title’s **Visual benchmark** uses [a bounded garden](../game/world/garden.gd), the common profile and a separate decoration pass. Use the streamed journey for biome and persistence work.
