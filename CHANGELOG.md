# Changelog

## Unreleased

- Press Enter for Global chat on the same LAN and world seed. Messages appear over the scenery, and typing leaves flight and world time running.
- Nearby voice connects automatically within the same seed. T controls the microphone and Y controls incoming speech. The two controls work independently, and disabling voice keeps Global chat available.
- The mic fills blue as you speak louder. The speaker turns blue when you hear another player.
- Mist thins as you climb above the lake, keeping hills and trees visible in flight.

- Updated the game engine and Linux build to Godot 4.8 stable.
- The current game starts in first person. F5 switches perspective on foot and during flight.
- Emerald Rainforest includes new trees, ground plants, downhill streams and a cultivable Mistbell Orchid.
- The source project lives under `game/`. A single `./dev` command covers import, testing, showroom, capture, profiling and Linux packaging.
- Added regression checks for region counts, spring locations, old slot upgrades, cross-process persistence and third-person landing. Developer outputs are separate from game resources.
