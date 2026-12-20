# Changelog

## Unreleased

- New worlds arrange 1,024 m terrain groups from Hesiod. Open grasslands have sparse honey and crimson maples, flower patches and small rocks. Mountain slopes have green trees and understory plants.

- Global chat announces guests by name when they join. Felled trees hinge and bounce against terrain and solid obstacles. Storm lightning strikes moving cells, and mature Mistbell Orchids follow the visible time in Photo Mode.

- Shooting stars and meteor showers launched from Sky & Weather now cross the current view. Sola’s neck is hidden with her head in first person to prevent camera clipping.

- Heavy showers can leave a rainbow when the sun returns. Storms bring darker clouds and gusting rain. Reduce flashes in Settings hides lightning flashes and bolts while preserving thunder.
- Photo Mode keeps time and weather previews private. Solo players and hosts can press F8 in play to open local Sky & Weather controls.

- The play HUD shows FPS in the upper-left corner. New profiles use the updated grass shading and wind defaults.
- Removed the wind and surf loops from gameplay ambience.

- Set render distance and direct sunlight strength in Settings. The view defaults to 1.5 km, with distant haze starting at 1 km.
- Sea-level water follows submerged terrain.

- Press G in Photo Mode to adjust grass shading, patch size and wind live. Use Save to keep the settings locally.

- Curved tufts bend in the wind around the existing wildflowers. Softer patches of light continue across the grass and ground, reducing dark bands when viewed from above.

- Guests can contribute a compatible saved world after joining. Host placements win conflicts, and the requester can claim the displaced items from Merge Recovery. Invite hosts can hand the world over to a willing guest.

- Tree canopies shelter the ground and water beneath them during rain and thunderstorms. Falling drops catch nearby lights.

- Rain and thunderstorm drops move more smoothly, and lake ripples spread and fade gradually.

- Dense clouds hide stars, while thin clouds catch a soft glow around the sun and moon.

- Thunderstorms bring heavier rain, branching lightning and delayed thunder. Tap V in Photo Mode to cycle to Thunderstorm after Mist.

- Wind drives rain in longer, denser streaks that soften near the camera. Watch for tiny splashes and widening rings on the lake as the light cools.

- Tap T in Photo Mode to cycle through Morning, Afternoon, Sunset and Night.

- Host up to three guests with a reusable invite code or direct IP. The player list and remote travelers include everyone in the world.
- Press Enter for Global chat. Hosted worlds use the game connection for chat and nearby voice, including WebRTC invites. Outside a session, discovery uses the same LAN and seed. The collapsible chat has a dark left-to-right fade and displays messages as `name: message`. Typing leaves flight and world time running.
- Choose an in-game name and tag on first launch. Hosted worlds show names in the player list and above travelers, with a green microphone level beside active speakers.
- Removed the in-play shortcut strips and the seed and bell-count line from the HUD.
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
