# Technical decisions

- **One Godot resource root.** The editor and embedded Linux pack share `res://` paths. Preserve sidecars and raw binary inclusion. [The catalog](../game/catalog.gd) builds and caches meshes once per variation. Normal entry does not run generators.
- **Forward+ with a depth-aware lake.** The [water shader](../game/sky/water.gdshader) samples the opaque scene and reverse-Z depth and falls back to sky color beyond the screen. Keep the downhill ribbon independent. [Quality settings](../game/main.gd) trade render scale, shadows and distance while retaining native 3D scale on High.
- **Stable land and removable objects.** Collision follows nearby rock geometry regardless of render distance. Removals mask instances and bodies. The sampled terrain remains in place. Keep placement keys independent of visibility and rendered Emerald substitutions. See [world](WORLD.md) and [saves](SAVES.md).
- **Local movement and distant coverage.** Integer anchors limit local precision loss. A coarse horizon covers pending work. Workers generate data and the main thread attaches scenes. Serial editor import does not change this runtime separation.
- **Shared traveler.** Both viewpoints and the showroom use the same rig. A capsule owns movement. Sola’s profile geometry carries painted colors and joint influences. The procedural gait, two wing pivots and overlapping feather rows allow a continuous transition from folded to open.
- **One journey per seed.** Craft on a copy of the bag and commit only if the result fits. Save changes and inventory together. Keep first-edition slots separate when adopting older data.
- **Proofs in the runtime.** [main.gd](../game/main.gd) preloads [field/proof.gd](../game/field/proof.gd). Keep that link so a release can exercise real play and persistence. External scripts drive the scene with the project selected by `--path`.

## Visual references

Project research cites the [environmental effects breakdown](https://blog.playstation.com/2021/01/12/how-stunning-visual-effects-bring-ghost-of-tsushima-to-life/) for coherent gusts, the [GDC presentation overview](https://www.gdcvault.com/play/1027033/Advanced-Graphics-Summit-Procedural-Grass) for grass patches and [GPUOpen’s grass study](https://gpuopen.com/learn/mesh_shaders/mesh_shaders-procedural_grass_rendering/) for curved blades. Windhalos builds indexed ribbons with its own displacement shader. These references are background reading. [Credits](../CREDITS.md) identify the components distributed with the game.
