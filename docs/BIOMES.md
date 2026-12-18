# Working on a biome

The current rules live in [atlas.gd](../game/world/atlas.gd). There is no registry. A region label, material blend and planted species need not have identical boundaries.

## Outer lowlands

Beyond 650 m from the origin, the ground gradually changes with climate and moisture. The radial blend reaches full strength at 800 m. Water, mountains and Emerald Rainforest retain priority. The journal records the dominant profile when its coverage reaches half strength.

| Climate | Wetter | Drier |
| --- | --- | --- |
| Cool | Moonbloom Reach | Windgrass Plains |
| Warm | Amber Savanna | Redglass Desert |

All worlds share the climate shading and region names. Only new worlds use [generation 1](SAVES.md) relief and vegetation. Older slots retain their existing landforms, plants, relic positions and harvest keys. Run `./dev test world` to check distribution and relief.

| Region | Harvestable plant | Seed 74 sample (east, north) |
| --- | --- | --- |
| Moonbloom Reach | Lunar lantern | −576, −2448 |
| Windgrass Plains | Silk plume | 1488, −3120 |
| Amber Savanna | Sun spear | −2544, 3360 |
| Redglass Desert | Coral agave | −336, −2640 |

Press E to pick a bloom, or equip shears and press E to take a cutting. Plant a cutting in a planter and water it once. After 65 seconds of active play, collect three blooms. Wild plants regrow after six minutes of active play.

The four plants occupy Wildflowers indices 10–13 in that order. Keep their item names stable in `Catalog.flower_items` for inventory and planter saves. Bird’s nest and Fan palm (8–9) remain decorative.

## Emerald Rainforest

`region` first tests the 50 m grove, high peaks, highlands and low water. Emerald then takes priority over Saffron Downs, Jade Wood and Cinder Vale when its strength exceeds 0.5. `emerald` combines moisture and climate, fades in over radii 90–132 m, and fades out over heights 19–31 m. [The main loop](../game/main.gd) holds the Emerald label until strength falls below 0.4 or the next region is Mirrorwater.

![Emerald trees facing autumn woodland](../media/border.webp)

- A jittered 7 × 7 grid chooses tree sites. An existing candidate can become a Cathedral fig, Forked kapok or Rain laurel (14–16). `batch.original` preserves the older variant for depletion. The visible species determines the sapling. Vines belong to the host.
- Existing scatter and grass thin in dense forest. A separate generator seeded with the cell hash XOR 9041 adds Bird’s nest and Fan palm (8, 9). Keep independent draws and the order of all previous catalog entries.
- `spring` samples a 24 m lattice. The source must have elevation 3–21 m and strength at least 0.62. Each of at most 48 steps takes the lowest of twelve points 1.25 m away. Short, flat or trapped paths fail. Accepted paths have more than eight points, a drop over 0.62 m on at least one step and an end below −0.24 m.
- The owning near cell enumerates offsets 0 and 24 on both axes. Nearby batches separately sample paths to clear vegetation. Only the source adds the channel, bank stones, plants and the orchid near the third point. [Rill](../game/world/rill.gd) constructs a five-vertex cross section, spray and positional synthesized noise. [Stream.water_at](../game/world/stream.gd) queries the centerline separately. No height carving occurs.
- **Mistbell Orchid** is Wildflowers 7. [The plant builder](../game/flora/plants.gd) gives it ivory and amber petals. [Field work](../game/field/work.gd) handles shear, plant, water, harvest and the dusk light. After 65 seconds of watered growth, the whole plant widens at dusk and a child light intensifies. Individual buds do not animate.

![Approach to the spring on seed 74](../media/upstream.webp)

## Garden check

After reload, the orchid integration test checks the live plant’s width and light in daylight and again at dusk.

![A mature Mistbell Orchid lighting the grass beside its planter at dusk](../media/orchid.webp)

## Change checklist

1. Record the original region scan and matching views. Use [the player route](PLAY.md) or `./dev run -- emerald`. On seed 74 the source is (144, −24). Other sampled sources include (216, 24) on seed 142 and (−24, −120) on 614.
2. Keep elevation and random draws stable. For an extra family, add its geometry, catalog entry and LODs, then consider footprint, collision, harvest kind, held model, icon and persistence. Check [the map](INDEX.md) for each path. Keep scene work on the main thread.
3. Run `./dev test world`, `./dev test biome emerald`, `./dev test integration proof` and `./dev test integration orchid`. Compare the distribution fixture before changing expectations. Investigate any difference in old IDs or stream ownership.
4. Review the crossing, canopy and both banks in play, at different detail levels and in wet weather. Check depleted objects after a reload. A downhill centerline alone cannot establish a good bank fit.
