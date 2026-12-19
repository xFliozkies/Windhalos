# Find a feature

Start in the repository root. [game/project.godot](../game/project.godot) sets the application name, renderer and main scene. [main.tscn](../game/main.tscn) attaches [main.gd](../game/main.gd) to a Node3D. Its `_ready()` selects the save shelf, loads preferences, creates the traveler, environment, audio and interface, then dispatches a journey or developer mode. `enter()` creates the record, terrain and field tools. `_process()` handles streaming and camera updates. `_physics_process()` drives the pilot and interactions during play.

## Task map

Run commands from the repository root. The integration, capture, benchmark and interactive showroom commands need a Vulkan display.

| Task | Start here | Follow through | Quickest useful check |
| --- | --- | --- | --- |
| Lowland harvest and cuttings | [Catalog](../game/catalog.gd) · `flower_items` | [Batch](../game/world/batch.gd) registers resources. [Pack](../game/field/pack.gd) lists blooms for shears and planters. See [sample locations](BIOMES.md). | `./dev test gameplay` |
| Fresh-world relief and flora | [Atlas](../game/world/atlas.gd) and [plants](../game/flora/plants.gd) | [Generation flag](SAVES.md), [sample locations](BIOMES.md) | `./dev test world`, `./dev test gameplay`, `./dev showroom catalog` |
| Outer lowland profiles | [Atlas](../game/world/atlas.gd) · `terrain_profile`, `region` | [Batch](../game/world/batch.gd) packs warmth and dryness in UV2 and coverage in vertex alpha for the [land shader](../game/world/land.gdshader). See [biomes](BIOMES.md). | `./dev test world` |
| Global chat | [Chat input and history](../game/ui/folio.gd) | [Enter handling](../game/main.gd), [Messages](../game/sound/voice.gd), [session RPCs](../game/network/lan.gd) | Run `./dev test integration lan`, `./dev test integration rtc` and the Nearby voice check below and look for `PASS global chat`. |
| Nearby voice | [voice.gd](../game/sound/voice.gd) | [Pause menu](../game/ui/folio.gd), [loopback test](../tests/voice.gd) | `XDG_DATA_HOME="$(mktemp -d)" "${GODOT:-godot}" --headless --path game --quit-after 300 --script "$PWD/tests/voice.gd"` and check for `PASS voice` |
| Region, elevation or spring | [atlas.gd](../game/world/atlas.gd) · `region`, `height`, `emerald`, `spring` | [Grove profile](../game/world/bench.gd), [distribution fixture](../tests/emerald/scan.gd) | `./dev test biome emerald` |
| Playable mountains and generator selection | [main.gd](../game/main.gd) · `enter`, [highlands.gd](../game/world/highlands.gd) | [Horizon](../game/world/stream.gd), [material](../game/world/mountain_material.gd), [save rules](SAVES.md) | `./dev test world`, `./dev test integration highlands` |
| Mountain renders | [Staged studies](../tools/terrain/mountains.gd) · `SHOTS`, `material`, `decorate` | [Art direction](TERRAIN.md#mountain-studies) | `./dev terrain mountains`, `./dev terrain play cone` |
| Geography inspector and landforms | [Field guide](TERRAIN.md) · [inspector](../tools/terrain/main.gd) · [Fold 1](../game/world/fold.gd) | [Measurements](../tools/terrain/measure.gd), [rings](../game/world/rings.gd), [checks](../tools/terrain/check.gd), [survey](../tools/terrain/scan.gd) | `./dev terrain check`, `./dev terrain scan`, `./dev terrain inspect`, `./dev terrain travel`, `./dev terrain plates`, `./dev terrain bench` |
| Terrain seam | [verify.gd](../game/world/verify.gd) · `_init`, 83 edge heights and normals | [batch.gd](../game/world/batch.gd) · `ground` | `./dev test world` |
| Placement, keys, changes and rebase | [batch.gd](../game/world/batch.gd) · `place`, `add_models` | [stream.gd](../game/world/stream.gd) · `plan`, `attach`, `rebase`, [proof](../game/field/proof.gd) · `durable` | `./dev test gameplay`, then `./dev test integration proof` |
| Stream seam, water and rushing sound | [rill.gd](../game/world/rill.gd) · `build` | [ribbon shader](../game/world/rill.gdshader), [lake shader](../game/sky/water.gdshader), [water_at](../game/world/stream.gd), [reverse order](../tests/emerald/check.gd) | `./dev test biome emerald` |
| Mistbell Orchid | [work.gd](../game/field/work.gd) · `apply` for cuttings, `sync` for growth and glow | [plants.gd](../game/flora/plants.gd) · `rainforest(7)`, [atlas](../game/world/atlas.gd) · `populate`, [gear](../game/field/gear.gd) · `make`, [proof](../game/field/proof.gd) · `orchid` | `./dev test integration orchid` |
| Saplings, stumps, logs and felling | [Wood geometry](../game/canopy/wood.gd), [species stacks](../game/field/pack.gd) | [Growth and harvest](../game/field/work.gd), [fall animation](../game/field/tree_fall.gd), [gear](../game/field/gear.gd) | `./dev test gameplay`, `./dev test physics` for [fall direction and contact](../tests/felling.gd), `./dev test integration outing` and `./dev test integration proof` |
| Trees, ground cover and variants | [catalog.gd](../game/catalog.gd) · `groups`, `mesh` | [trees](../game/canopy/trees.gd) · `rain_tree`, [quarry](../game/stone/quarry.gd), [grass](../game/stone/grass.gdshader), [petals](../game/flora/petals.gdshader) | `./dev showroom catalog`, then `./dev showroom emerald` |
| F5, movement and flight | [main.gd](../game/main.gd) · `enter`, `_input` → `KEY_F5` flips `pilot.first` | [pilot.gd](../game/traveler/pilot.gd) · `camera`, `flight`, `approach`, [Sola](../game/traveler/sola.gd) · `animate`, [wings](../game/traveler/wing.gd) | `./dev test integration journey` |
| Landing or physical contact | [pilot.gd](../game/traveler/pilot.gd) · `approach`, `clear_wings` | [solids](../game/world/solid.gd), [sweeps](../game/field/impacts.gd), [touchdown](../tests/landing.gd) | `./dev test physics`, then `./dev test integration landing` |
| Gathering, tools, water, planting | [work.gd](../game/field/work.gd) · `aim`, `start`, `tick`, `apply` | [gear](../game/field/gear.gd), [forage](../game/world/forage.gd) | `./dev test integration safety` |
| Recipes, pack, chests | [pack.gd](../game/field/pack.gd) · `craft`, `click` | [folio](../game/ui/folio.gd) · `pack_input`, [unit checks](../game/field/verify.gd) | `./dev test gameplay` |
| Save migration and reload | [main.gd](../game/main.gd) · `_ready`, `enter`, `save` | [restore check](../tests/restore.gd), [record format](SAVES.md) | `./dev test gameplay`, then `./dev test integration outing` |
| Invite codes, WebRTC and signaling providers | [invite.gd](../game/network/invite.gd) | [Setup and API](ONLINE.md), [Windows editor setup](SETUP-WINDOWS.md), [Worker](../services/signaling/worker.mjs) | `./dev test integration rtc` with local signaling and the native extension |
| Hosting, joining, ping and shared world updates | [lan.gd](../game/network/lan.gd) · `host`, `join`, `admit` | [main.gd](../game/main.gd) · `enter_visit`, `apply_lan_world`, [player guide](PLAY.md#play-with-friends) | `./dev test integration lan` |
| Menus, journal, photo | [folio.gd](../game/ui/folio.gd) · `page`, `activate`, `_draw` | [main.gd](../game/main.gd) · `begin_photo`, [photo controls](photo-mode.md) | `./dev capture menu`, `./dev capture` |
| Bells, guides and updrafts | [main.gd](../game/main.gd) · `ring`, `mark_trail`, `markers` | [halos](../game/shrines/halos.gd), [pilot](../game/traveler/pilot.gd) | `./dev test integration journey` |
| Clock, weather and photo previews | [Environment](environment-system.md), [weather](weather-system.md) | [Climate](../game/sky/climate.gd), [photo](../game/ui/photo/photo.gd) | `./dev test gameplay`, `./dev test integration photo`, `./dev test integration lan` |
| Moving storm zones and lightning | [Strike placement](../game/sky/storm_zones.gd), [storm bolts](../game/sky/climate_bolt.gd), [manual strikes](../game/sky/lightning.gd), [discharge shader](../game/sky/lightning.gdshader), [clouds](../game/sky/cloud.gdshader) | [Storm controls](weather-system.md#lightning), [scene lighting](../game/sky/heavens.gd), [rain](../game/sky/rain.gdshader), [network timing](../game/network/lan.gd) | `./dev test gameplay`, `./dev test integration photo`, `./dev test integration lan` |
| Lighting, presets, ambience | [heavens.gd](../game/sky/heavens.gd) · `refresh` | [life](../game/sky/life.gd), [music](../game/sound/music.gd), [main](../game/main.gd) · `apply_prefs` | `./dev capture shoot` |
| Showroom or bounded benchmark | [gallery.gd](../game/gallery.gd) · `pick`, `plates` | [garden](../game/world/garden.gd), [views](../tools/views.gd) | `./dev showroom`, `./dev benchmark garden` |
| Tooling and packaging | [Requirements](../REQUIREMENTS.md), [dev](../dev) | [suite](../tests/suite.sh), [visual commands](../tools/visual.sh), [build](../tools/build.sh), [preset](../game/export_presets.cfg), [CI](../.github/workflows/linux.yml) | `./dev doctor`, `./dev package`, [online packages](ONLINE.md#package-for-players) |

## Guides

- [Playing and finding Emerald](PLAY.md) · [Status](STATUS.md) · [Roadmap](ROADMAP.md)
- [World generation and streaming](WORLD.md) · [Biome authoring](BIOMES.md) · [Save compatibility](SAVES.md) · [Technical decisions](DECISIONS.md)
- [Assets and regeneration](ASSETS.md) · [Visual standards and benchmarks](VISUALS.md)
- [Setup, testing and packaging](DEVELOPMENT.md) · [Contributing](../CONTRIBUTING.md) · [Credits](../CREDITS.md)
