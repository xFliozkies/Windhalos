# Changelog

## Unreleased

- Rain hitting the ground or water fades as you fly higher and returns as you approach the surface.
- Global chat uses smaller text and tighter spacing. Everyone sees a gold join notice when a guest finishes loading over direct IP or an invite code. All players need the updated build.
- Waves fade out about 15 meters from shore. Wind is softer under the rainforest canopy and builds as you climb. In flight, the rush of air rises in pitch and volume with speed and eases as you slow down to land.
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
