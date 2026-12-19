# Changelog

## Unreleased

- A 30-minute day brings moving sunlight, moonlight, eight weather patterns, gusts, wet surfaces, fireflies and Celestial Mist. Slots remember conditions and visitors follow their host. Multiplayer peers need matching protocol 7 builds.
- Lightning now follows wind-driven storm zones, even behind you. Distant bolts have brighter cores so you can spot ground strikes and cloud arcs across the valley. Clouds light up from within, and ground strikes sometimes return to the same hillside. Turning the camera leaves each strike in place. Reduce flashes hides the bolts and their light while keeping thunder audible.
- Raindrops catch nearby lights. Lightning briefly lights the landscape and storm clouds in blue-white, even when the bolt is out of view.
- Photo mode now previews time and weather locally. Adjust the lens and color, freeze the wind and save a clean PNG in `user://screenshots/`. Open Settings for reduced flashes and individual nature sounds.
- Fixed time and weather shortcuts, accidental microphone toggles with Ctrl+T, and errors when resetting weather or switching photo panels mid-drag. The shortcut bar shows your assigned time and weather keys.

- Felled trees creak and accelerate as they tip away from the traveler. Branches rustle and bend before the trunk lands. Five logs settle along the ground and can be collected together. Wind, tree size, slopes and obstacles affect the fall. Reduced motion turns off the shudder, bounce and camera shake.
- Newly cut stumps match the original trunk's width and orientation, including after reloading a world.

- All 17 tree varieties have distinct saplings, stumps and logs. Replanted trees keep their variety and fall like wild trees without shrinking. Logs stack by variety and all work for timber.

- Violet, coral and sun dyes now have distinct bottles and matching icons. Each harvestable plant and mushroom has its own inventory artwork.

- New worlds start with an axe in slot 1 and a hammer in slot 2.

- Fixed the neck appearing above the collar when leaning forward in first person.

- Pick lunar lanterns, silk plumes, sun spears and coral agaves. Use shears to take cuttings and grow them in planters.

- New worlds have rolling Windgrass hills, stepped Amber terraces, wind-shaped Redglass dunes and narrow Moonbloom ridges. Look for silk plumes, sun spears, coral agaves and lunar lanterns in their respective regions. Existing saves keep their terrain and plants.

- Explore four new lowland regions beyond the starting valley. Windgrass Plains, Amber Savanna, Redglass Desert and Moonbloom Reach each have a distinctive ground palette and a discovery entry in the journal.
- Host up to three guests with a reusable invite code or direct IP. The player list and remote travelers include everyone in the world.
- Press Enter for Global chat. Hosted worlds use the game connection for chat and nearby voice, including WebRTC invites. Outside a session, discovery uses the same LAN and seed. Messages appear over the scenery, and typing leaves flight and world time running.
- Nearby voice connects automatically within the same seed. T controls the microphone and Y controls incoming speech. The two controls work independently, and disabling voice keeps Global chat available.
- The mic fills blue as you speak louder. The speaker turns blue when you hear another player.
- Mist thins as you climb above the lake, keeping hills and trees visible in flight.

- Host a world by invite code in an online-enabled release, with the service URL and WebRTC extension bundled for players. WebRTC can connect directly or use a configured TURN relay. Direct IP play remains available.

- Host a world for one friend over a local network or a direct internet connection. Join by IPv4 or IPv6, see connection ping in the HUD, and hold Tab to see both players.

- New seed slots open in Sunlake Grove and lead into long plains, branching ridges, volcanic cones, mesas and high mountain shelves. Older journeys keep their original geography.
- On new terrain, distant ranges are visible in clear weather and the flight limit follows the ground. Mountain meadows, groves, rock and snow now extend above the old lowland cutoffs.

- Updated the game engine and Linux build to Godot 4.8 stable.
- The current game starts in first person. F5 switches perspective on foot and during flight.
- Emerald Rainforest includes new trees, ground plants, downhill streams and a cultivable Mistbell Orchid.
- The source project lives under `game/`. A single `./dev` command covers import, testing, showroom, capture, profiling and Linux packaging.
- Added regression checks for region counts, spring locations, old slot upgrades, cross-process persistence and third-person landing. Developer outputs are separate from game resources.
