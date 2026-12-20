# Proposed work

These are review topics, without dates or release commitments. See [current behavior](STATUS.md) first.

1. Expand test journeys around giant tree spacing, sloped root contact, felled trees across seams, old camps, pins, distant rebases, weather and all five presets. Exercise longer gardens, saplings and dyes. Review keyboard remaps and narrow landings.
2. Review the first-person body and tool grip, wing clearance, uneven-ground gait, HUD ring visibility and orchid studio framing. Compare each change with matched captures.
3. Study stream bank fitting, lip and impact effects and individual bud motion. Evaluate richer litter, fallen logs, epiphytes, shafts of light and post-rain droplets. Listen to the mix on speakers and headphones.
4. Profile additional GPUs and sustained journeys. Separate streaming stalls from drawing and presentation. Keep the [visual bar](VISUALS.md) intact.
5. Review the proposed vegetation palettes below and agree on their boundaries before changing placement. Consider a biome registry, per-biome resources and a smaller main coordinator once test coverage can protect random order, identifiers and save compatibility. No such abstraction is required by the present runtime.
6. Add a Windows x86-64 export and CI coverage for cold import, headless regressions and export. Verify each desktop build on native hardware with a Forward+ smoke test covering launch, flight and save reload. Evaluate macOS on Apple Silicon, including an app export and signing and notarization for distribution. Update [platform status](../REQUIREMENTS.md) as those checks pass.

## Proposed biome palettes

Use three vegetation and terrain palettes across the existing named regions. The ground and grass share a base hue, and exposed soil and rock stay within the same palette. These are proposed color targets for the existing meshes and ground materials.

| Biome | Canopy | Grass and undergrowth | Soil and rock |
| --- | --- | --- | --- |
| Golden Woodland | Honey maple with occasional Copper maple. Amber and ochre foliage. | Golden oat and Wind wheat in straw and muted olive. Small patches of cream Star daisies. | Ochre topsoil, tawny paths and warm-gray Split stone. |
| Emerald Rainforest | Rain laurel, Cathedral fig and Forked kapok in jade and deep emerald. | Shade grass, Fern and Bird’s nest in moss green. Mistbell Orchid at cascades. | Dark moss-green ground cover, damp umber soil in openings and muted green-gray Lichen stone. |
| Slate Highlands | Wind pine and Frost fir in blue-green. Trees thin out toward exposed peaks. | Sparse Fell tuft in sage and blue-gray, with muted blue Lupines in sheltered pockets. | Cool gray-brown soil, blue-gray Slate and pale gray rock above the tree line. |

1. Capture a baseline for the grove, a core patch of each region, several borders and the mountain tree line. Count canopy and ground-cover variants by region across fixed seeds and LODs.
2. Apply each palette to canopy, grass and terrain together, using the same biome weights. Blend adjacent palettes in narrow bands. Give wet banks and cliffs local variants within their parent palette.
3. Before changing any generated species, audit footprints, harvest results and saved IDs. Preserve seed draws, positions, catalog numbering, planted items and prior depletion records. If a palette would change existing world identities or collision, define a compatible generator revision before enabling it.
4. Compare before and after images at walking and flight height. Check biome composition, borders, chunk seams, origin shifts, LOD transitions and reloads with existing saves in disposable profiles.
