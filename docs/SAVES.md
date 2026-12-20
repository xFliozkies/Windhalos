# Save compatibility

[main.gd](../game/main.gd) keeps the application name **Windhalos**. On Linux the usual data root is `$XDG_DATA_HOME/godot/app_userdata/Windhalos/`, defaulting to `~/.local/share/godot/app_userdata/Windhalos/`.

Close the game before making a backup. Copy the entire Windhalos directory to a safe place. To restore, keep the current directory as a separate backup before replacing anything. For experiments use `XDG_DATA_HOME="$(mktemp -d)" ./dev run`. Never send personal save files in a report.

## Record lifecycle

New player worlds use Geology. Existing Highlands and Atlas saves keep their generator. For Atlas, `generation = 1` enables lowland relief and regional vegetation. Atlas records without this field keep generation 0 when saved again or returned to the grove. Keep the terrain generation separate from the save format version. A seed alone no longer determines which landscape to reconstruct.

- Normal play uses `user://Living/`. On startup the game copies missing root-level `options.dat` and `valley-*.dat` files there. Existing Living slots win. The old files remain separate.
- `options.dat` holds preferences, the last seed and the local player name and tag. Existing profiles get the name prompt on the next launch. Duplicate-name numbers are assigned by the session host and stay out of local saves. `valley-<seed>.dat` owns that world. The filename supplies the seed. Records use Godot Variant serialization. `enter` accepts versions 1 and 2, sets version 2 in memory and merges missing field defaults. The first-person preference resets on entry.
- Normal saves include location (global X, Z, pitch, yaw), altitude, momentum, flight, time of day, discoveries, bells, pins, active seconds, damage, scars, changed identities, sites, inventory, hotbar selection, tint, pinned recipe and tracked chest. The pack has 36 slots. A chest has 18. Water travels with each bucket.
- `save` writes a temporary slot, flushes, closes and renames it. The explicit **Return to grove** path writes the repositioned record directly before entry. Pause, leaving, timed saves and successful field actions can update disk. The bounded garden does not persist journey changes.
- Supplying game arguments after `--` selects `user://qa-II/`. Test modes start from scratch unless they request reload. Manual QA launches can overwrite one another. `./dev test` and scripted visual commands supply fresh process-specific directories.

## LAN visits

The host uses their normal seed slot and save rules. A guest starts from the host's seed, generator, Atlas generation and shared world state in memory. Guest positions and inventories are session-local. Leaving restores the guest's previous title seed without writing the visited slot.

## World transfers

A merge locks the source slot immediately before requesting commit. The host atomically replaces their save with a complete record containing the merged sites, owner-specific recovery, guest packs and the merge receipt. The guest retires the source slot after receiving the matching receipt. If the connection drops after commit was requested, reconnect to the same destination world to resolve the status. Retired slots are archived in `user://Living/` outside the playable slot list. On this device `merge-player.dat` identifies the recovery owner.

A voluntary invite handoff stages the replacement checkpoint before recording the ownership change with the signaling service. Outgoing and incoming handoff journals survive a restart. A conflicting local seed slot prevents the target from accepting. The game can resume after a confirmed handoff on the new host's device. Crash recovery from an earlier checkpoint is not provided.

## Terrain identity

Save format 2 has an optional `generator` field. New Living slots write `geology-1` on their first save. Existing `highlands-1` slots retain the Fold 1 geography, grove transition and mountain placement. The field survives ordinary saves, flight, reloading and Return to grove. A missing field in either supported save version or the explicit value `atlas` selects the original field. No old position, changed identity, garden or structure is migrated. Unknown generator identifiers stop entry before replacing the current scene.

Use a different seed to start a Geology world alongside an existing slot. Use a build that supports the slot’s generator. Some older executables ignore the generator field and could save an incorrect position. The title, bounded garden and legacy QA paths do not opt into new terrain.

## What makes a removal permanent

[Batch.add_models](../game/world/batch.gd) constructs a key from chunk center X/Z, catalog group, original variant and local X/Z rounded to millimetres. The seed is implicit in the slot. Keep that exact format, order, random sequence and Emerald substitution mapping. Both visible levels use the same transform source. A harvested instance gets zero scale and loses its solid body.

[Work.apply](../game/field/work.gd) records trees and boulders indefinitely. Other wild finds replenish after 360 active seconds. A tree’s stump and loot are committed at contact, separately from its falling visual. Constructed objects and drops use global coordinates and a per-record serial. Log and sapling stacks and planted sapling and stump sites can carry a `tree` index from the tree catalog. New stumps retain the felled tree's scale in `tree_scale`, orientation in `rot` and mesh choice in `planted`. Prior stumps default to unit scale. Untagged generic wood uses Ember maple. Legacy fig, kapok and laurel sapling IDs still select their original species. A watered cutting and a planted sapling advance on the play clock. No inventory operation should change terrain.

Newly felled logs share one pickup. Its optional `timber` array stores the five settled transforms relative to the drop, so the logs stay in place across reloads and origin shifts. A partial pickup displays only the remaining count. Older drops without `timber` keep their original single-log appearance.

## Testing

`./dev test gameplay` exercises a synthetic first-edition slot through the title and checks the disk upgrade. `./dev test integration outing` also copies a newly earned record into a fresh Living directory, starts a second process and checks seed, view, position, pack, depletion, collision, chest and garden. The visibility assertions need a real renderer. `./dev test integration proof` covers rebasing, eviction, another seed, Low reload and timed recovery. If a future change breaks old identities, provide a versioned migration and a disposable regression fixture.

The optional [environment record](environment-system.md#save-and-network) keeps the day, clock, weather blend and random state. Older slots use their saved time and start with clear weather. Photo previews never enter the slot.
