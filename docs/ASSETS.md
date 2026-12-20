# Asset sources and regeneration

Normal play and export use committed assets. Regeneration overwrites runtime inputs in place. Work in a separate checkout and compare outputs before keeping changes. Preserve each asset’s path, `.import` settings and resource UID.

## What to edit

| Source | Runtime product or responsibility |
| --- | --- |
| [sola.py](../tools/assets/sola.py) | [sola.bin](../game/traveler/sola.bin). Millimetre profiles, painted sections and two-joint weights. Length-prefixed names, 12 floats per vertex and indexed triangles. [Runtime reader](../game/traveler/sola.gd) and [wing motion](../game/traveler/wing.gd). |
| [sculpt.py](../tools/assets/sculpt.py) | [Stone](../game/stone/) · 12 crag pairs at two levels and gesso.png. Cut planes and chipped hulls. Six floats per vertex for position and normal. [Quarry](../game/stone/quarry.gd) also generates grass meshes. |
| [botanical.py](../tools/assets/botanical.py) | [Canopy](../game/canopy/) · acer.png holds leaf masks and cutouts, sienna.png holds bark pigment, relief and lichen. Both are 1024². Keep mipmaps and channel meanings. |
| [score.py](../tools/assets/score.py) | [Sound](../game/sound/) · 13 mono 24 kHz WAVs for wind, surf, rain, thunder, footsteps, calls, bells and plucks. [Rill](../game/world/rill.gd) synthesizes rushing water. [Music](../game/sound/music.gd) generates and caches the wood crack, rustling foliage and landing thud at startup. |
| [fonts.py](../tools/assets/fonts.py) | [Variable originals](../tools/assets/fonts/) → [UI](../game/ui/) · Cinzel 500 and Manrope 560. The timestamp is pinned for repeatable static instances. Retain [font notices](../CREDITS.md). |
| [Catalog](../game/catalog.gd) | Runtime meshes from [trees](../game/canopy/trees.gd), [flora](../game/flora/plants.gd), [relics](../game/shrines/halos.gd), [forage](../game/world/forage.gd) and stone. [Field gear](../game/field/gear.gd) builds handheld and placed items. |

## Meadow grass

The game includes the mesh, scatter data and two textures. To regenerate them, open the [V2a source demo](https://trungduyng.gumroad.com/l/animegrassv2blender) with Blender 5.3.1 from the repository root, adjusting the download path as needed.

```sh
blender -b --factory-startup --disable-autoexec "$HOME/Desktop/Blender/AnimeGrassTutorialVersion2a_Demo_Blender51.blend" --python-exit-code 1 -P tools/assets/meadow.py
./dev setup
```

[The exporter](../tools/assets/meadow.py) disables the demo flower modifier and evaluates the grass Geometry Nodes on a flat, fully covered 12 cm patch with wind turned off. The source file stays unchanged. It writes three files under [stone](../game/stone/).

- `meadow.bin` contains little-endian 32-bit floats. The six curved blades of `GRASSPIECE` have six vertices each, with XYZ position and custom normal in Godot coordinates. Both faces render from one set of triangles. Five scatter seeds follow with 14 tufts each. Four floats per tuft give local XZ and a two-component rotation axis whose length encodes scale.
- `meadow.png` is the packed 2048² normal map. Import as linear data with mipmaps.
- `meadow_wind.png` stores 512² samples of the two Geometry Nodes noise fields. Red carries gusts and green carries ripples. The [grass shader](../game/stone/grass.gdshader) decodes each channel as `2 * value - 1`, scrolls them at separate speeds and rotates each tuft about its root.

[Quarry](../game/stone/quarry.gd) scales the blades by 3.25 and the root spacing by 6.4 to fit existing meadow placements. UV.y tracks blade height and UV2 stores the root. Lower detail uses nine tufts and one cross section per blade. [Batch](../game/world/batch.gd) fits each patch to the terrain and passes path coverage separately. Windhalos retains its own biome colors and wildflowers.

[Grass and terrain](../game/stone/meadow.gdshaderinc) share a world-space normal map, the demo’s Linear Light blend, color ramps and grading. The red and alpha channels of gesso.png warp the coordinates to break up repeating patterns. A local variance-weighted filter approximates the demo’s painterly finish on these materials. Flowers, trees and the HUD keep their own rendering.

In [Photo Mode](PLAY.md), G opens the [live controls](../game/ui/meadow_panel.gd) for the meadow shader globals. Defaults are in [project.godot](../game/project.godot). Saved overrides live in `user://Living/meadow.cfg` independently of world slots.

## Rebuild one family or all

Use Python 3.12 with venv and pip support. [Pinned versions](../tools/requirements.txt) cover the five scripts below. On Debian-derived systems the venv module may require the matching python3-venv package.

```sh
python3 -m venv .local/assets
.local/assets/bin/python -m pip install -r tools/requirements.txt
.local/assets/bin/python tools/assets/sola.py
.local/assets/bin/python tools/assets/sculpt.py
.local/assets/bin/python tools/assets/botanical.py
.local/assets/bin/python tools/assets/score.py
.local/assets/bin/python tools/assets/fonts.py
./dev setup
./dev test
git diff --stat -- game
```

Run only the relevant generator for a small change. Compare faces in the showroom, check contact after geometry edits, and compare [matched views](VISUALS.md) at more than one detail level. A numerical library or platform change can affect triangulation or rounding. Investigate unexpected differences before updating the runtime files.

## Inspect the collection

`./dev showroom` opens the studio. Use 1–6 for Stone, Meadow, Trees, Wildflowers, Relics and Forage. Use 7 for Sola. Left/right select a variant or pose. Drag to orbit, wheel to zoom, WASD and Q/E to fly, Space to turn, J/K to move the light, R for a 2 m scale, G for ground and H for labels. L, M and F cycle detail, surfaces and wireframe on environmental models. Esc exits.

- `./dev showroom catalog` is headless. It generates a CSV with 117 detail rows for 12 stone forms, 5 grass clumps, 17 trees, 10 wild plants, 3 relics and 3 forage models. Only trees use three levels.
- `./dev showroom plates` writes the CSV and 50 level-zero PNGs under `library/` in the same run folder. For an optional contact sheet, set `run` to that folder and use `.local/assets/bin/python tools/sheet.py "$run/library/*.png" "$run/library.jpg" 350 5`.
- `./dev showroom emerald` renders the six rainforest specimens and builds `emerald/AssetSheet.png`. Check the orchid in play too. Its tips can clip the studio frame.
- `./dev showroom studio` produces ten character studies in `studio/`. Inspect grip, face, wing folds, shade and backlight.
- `./dev showroom previews` renders the standalone [tree](../game/canopy/preview.gd), [plant](../game/flora/inspect.gd) and [halo](../game/shrines/proof.gd) studies. Use them for close detail and silhouette checks.

The catalog caches by group, variant and detail. Its mutable builders are main-thread resources. Reordering groups or variants can break existing worlds. Keep the full-resolution rock data and traveler payload in exports.
