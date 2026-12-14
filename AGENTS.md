# Windhalos

A procedural exploration and crafting game about flying, tending a garden and following bells across the highlands. Start with the [task index](docs/INDEX.md). Follow its row for your change.

## First run

- Use Linux x86-64, Bash, GNU coreutils and standard Godot 4.7.2 stable. Set `GODOT` to the executable if needed.
- `./dev doctor` checks tools. `./dev setup` imports [game/project.godot](game/project.godot).
- `./dev run` plays the normal slots. `./dev editor` opens the project. [main.tscn](game/main.tscn) loads [main.gd](game/main.gd).
- For manual experiments use `XDG_DATA_HOME="$(mktemp -d)" ./dev run`. For the QA jump use `./dev run -- emerald`.
- Automated checks get disposable saves. Never test with personal data. The built-in proofs can replace QA slots.

## Choose checks by risk

- Terrain, seams or placement → `./dev test world`. For changes to IDs also run `./dev test gameplay` and `./dev test integration proof`.
- Inventory or saves → `./dev test gameplay` then `./dev test integration outing`.
- Collision → `./dev test physics`. Movement, F5 or photo → `./dev test integration journey`. Touchdown → `./dev test integration landing`.
- Emerald → `./dev test biome emerald` then `./dev test integration orchid`.
- Meshes, UI or shaders → `./dev showroom` and matched `./dev capture` before and after. Inspect the images.
- `./dev test` runs all headless checks. `./dev test integration` separately needs Vulkan and a display. Use `./dev package` for export changes.

## Invariants

- First person at entry. Keep F5 on foot and aloft, flight and landing, swimming, controls, HUD, journal and photo behavior.
- Keep the Windhalos name, `user://Living/`, seed slots and prior saves. See [save compatibility](docs/SAVES.md).
- Keep landforms, seeds, random draws, 48 m boundaries, origin shifts and object identities stable. Depleting a prop must preserve the ground.
- Only attach nodes and render resources on the main thread. Preserve [worker boundaries](docs/WORLD.md).
- Protect the palette, lighting, geometry, collision, density, shadows, wind, sound and quality presets. Review [visual standards](docs/VISUALS.md) when changing appearance.
- Keep [field/proof.gd](game/field/proof.gd) in the project. The main script preloads it, including in exports.

## Files

- `res://` means [game/](game/). Keep path case, resource UIDs, import settings and the `*.bin` export filter.
- Change [editable sources](docs/ASSETS.md) first. Review and include changed runtime outputs. Launches must work with the checked-in assets.
- Keep generated editor data, credentials, saves, dependencies, logs, recordings, `artifacts/`, `builds/` and `.local/` out of commits.
- Update the task index with moves or new checks. Update guides for behavior or workflow changes and the changelog for player-facing changes.
- Keep proposed changes in [the roadmap](docs/ROADMAP.md). No project license has been approved.
