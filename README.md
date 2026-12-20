![First-person view of Emerald Rainforest with fluted trunks, vines and the stream above the lake](media/emerald.webp)

# Windhalos

Take flight as Sola in the Sunken Highlands. Follow the bells across drowned valleys, collect an orchid cutting on a spring bank, or build a garden by the lake. Each seed remembers the places you change. The bells are optional.

**Playable development build.** This tree includes first-person play, third-person flight and the Emerald Rainforest. The supported development setup is Linux x86-64 with Godot 4.8 stable, Forward+ and Vulkan. Roots can overlap slopes, steep channels look angular and the camera can catch part of Sola in flight. See [current status](docs/STATUS.md).

## Play from a checkout

- **Windows** — Follow the [Windows editor setup](docs/SETUP-WINDOWS.md), then press **F5** in Godot.
- **Linux** — Follow the [Linux development workflow](docs/DEVELOPMENT.md) to import and run the checkout.

Open **Begin journey** or **Worlds**. Start with seed **74**. An unused seed gives you the new [geological terrain](docs/WORLD.md#new-journeys). Existing slots keep their original landscapes.

**Protect existing journeys.** Normal play shares `user://Living/` with earlier builds and saves automatically. Back up your Windhalos data before trying a development build. Read [save compatibility](docs/SAVES.md) before testing changes.

## Your first crossing

| Action | Default keys |
| --- | --- |
| Walk, run, look and jump | WASD, Shift, mouse and Space |
| Launch, request landing or cancel approach | F |
| Climb or dive in flight | E or Q |
| Switch perspective on foot or in flight | F5, starting in first person |
| Gather, use, fill or open | E on foot or left click |
| Pack, journal, photo, pause | I, J, P, Esc |

The [player guide](docs/PLAY.md) covers the workshop, planting and the route to the spring.

![Sola gliding over the canopy in third person](media/flight.webp)

## Work on the game

Start with the [task index](docs/INDEX.md) and [contribution guide](CONTRIBUTING.md). See [testing and Linux builds](docs/DEVELOPMENT.md) for contributor commands.

No project license has been approved. This checkout grants no general permission to redistribute Windhalos. Third-party terms and notices are listed in [credits](CREDITS.md).
