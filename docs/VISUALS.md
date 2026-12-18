# Visual review and measurement

![Red maples framing the bell and lake in Sunlake Grove](../media/grove.webp)

## What to keep

Aim for a gouache travel poster in motion. Let a dark trunk or stone frame a sunlit opening. Keep a clear path to the gold halo, blue shadows under warm leaves, distant periwinkle ridges and saturated turquoise shallows. The sky shifts from blue toward cream at the horizon. Inspect broad color masses from flight and bark striation, pointed grass, petal marks and worn edges at eye level.

- Trees should keep their silhouettes at medium range. Review root contact on slopes, canopy density, moving tips and the change to distant cutouts. Grass should part around the traveler and recede at solid objects.
- Compare shadow shape and direction, horizon coverage, the lake’s depth and reflection fallback, the separate stream ribbon and its brightest spray. Preserve the distinction between wet stone and metal.
- In first person check eye level, tool reach, head clipping and retained shadows. In third person look for the high auburn knot, ivory sleeve, teal folded fans and gilt tips. Watch the foot settle, launch anticipation, shoulder-to-elbow opening, banking and flare. Inspect against deep shade, glare and sky.
- Check both faces of the UI fonts, the gold interaction ring, HUD, journal, hotbar, placement preview and photo return. A missing mesh, font or material, new seam, major intersection or change to the intended density needs investigation.

![Looking up through the vines in Emerald Rainforest](../media/canopy.webp)

## Make a matched pair

Run `./dev capture` before and after a change on the same device. Compare the PNGs in the two printed run folders side by side. [The view script](../tools/views.gd) opens the actual journey at seed 74, High, 1600 × 900, clear weather, 30 fixed simulation steps per second, VSync off and dummy audio. It uses world X/Z and pitch/yaw in radians. The log records the resulting pilot and camera transforms, lens, quality and phase.

| File | Start X/Z | Pitch / yaw | Phase and view |
| --- | --- | --- | --- |
| grove | 0, 9 | −0.113 / 0 | 0.37, first person |
| forest | 125, −17 | −0.19 / −2.34 | 0.49, first person |
| canopy | 125, −17 | 0.92 / −2.34 | 0.49, first person |
| stream, journal | 138, −21 | −0.32 / −1.05 | 0.49, first person then journal |
| spring | 142, −24 | −0.38 / 0.85 | 0.49, first person |
| falls | 133, −37 | −0.19 / 3 | 0.49, first person |
| flight | 78, −21 at Y 47 | −0.39 / −1.57 | 0.49, F5 then 40 flight frames |

The pilot can settle a little after placement. Compare the logged positions first. Foliage, shader time, particles, temporal antialiasing, flock movement and streaming can cause pixel differences. Look for a persistent shift in composition, scale, shading or coverage. The three 120-frame samples include draw and presentation time. They are useful for matched comparisons on one setup.

## Other checks

- `./dev capture shoot` produces 12 fixed studies of the bounded garden including dawn, dusk, night, rain and fog. `./dev benchmark garden` opens that scene interactively.
- `./dev capture survey` covers nine journey cameras with Sola hidden. `./dev capture rocks` compares four collision sites with and without wire overlays. `./dev capture menu` covers title, settings, showroom and return.
- `./dev capture still` revisits five woodland and stream poses and looks up. `./dev capture cross` walks east after a jump to East 104 North 21. `./dev capture flightpass` starts aloft and requests landing. These last two request a 1280 × 720 window and write AVI plus stills at 24 Hz. Movie Maker reports a 1600 × 900 recording on the tested setup. `./dev capture soar` writes a 1600 × 900 flight replay at 30 Hz. Allow space for recordings.
- `./dev capture tracking` records the soar replay from a [side camera](../tools/tracking.gd). See [asset inspection](ASSETS.md) for plate and studio commands.

## Frame times

`./dev benchmark` exports the current release, then runs High, 1600 × 900, uncapped, VSync off with dummy audio. [The profile driver](../game/field/proof.gd) waits 90 frames per pose, then samples 320 completed draws apiece at the grove, woods, spring and rock slope, plus 1,800 airborne draws. Inspect `PERF` lines for median, p95, p99, worst, counts above 33 ms, position and renderer memory. `./dev benchmark presets` separately runs a short movement and UI pass at each quality level.

`./dev benchmark flora` isolates 2,002 plant instances across two detail levels in a fixed test bed. It times 240 frames after warmup and writes `flora_bed.png`. This excludes terrain, atmosphere and player movement.

Use the same display, drivers, power mode, resolution, weather and engine for both runs. Close competing workloads. Record the actual window size and compare routes before interpreting flight numbers. Fixed simulation rate, desktop presentation and live gameplay FPS are different measurements. No one route establishes a minimum frame rate.

### Canopy ridge experiment

`./dev benchmark canopy` runs three fresh seed 74 Highlands sessions at High and 1600 × 900. It saves matched start and end PNGs and reports frame-time percentiles, median viewport GPU time, draw calls, primitives and chunk attachments. It samples a stationary view and a scripted 240 m eastward, 36 m northward route with normal terrain streaming. The camera follows the same positions per rendered frame at a fixed altitude, with clear weather, fixed lighting and the HUD, pilot and sky fauna hidden.

The baseline uses normal tree batches. Replace mode combines coarse crowns from up to four existing terrain cells into a 96 m patch within the current outer tree band. Extend mode also draws patches beyond that band, up to 1.1 km from the camera, within the experimental ridge. Proxy geometry uses the existing deterministic tree positions and crown bounds. Patch generation runs once during setup, outside the measured interval. The prototype runs through this benchmark command using disposable profiles.
