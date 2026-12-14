# Current status

Windhalos is a playable Linux development build. The current source opens in first person. F5 works on foot and in flight. Sola can walk, swim, fly, land, gather, cut trees, break freestanding rocks, craft, drop items, store supplies, place guides, plant, water, dye her trim and visit optional bells. Photo mode, the journal, five quality levels, the asset showroom and a bounded visual benchmark are available.

New seed slots use the Highlands generator with a mountain horizon and altitude-dependent vegetation. Old saves and existing scripted proofs stay on Atlas. The [terrain guide](TERRAIN.md) covers inspection, rendering and known limits.

The streamed world includes Sunlake Grove, Mirrorwater, Cinder Vale, Saffron Downs, Jade Wood, Slate Highlands, The Pale Crown and Emerald Rainforest. [The Emerald guide](BIOMES.md) explains the moisture field, spring ribbon, three trees, orchid, nest fern and palm.

![The journal on the spring bank](../media/journal.webp)

## What has been exercised

- Godot 4.8 on Linux x86-64, Forward+ Vulkan, RTX 4050 Laptop. [The tests](DEVELOPMENT.md) cover deterministic elevations, matching edge normals, reversed placement, five densities, inventory operations, 4,356 capsule sweeps, save upgrades and scripted journeys.
- The Highlands integration test creates a fresh journey through the title, checks the grove, reloads at a cone and a shelf, and climbs and resumes in flight above the old altitude limit.
- The Atlas distribution fixture samples 5,329 points per seed on ten seeds including water. On seed 74, 724 samples fall in Emerald and eight accepted springs occur on the sampled lattice. These are local samples.
- Two empty-pack outings exercise crafting, storage and planting. The orchid route supplies equipment, jumps between sites and advances the growth clock. The clearing test revisits a depleted starting cell after an origin shift and quality change. [Paired views](VISUALS.md) cover the grove, forest floor, canopy, spring, journal and flight.
- The read-only Linux workflow checks import, headless tests and export. Local checks do not imply a hosted CI result, support for other platforms or sustained performance on other devices.

## Limits to keep visible

- Branches, roots, wing tips and tools can intersect terrain or other geometry. Feet can slide and a steep downward flight view can reveal part of Sola. The interaction ring can remain when the HUD is hidden. The showroom can crop orchid tips.
- Steep turquoise channels can look angular. Downhill center points do not guarantee a fitted shoreline. Spray and waterfall contact are approximate. The cultivated orchid spreads as a whole. There is no separate bud animation.
- Large trees near seams, camps made in older worlds, felled trees at boundaries, pin placement after long trips and repeated origin shifts need broader testing. A fast crossing can show detail changes or a frame stall.
- The current proof set cannot establish every combination of seed, collision angle, weather, quality, key remap or long-running save. Dummy audio runs do not verify speaker playback. Forced frame-limit exits can report resources still in use. Prefer a normal close.

See [proposed work](ROADMAP.md) for the remaining reviews. No project license has been approved.
