# World generation and streaming

One unit is one metre. Y is up, positive X is east and **negative Z is north**. The journal negates Z. Water in the main basin is at Y = 0. Seed 74 spawns at (0, 9) in X/Z.

## New journeys

[Settlements](../game/world/settlements.gd) (`highlands-2`) extends [Highlands](../game/world/highlands.gd) (`highlands-1`), which wraps the [Fold 1 field](../game/world/fold.gd). The 768 m starting radius retains Atlas. A smooth apron attenuates its fine relief through 1,800 m and transitions to the regional field between 1,200 and 6,000 m. Beyond that radius the height is identical to Fold 1. See the [terrain guide](TERRAIN.md) for scale bands, owner lookup, height compression and example coordinates.

In `highlands-2`, [Villages](../game/world/villages.gd) solves deterministic Highland Hamlets on a 576 m macro-grid outside the central Sunlake Grove cell. Each village stays strictly inside its cell margin so pad grading (`height`), road painting (`path`), and vegetation clearing stay O(1) and C1-continuous across every 48 m chunk boundary. Every hamlet anchors around an awakenable Bell Pavilion (`Villages` catalog group from [kit.gd](../game/villages/kit.gd)), with branching terrain-following lanes, weighted modular plots, walkable porches, and flight-range LODs. Village ground stores crop warmth in green and the remaining natural cover in alpha. Gold plots replace natural vegetation with rows of wind-blown wheat on slopes up to about 17 degrees. Short decorative timber fences (without collision) line wheat plots near lanes, with openings for access, damaged rails and clusters of tied sheaves on stable ground. Hamlets assign visible roles to match their surroundings: farmer cottages cluster near planted wheat fields and scale with arable area, walkable timber fishing docks and fisher cottages appear along suitable basin shorelines (omitted in dry upland hamlets), and market stalls expand with hamlet prosperity. The lookout uses a stable high point near the village edge. A timber bridge can connect a village road to a building across basin water or a steep dry ravine. Footpaths connect the bridge to both destinations. Roadside lanterns fade with daylight and unload with their chunk. Each hamlet searches for a level wheat patch clear of paths and buildings for one scarecrow. Wheat uses the meadow renderer and does not provide a harvest action. Distant horizon rings continue to sample base `Highlands` without local village solves.

Outside the grove, low valleys continue to use Atlas placement. Cells centred at or above 45 m get seeded groves, stone, bells, forage, flowers and grass according to slope and height. Interactive transforms use independent streams from density-controlled meadow cover. Tree cover thins from 1,050 to 2,150 m. The mountain shader uses a shared 3,600 m reference elevation with broad rock and snow transitions. Each generation job owns its Fold caches. Only the main thread builds mesh resources, attaches nodes and updates the occupancy mask.

The 95 km camera sees eight nested terrain grids with half-widths from 1,152 to 147,456 m. Outer grids leave a hole for the previous grid and share its border. The previous shell stays visible while the main thread stages one replacement ring per frame. Near chunks and collision still use the normal 48 m stream. Distant peaks and steep faces are approximate. The flight ceiling follows local ground with 252 m of headroom.

## Atlas and the starting region

[The grove profile](../game/world/bench.gd) defines the hollow, path, common trees, guide structures and bell near (6, −23). [Atlas](../game/world/atlas.gd) extends that profile for the journey. The blend toward the regional field runs from radius 42 to 105 m. Outside the hollow, independent FastNoiseLite fields control warped continental relief, fine detail, ridges, valleys, climate and moisture. Selected lowland cells flatten at relic sites. These heights are independent of the harvest record.

Scalar sampling uses 8,192 m noise domains. Hash offsets and 576 m overlaps keep queries bounded. Keep scalar inputs as floats until a local position is needed. The signed integer chunk keys still impose a finite range. Godot’s hash and noise behavior are part of reproducibility.

[Batch](../game/world/batch.gd) builds position, normal, color and index arrays from the field, with skirts and shared boundary slopes. Color channels carry path, hue and Emerald strength for [the land shader](../game/world/land.gdshader). Generation also builds object transforms, coarse footprints, channels and grass instance buffers. Large neighboring footprints are sampled before trimming nearby small plants. Grass has its own random sequence. Read [biome authoring](BIOMES.md) before changing draw order.

![Mushrooms, fan palms and broad roots at eye level](../media/forest.webp)

## From a cell to the scene

1. [Stream](../game/world/stream.gd) predicts 0.56 seconds ahead. Movement over 10 m from the last plan triggers a fresh queue. Cell centers are 48 m apart. A level-zero tile covers ±24 m from its center.
2. `plan` orders cells by distance. The grid has 80, 36, 16, 8 or 5 subdivisions per side, with transitions at 74, 113, 250 and 425 m and extra slack on retreat. Removal starts beyond the preset limit plus 75 m.
3. WorkerThreadPool calls `generate` for terrain and placement data. Up to eight jobs run during loading and four thereafter. `backdrop` separately samples a 2,304 m terrain shell. Highlands adds the outer rings described above. A 96 × 96 occupancy texture hides covered parts of it.
4. `tick` waits for finished tasks. Only the main thread calls `attach`, uses the mutable [mesh catalog](../game/catalog.gd), attaches nodes, creates collision bodies and builds stream ribbons. Old nodes retire after replacement. Outstanding jobs are joined on exit.
5. `pilot.approach` waits for the next cell’s level-zero surface. The 1.74 m capsule has a 0.282 m radius. Near terrain uses layer 2, solid objects use layer 1. Freestanding stone uses full detail for contact. Trees use simplified wood. Rendering distance and nearby collision are separate.

At 384 m on either local horizontal axis, `rebase` advances the integer anchor by whole patches. The pilot, camera, horizon, active chunks, field effects and markers must shift consistently. `map_x` and `map_z` recover global coordinates. Local shader patterns and particles can shift at a rebase. [Save keys](SAVES.md) use cell centers and local offsets so changes survive unloading.

The title’s **Visual benchmark** uses [a bounded garden](../game/world/garden.gd), the common profile and a separate decoration pass. Use the streamed journey for biome and persistence work.
