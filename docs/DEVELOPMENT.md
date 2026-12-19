# Running, testing and packaging

Use Linux x86-64 with Bash, GNU coreutils (including `timeout` and `sha256sum`) and grep. Packaging also uses GNU tar and gzip. Install the standard [Godot 4.8 stable editor](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable). The runner checks the engine version because terrain tests depend on its noise and hash behavior. Paths may contain spaces.

```sh
./dev help
./dev doctor
./dev setup
./dev run
./dev editor
```

Run one interactive command at a time. The runner uses `GODOT` first, then the executable `.local/godot-4.8/Godot_v4.8-stable_linux.x86_64` in the checkout, then `godot` on PATH. Set `GODOT` to select a specific binary, for example `GODOT="/opt/Godot 4/godot" ./dev doctor`. Set `PYTHON` to inspect an optional asset environment. Doctor reports a missing release template without blocking play. Without a display it skips the graphics probe.

Setup imports into `game/.godot/` and can be repeated. Run it after changing imported assets. Editor imports are serialized to avoid an observed intermittent crash during a parallel cold import. The world still uses its worker pool. Normal run and editor launches pass through engine flags. For example, `./dev run --resolution 1280x720 -- emerald` uses an engine resolution flag followed by a game argument.

## Inspect geography

Run `./dev terrain inspect` to open the [geography inspector](TERRAIN.md) on the seed 74 summit. Append an exported numbered JSON path to replay a bookmark. Use `./dev terrain check` for deterministic probes and seams, `./dev terrain scan` for the ten-seed survey, and `./dev terrain travel`, `./dev terrain plates` or `./dev terrain bench` for Vulkan comparisons. Use `./dev terrain mountains` for eight staged 1080p landscapes. Use `./dev terrain play cone` to play a study with the journey controls. All eight use disposable data and individual `artifacts/terrain/run.*` folders. The inspector and staged renderer share the game’s Fold field and mountain materials. Press H in the inspector to sample the playable Highlands surface.

## Pick a suite

| Command | What runs |
| --- | --- |
| `./dev test` | All four headless groups below, including the title-screen upgrade fixture |
| `./dev test world` | Reversed elevation queries, distinct seeds, continuity, repeat placements and shared edge normals |
| `./dev test gameplay` | Shore and flight ambience, nature sound sliders, environment, pack rollback, split, merge, transfers, recipes, collision faces, density-independent interactive transforms and a synthetic old slot |
| `./dev test physics` | 4,356 swept capsule contacts over 12 stone families, three scales and multiple rates |
| `./dev test biome emerald` | Four cells generated in reverse across five densities, unique downhill channel crossing, ten-seed distribution and spring locations |
| `./dev test integration` | Separate Vulkan suite at 1280 × 720, High, fixed 30 Hz with dummy audio |

For one graphical case use `./dev test integration journey` or replace `journey` with a name below. A Linux display with Forward+ Vulkan is required. Headless rendering cannot verify MultiMesh visibility. The graphics suite does not judge the audio mix.

| Case | Coverage |
| --- | --- |
| highlands | Real title, new slot, grove continuity, two mountain captures, high-altitude flight and reload |
| journey | First person, F5 both on foot and in flight, guide, bell, swimming, launch, frozen photo, pause and canceled landing |
| safety | Interrupted and repeated actions, invalid sites, chest protection and flight input |
| proof | Supplied tools, harvest, protected cliffs, origin shift, seed isolation, reload and regrowth |
| outing | Starter tools to chest and garden, plus a new process loading a copy via Living |
| alt | The alternate outing on seed 142 beyond the starting hollow |
| orchid | Supplied tools, wild cutting, spring fill, planting, watering, advancing growth 67 s, reloading and checking dusk spread and light |
| landing | Third-person flight and touchdown after an airborne start west of Emerald |

The proofs relocate the pilot between some tasks. They test specific mechanics and cannot establish that a new player will find every resource. Read [the visual guide](VISUALS.md) for the distinct capture and benchmark runs.

Each automated engine process gets fresh XDG data. Logs and captures are under the printed `artifacts/<command>/run.*` folder. Temporary profiles are removed on exit. A missing marker, Godot error, failed assertion, nonzero status or timeout fails the runner. Inspect the named log. To increase the per-process timeout use `WINDHALOS_TIMEOUT=900 ./dev test integration` (seconds). No script needs a personal save.

## Linux export

Install the matching Linux release template via Godot’s export template manager or extract `templates/linux_release.x86_64` from the standard 4.8 template archive. Place it in the Godot data directory under `godot/export_templates/4.8.stable/` or point `GODOT_TEMPLATES` to the folder containing the file. By default the data directory is `~/.local/share` on Linux.

```sh
./dev build
./dev package
(cd builds && sha256sum -c Windhalos-Linux.tar.gz.sha256)
dest="$(mktemp -d)"
tar -xzf builds/Windhalos-Linux.tar.gz -C "$dest"
(cd "$dest/Windhalos" && sha256sum -c SHA256SUMS)
XDG_DATA_HOME="$(mktemp -d)" "$dest/Windhalos/Play.sh" --resolution 1280x720 --disable-vsync --fixed-fps 30 --audio-driver Dummy -- orchid
```

Look for the final `END` line with `failures=0` and no engine or script errors. `build` produces `builds/Windhalos.x86_64` with the resource pack embedded. `package` rebuilds and includes launch instructions, launcher, notices and internal checksums. Archive entries omit local user and group names. Use the checksum accompanying that specific build because Godot can assign a different node ID when exporting the scene. The [preset](../game/export_presets.cfg) includes raw `*.bin` files. Missing stone, traveler or font export entries fail the build. Keep local outputs out of Git.

[Linux CI](../.github/workflows/linux.yml) pins checkout and verifies both official downloads with SHA-256. It runs a cold import, headless suite, Linux export and clean-tree check. It has read-only repository permissions. It does not publish, upload packages or run GPU tests.
