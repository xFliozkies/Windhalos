# Changelog

## Unreleased

- Waves fade as you leave the shore. Wind softens under the rainforest canopy, builds with altitude and changes pitch as you fly. Rain impacts fade as you climb away from land or water.

- All six Nature Sounds sliders now adjust their own sounds during playback. Water includes streams and surf, and Celestial Mist has its chime back.

- Restored the photo wheels and camera controls alongside F8 Sky & Weather. Photo previews stay private, tree shelter follows the photo camera, and LAN visitors see the host's weather and lightning. Mistbell orchids respond to the restored clock.

- Host-only Sky & Weather dev-tool (F8) with temporary session-only guest grants, live At Rest UI, local Photo Mode time/weather preview, Shooting Star, Lightning Strike, Meteor Shower, Aurora Veil, Firefly Drift, and physically-grounded post-rain Rainbow events.

- Tree canopies shelter the ground and water beneath them during rain and thunderstorms. Falling drops catch nearby lights.

- Rain and thunderstorm drops move more smoothly, and lake ripples spread and fade gradually.

- Dense clouds hide stars, while thin clouds catch a soft glow around the sun and moon.

- Thunderstorms bring heavier rain, branching lightning and delayed thunder.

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
