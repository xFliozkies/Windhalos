# Windhalos requirements

## Play or edit from a checkout

Install the standard [Godot 4.8 stable editor](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable) for your operating system. The project uses Forward+ and needs a compatible GPU and graphics driver. Runtime assets are checked in, so playing or editing requires neither Python nor export templates. Godot publishes its [engine requirements](https://docs.godotengine.org/en/stable/about/system_requirements.html). Windhalos has yet to establish its own minimum hardware specifications.

| Platform | How to open the project | Current status |
| --- | --- | --- |
| Linux x86-64 | Run `./dev setup` and `./dev run` with Vulkan, or open the project directly in Godot. | Supported development setup with headless tests and exports in CI. |
| Windows x86-64 | Install native Godot and follow the Project Manager steps below. | Support target. Native gameplay and exports still need verification. |
| macOS | Install native Godot and follow the Project Manager steps below. | Candidate platform. Evaluate Apple Silicon first. |

In the Godot Project Manager, choose **Import**, select [`game/project.godot`](game/project.godot), and open it. Wait for the initial import to finish, then press **F5** in the editor to run the project.

## Run checks or build packages

The [development workflow](docs/DEVELOPMENT.md) uses Linux x86-64, Bash, GNU coreutils and `grep`. Graphical integration tests and capture commands use a Vulkan display. Packaging also needs GNU tar and gzip. Install the matching Godot 4.8 export template for the target platform when producing a build. The checked-in [export preset](game/export_presets.cfg) targets Linux x86-64. Windows and macOS work is tracked in the [roadmap](docs/ROADMAP.md).

## Regenerate assets

The optional asset tools use Python 3.12 with `venv` and `pip`. [`tools/requirements.txt`](tools/requirements.txt) pins FontTools, NumPy, Pillow and SciPy. Follow the [asset guide](docs/ASSETS.md) to set up the environment and regenerate assets.
