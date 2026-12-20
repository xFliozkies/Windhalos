# Windhalos credits

The project sources contain Sola’s profile model, rig and wings, the terrain and vegetation generators, sculpted rocks, ruins, water and sky shaders, tools, interface ornaments, animation, score and synthesized waveforms. The screenshots were captured in the game.

## Meadow grass

The blade geometry, custom normals and scatter in `game/stone/meadow.bin`, the normal map in `game/stone/meadow.png` and the wind fields in `game/stone/meadow_wind.png` come from trungduyng’s [Anime Grass Tutorial, 2026 Update](https://www.youtube.com/watch?v=3F5qaLC8TRY) and [Blender demo](https://trungduyng.gumroad.com/l/animegrassv2blender). Windhalos adapts the scatter, lighting and wind for Godot.

## Third-party software and type

| Component | Use and attribution | Included terms |
| --- | --- | --- |
| [Godot Engine](https://godotengine.org/license/) 4.8 stable | Engine embedded in the Linux build. Godot Engine contributors, Juan Linietsky and Ariel Manzur. Includes FastNoise Lite and other bundled libraries. | [Engine MIT notice](licenses/Godot.txt) and [component notices](licenses/Godot-COPYRIGHT.txt) |
| [Manrope](https://github.com/google/fonts/tree/main/ofl/manrope) | Manrope Project Authors. Variable source and static UI instance at weight 560. | [SIL OFL 1.1](licenses/manrope-OFL.txt) |
| [Cinzel](https://github.com/google/fonts/tree/main/ofl/cinzel) | Cinzel Project Authors. Variable source and static title instance at weight 500. | [SIL OFL 1.1](licenses/cinzel-OFL.txt) |
| [Heroicons](https://heroicons.com/) | Tailwind Labs, Inc. Outline microphone used beside player names. | [MIT notice](licenses/heroicons-MIT.txt) |

Both static instances were made with fontTools. The fonts retain their own license. Their supplied copyright headers declare no Reserved Font Names. The original variable fonts are included with the source tools. The Linux package embeds the static faces.

Python, NumPy, SciPy, Pillow and fontTools are optional production tools. The editor and Python environment are separate from the distributed game.

No license has been selected for the Windhalos project itself. The third-party notices above apply to their respective components.
