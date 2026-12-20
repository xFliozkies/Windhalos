# Geography field guide

Use standard Godot 4.8 stable. Run `./dev terrain inspect` from the repo root. This developer tool lives outside the exported project. Atlas always opens first unless you pass a bookmark. New Living journeys use [Highlands](WORLD.md#new-journeys). Old saves stay on Atlas. The inspector does no save conversion or placement migration.

## Play a mountain location

Use `./dev terrain play cone` or substitute `massif`, `mesa`, `domes`, `folds`, `plateau`, `young-ridge` or `highland`. This opens the main game at the corresponding study coordinates in a disposable seed 74 profile. You start on the ground, including at the two aerial study locations. Use F to fly and E to climb. The temporary profile disappears on exit. Run `./dev run` for persistent journeys.

## Read a section

1. On the opening map the red line follows the east face. Hover over its graph to see the matching map position. Right-drag from the centre south to compare. A section samples every 0.5 m up to 1,024 intervals. Grade is the steepest absolute segment angle. Vertical exaggeration (VE) compares graph scales. A steep section alone cannot rule out a gentler path.
2. Left-click to recenter, drag to pan and wheel to zoom under the pointer. Enter four space-separated numbers in the top field and press Enter to apply. The order is seed, east, north, metres per sample. Use a signed 32-bit seed. North is **negative Z**. Reports use X/Z. Home sets the opening coordinates. B switches Atlas and raw fold-1 in place. H selects the playable highlands-1 field. Its geological readout describes the underlying Fold values and shows the final journey height separately within the grove transition.
3. L cycles relief shading, elevation, contours, slope, relief range, suitability and then candidate fields. R changes the half-width of the relief square between 10, 100 and 1,000 m. Relief is max minus min over a 5×5 lattice spaced at half the radius. Compare like radii. A first coarse image gives way to 280×175 samples at 0.05–5,000 m spacing. Above or at 100 m, elevation uses the highest of the centre and four quarter-pixel offsets to retain narrow crests. This biases broad views upward and still misses some summits. The centre readout, sections and site tests always query exact positions. Contours are sampled elevation bands. Map grades use centred differences across two pixels.
4. F cycles 5, 10 and 30 m squares. The fine test checks both triangles in every 0.5 m cell, reports the largest four-connected area at ≤5°, and flags outside cells over 12°. Twist is the maximum absolute difference between the two diagonal height sums in any one cell. These are terrain estimates only. The broad suitability layer uses the map gradient.
5. Enter from the map loads a disposable surface. Look with the mouse, move with WASD and hold Shift for speed. E rises and Q descends along world Y even when looking up or down. Shift alone holds position. G toggles ground following on the collision mesh with the pilot's 0.94 radian slope limit. M cycles clay, the journey land shader and slope classes. V toggles sample vegetation and props from the central chunk. B preserves absolute camera pose, so it can land inside a higher surface. Esc returns to the original map and Enter grounds the camera again.
6. When refinement finishes press P for a numbered PNG, matching bookmark and `-survey.json`. O on the map reloads the last exported map state. Reopen a camera or map with `./dev terrain inspect artifacts/terrain/run.XXXXXXXX/1.json` using the path printed by the runner. The inspector uses a new output directory on each launch.

## Route through fold-1

Press B once from the initial Atlas map. Paste one row's four numbers in the field. The plate numbers refer to `./dev terrain plates`, which pairs map sections and clay views after six adjacent maps at three scales.

| Input | Look for | Plates |
| --- | --- | --- |
| `74 0 -230000 50` | Low plain, 5.62–9.37 m over 10 km east-west at 10 m spacing | 7–8 |
| `74 59565 -61214 50` | Branching ridge around 1,514 m | 9–10 |
| `74 85804 -31039 10` | Saddle, worst of 31 one-metre cross-spine grades at 20 m intervals about 5.32° | 11–12 |
| `74 49910 -66868 8` | Scarp, nearby eastward grade 74.51° | 13–14 |
| `74 60887 -56047 5` | Shelf around 695 m | 15–16 |
| `74 -2841754 -3318367 80` | Selected massif at 14,840 m above datum | 17–18 |
| `142 50756 -54414 50`, `614 39121 -58487 50` | Different profiles on the central owner | 19–22 |
| `74 35000 -54000 100`, `74 81000 -54000 100` | Opposing foothills | 23–26 |
| `74 -2891754 -3323367 400`, `74 -2809754 -3340867 200` | Look east then west from the low approaches to the massif | 27–30 |

## How the preview works

[Atlas and streaming](WORLD.md) describe the existing field. The opening hollow blends over 42–105 m and relic cells flatten locally. Seeded placement depends on 48 m centres, slope, land height and draw order. Trees generally stop at 38 m. Land shading blends stone over 27–50 m and snow over 55–66 m with texture and slope offsets. Keeping these cuts makes high country snowbound. Use clay to judge geometry. No water, climate or ecology simulation is added.

Fold 1 uses metres and the same Y=0 datum. The inspector supports centres through ±1,000,000,000 m on each axis. That conservative bound keeps cell keys, domain indices and the inspection margins inside signed 32-bit coordinates. Scalar math remains double precision until local mesh offsets. FastNoiseLite receives bounded domain-local inputs through Atlas's salted 8,192 m tiles with 576 m crossfades. Hash collisions and ordinary float precision still apply. There is no repeated map texture or travel state.

The province lattice is warped by two smooth displacements. Four 320 km nodes blend through cubic weights. Their age, resistance and direction control the belt anchored in each 96 km cell. Hash inputs include version, seed, independent layer, integer owner and index. Centre lines bend over several wavelengths and share a peak phase with spurs and passes. The analytic envelope vanishes at ±78 km along and ±32 km across, with at most 5.85 km of centre displacement. Even the farthest corner fits within 96 km. A 3×3 row-major search therefore includes every possible owner. Negative indices use floor. Contributions add in that order and the first largest contribution supplies labels.

Age broadens the asymmetric spine. Resistance and age modulate an offset ravine. A cross-slope basin, a short fault, a smooth flank compression for shelves and attenuated ground noise add detail. Cone, mesa, plateau, dome and fold families vary the cross-section. This is an analytic height field. Repeated folds and broad, smooth silhouettes are visible in some ranges. The province map shows the strongest weight, with valleys along blends. The clicked readout lists all four weights in NW, NE, SW, SE order. Pass and spur layers show continuous influences, not a route solver.

An uplift draw above 0.9996 can support a giant. The selected owner (−30, 34) on seed 74 drew 0.99989544. The final function is `15000 * tanh((base + uplift + detail) / 15000)`. For finite inputs this stays below 15 km mathematically at every point, approaching the limit with decreasing derivative. Floating point can round to the limit. Linear mesh interpolation also stays within the bound. A summit's absolute height does not measure its local relief.

## Reproduce the measurements

- `./dev terrain check` covers parallel, reversed, cold and evicted samples, old and new boundaries, negative coordinates, reference heights, the giant, synthetic ceiling stress and shared geometry. On seed 74 at E 88 N 329, Atlas returned 128.583 m. A 0.1 m search within ±5 m found 130.302 m at E 88 N 328.6. East and south 100 m sections peaked at 80.80° and 78.12°. Collision on the triangulated surface measured 0.564 m below the query. E −99,999,988 N 99,999,329 returned 37.581 m with collision 0.050 m lower. Plates 31–36 show the two maps, clay and normal material.
- `./dev terrain scan` adds 60 windows across seeds 74, 142, 614 and 1–7. Each is 33×33 about X/Z (88,−329), (59000,54000) or (−99999988,−99999329), at 2, 2,000 or 12,000 m spacing. Local grades use ±0.5 m on both axes. Connected counts in windows are adjacent samples, not measured square metres. The table gives median per-window percentiles and mean gentle fractions. Sparse windows cannot estimate rare-event frequency.

| Generator / spacing | Height p05 / p50 / p95 (m) | Grade p50 / p95 (°) | ≤5° |
| --- | --- | --- | --- |
| Atlas 2 m | 1.9 / 6.9 / 12.2 | 17.4 / 47.8 | 6.9% |
| Atlas 2 km | −8.2 / 5.2 / 56.9 | 17.3 / 61.3 | 7.9% |
| Atlas 12 km | −7.8 / 5.3 / 59.8 | 17.2 / 61.4 | 7.7% |
| Fold 2 m | 45.2 / 45.5 / 45.7 | 1.0 / 1.8 | 80.0% |
| Fold 2 km | 10.8 / 55.5 / 370.6 | 1.7 / 5.3 | 87.2% |
| Fold 12 km | 6.2 / 44.5 / 757.9 | 1.3 / 10.8 | 83.7% |

Targeted foot, shelf and upper samples are separate. At the seed 74 shelf centre E 60887.219 N −56046.511, 5/10/30 m squares had spans 0.067/0.123/0.322 m and connected areas 25/100/900 m². At the foot and upper reach the 30 m connected areas were 80.25 and 312.5 m². Nine of ten targeted shelf centres had the full 900 m². These are deliberately favourable sites.

For a less steep approach see `crossings.json`. Two 1 km sections transverse to the same belt use 1,024 intervals each. The fault from E 52008 N −66642 to E 51398 N −65850 peaks at 81.34° and climbs 329 m. Going around its end from E 60711 N −63192 to E 60100 N −62400 peaks at 12.96° and climbs 58 m. These are local comparisons with different endpoints.

## Horizon and cost

The legacy Atlas journey uses the configurable far plane (1,500 m by default), a shell with a 2,304 m half-width and near grids of 80/36/16/8/5 subdivisions, with up to eight loading and four play jobs. The inspector uses a 0.14–95,000 m camera, fixed sun and fog, and 13 nested grids of 80 subdivisions. Spacing doubles from 0.6 m to 2,457.6 m. The centre and first ring provide triangle collision. Each odd border vertex lies on the next grid's chord. Checks compare 324 shared heights and normals and 1,968 shared nested positions and normals. The horizon is approximate, especially over Atlas. Shadows, fog and distant silhouettes can change on rebuild.

One map worker discards superseded rows. After the initial build, workers sample newly exposed strips and reuse overlapping heights and colours. Each grid moves in 16-sample steps, with finer grids moving more frequently. The main thread stages one replacement per frame, then swaps the affected rings together. The old surface stays visible throughout. A single pending set limits the backlog. Each field holds at most 256 owner entries, 256 datum entries and 16 nine-owner neighbourhoods, which can retain references across owner eviction. The map retains one displayed texture. Ring array payload is about 4.8 MB per build before engine copies and placement data.

At 384 m the local camera origin shifts by whole 48 m cells. This keeps the same camera and terrain in view. Plates 37–38 check a 60 m eastbound shelf walk, replay and an additional 8.5 km of altitude. At the selected giant the collision error was −0.026 m. Float32 vertical spacing at 15 km is about 0.001 m. These measurements did not require a vertical origin shift. The preview uses a ground-following ray, not the full player capsule, flight or landing controller. A full loading screen appears on entry or generator changes. During fast flight the finest grid can lag behind the camera while coarser ground remains visible. Run `./dev terrain travel` to exercise the walk, vertical controls at a pitch, and 1.08 km of simulated Shift flight across two origin shifts.

Run `./dev terrain bench` on an idle display. These initial full-build measurements predate incremental travel and exclude streaming costs. The following is one Godot 4.8 stable Forward+ run on an i5-13450HX and RTX 4050 Laptop GPU at 1280×720, VSync off, same clay preview with 0.45 placement density. At seed 74 N −230000, cold and repeat passes query 4,096 points at 0.6 m spacing. Then 12 builds from E 0 to 1056 at 96 m intervals each warm up for 20 draws and measure 45 draws moving 0.12 m east per draw. Frame percentiles exclude rebuild waits.

| Field | First / repeat queries (ms) | Build range (ms) | 540 draws p50 / p95 / p99 (ms) | Peak sampled engine static MB |
| --- | --- | --- | --- | --- |
| Atlas | 11.50 / 11.47 | 694–951 | 1.25 / 3.37 / 7.57 | 107.8 |
| Fold 1 | 37.81 / 37.69 | 1573–1734 | 1.11 / 3.02 / 3.34 | 114.0 |

The final six Fold samples stayed between 112.9 and 114.1 MB. These are whole-engine static allocations sampled after each leg. They exclude GPU memory and do not establish long-session stability or isolate cache bytes. Journey performance is a separate measurement.

## Mountain studies

Run `./dev terrain mountains` with Vulkan. The runner writes eight 1920 × 1080 PNGs and an index.html gallery to a new `artifacts/terrain/run.*` directory. [The camera list](../tools/terrain/mountains.gd) uses seed 74 and global X/Z. The view-dependent grid samples Fold 1 directly, with denser sampling near the camera. Each row includes a reference elevation for the material, independent of the sampled mesh.

These are staged art studies. Six ground views use the catalog's trees, grasses, stones and wildflowers, with a Windhalo in selected compositions. The plateau and folds use aerial cameras to reveal the land itself. The sky, gesso texture, lighting and land shader come from the game. The renderer adjusts the fog distance, stone projection and snow bands for mountain scale. It uses scripted planting and placement for framing. Playable Highlands uses the same mountain shader with a fixed regional scale and procedural placement. The staged compositions, individual snow bands and camera settings are specific to the renders. Use `./dev terrain plates` for neutral geometry comparisons.
