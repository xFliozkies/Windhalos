# A field guide to Windhalos

In **Settings**, adjust **Render distance** from 1.1 to 1.9 km. It defaults to 1.5 km, with clear-weather haze starting at 1 km. **Sunlight strength** adjusts direct sunlight from 0% to 150% and defaults to 100%. Both settings take effect immediately and are saved locally.

The top-left FPS counter is part of the play HUD.

On Linux x86-64 with a Vulkan display, run `./Play.sh` from the extracted package. You can verify the files first with `sha256sum -c SHA256SUMS`. If the script lost its permissions, run `chmod +x Play.sh Windhalos.x86_64`. The executable contains the game. Keep the credits and licenses with it.

Choose **Begin journey** or **Continue**. **Worlds** takes a number from 0 to 999999999. Entering the same number resumes that slot. All seeds begin in Sunlake Grove. The title looks out over seed 74.

**To explore the new terrain**, enter an unused seed. The starting hollow blends into open grassland, with Shattered Peaks, Stump Badlands, and Tibesti Massif beyond. The climb limit follows the ground, so approach steep faces along their slopes. Existing slots keep their original terrain when you reload or return to the grove.

Normal play saves under `user://Living/`, usually `~/.local/share/godot/app_userdata/Windhalos/Living/` on Linux. Back up the entire Windhalos folder with the game closed before changing builds. Pause to save. **Save & leave** returns to the title. **Return to grove** keeps your inventory and world changes. The visual benchmark is temporary.

## Sound

In **Settings**, Ambience controls environmental sounds and effects. Music controls the lyre separately. Open **Nature sounds** to adjust Wind, Rain, Water, Birds, Thunder or Celestial Mist relative to Ambience. A slider at 100% follows Ambience, so raise Ambience first if everything is quiet. Water includes waves, streams and wading. Celestial Mist controls the soft chime during that weather.

Waves fade out about 15 metres inland. Flight wind rises in pitch and volume as you speed up. Rain hitting land or water falls quiet once you fly 14 metres above the surface.

## Player names

On first launch, enter a name and a tag of one to five ASCII letters or digits. Windhalos uppercases the tag and saves both on this device. Nearby avatars and the **Tab** player list use the name. A hosted world distinguishes matching name-and-tag pairs with temporary numbers in join order, starting with 1 and 2. Names are self-chosen.

## Global chat

Press **Enter** in play to open chat above the region name. Flight, gravity and time continue while you type. Movement keys enter text until chat closes. Type up to 160 characters and press **Enter** to send. Empty messages close the box. **Esc** cancels and collapses chat. Open chat again to see recent messages. Chat clears when you leave the world. Global chat announces guests by name when they finish loading.

In a hosted world, Global reaches all connected players at any distance over the direct connection or WebRTC invite. Both players need compatible builds. Outside a hosted world, Global reaches active players on the same LAN and seed. Messages use the format `name: message`. Use a trusted network for direct IP connections and LAN discovery because those messages are unencrypted.

## Nearby voice

Press **Y** to mute or restore other players’ voices. The speaker beside the mic turns blue when you hear speech and red when muted. Your own microphone, music and game sounds are independent. You can still send and receive Global messages with either control muted.

In a hosted world, voice uses the same connection as the game. LAN discovery stops even while the host waits for a guest. For automatic discovery outside a hosted world, enter the same seed on a trusted local network. During play, Windhalos automatically finds up to eight other players over IPv4. Discovery needs local broadcasts and UDP port 49742. No address entry or host selection is needed.

Press **T** to toggle the microphone. The mic is red when muted and white when quiet. Blue rises inside the mic as your voice gets louder, even while playing alone. You can listen while muted. Voices fade with distance and stop at 30 metres, including vertical distance. Opening menus or switching windows mutes you. Press T again after returning to play.

**Esc → Nearby voice** shows the last player count and lets you disable voice for this session while keeping chat available. Outside a hosted world, discovery broadcasts the seed, even when muted. Players with voice enabled send positions directly to discovered peers. Only nearby players receive your enabled microphone audio. LAN discovery and direct IP play send unencrypted audio. WebRTC carries speech over the game connection. The host relays guest audio to nearby listeners. An outlined mic appears beside a speaking traveler’s name, and its green fill rises with their volume.

## Play with friends

1. Run the same Windhalos build on all computers. On the host, open the world, press Esc, and choose **Host world**.
2. **On the same network**, share the host’s local IP address shown on the host screen. **Over the internet with IPv4**, forward UDP port **27474** on the host’s router to the host computer and share the router’s public IPv4 address. With a reachable public IPv6 address, share that address and allow inbound UDP **27474** through the host’s firewall.
3. On the guest, choose **Join world** from the title screen, enter the address, and press Enter. The guest starts in Sunlake Grove, even if the host is elsewhere. The host can choose **Back** and **Resume** to return to play.

The ping in the top right is the connection’s round-trip latency in milliseconds. Hold **Tab** while playing to see the host and guests. The host opens the pack with **I** during multiplayer.

All four players can walk, swim, fly and take photos. The host handles gathering, crafting and building. Guests see shared changes, and their local save slots stay intact. **Stop hosting** ends the visit. **Save & leave** saves and closes the world.

If the connection fails, check that the host is still listening, the address is correct, and UDP **27474** can reach the host. If the host’s ISP uses carrier-grade NAT and there is no reachable public address, both players can use a private mesh VPN and join via the host’s VPN address.

### Join with an invite code

In an online-enabled build, choose **Host world → Host by code** from the pause menu. Share the same code with up to three friends. They paste it into **Join world** from the title screen. When a guest leaves, another can use the same code. The release operator configures the service and bundles the WebRTC extension before distributing the build.

### Contribute a world after joining

After joining as a guest, open **Esc → World merge** and select your saved world for this seed. Both worlds need the same generator. Atlas worlds also need the same terrain generation. The host accepts or declines the request. On acceptance the game downloads the entire contribution before preparing the merge. The host's placements win overlaps. Your conflicting placeable items, chest contents, and the selected save's backpack go into **Merge Recovery**. Items that do not fit in your backpack stay available there. Press **I** to inspect your guest pack.

A confirmed merge retires the contributing save from the playable list. If confirmation is interrupted, rejoin the destination world to resolve the pending transfer. Recovery follows your profile on this device.

### Hand over hosting

In an invite-code session, the host can choose **Esc → Hand over & leave** and pick a connected guest. That guest must accept and have a free save slot for the seed. Once the guest has staged the checkpoint and the invite service confirms the switch, the former host leaves and the other guests reconnect. Anyone who misses the reconnect can enter the original code while its redirect is active or get the new host's code. The former host can join as a guest. An interrupted handoff can leave a slot locked while its result is being checked.

## Moving and looking

| What you want to do | Controls |
| --- | --- |
| Move, run, jump | WASD, Shift, Space. Steer with the mouse. |
| Fly | F launches or deploys in the air. Steer with WASD and the mouse. E climbs, Q dives and Shift speeds up. |
| Land | Press F and steer toward clear ground. F again before contact cancels. |
| Swim | Walk into deep water. Steer with WASD. F lifts off if there is room. |
| Change view | F5 switches first and third person. Minus and equals adjust chase distance. |
| Select equipment | 1–9 or wheel. Move items into the top row of the pack first. |
| Use, pick up, open or fill | Left click or E on foot. E favors a silent bell within 6 m. Use left click to gather nearby. |
| Place a planter, chest or sapling | Right click previews, R rotates, left click confirms, Esc cancels. X lifts an empty planter or chest. |
| Drop a stack or place a guide | G or B on clear dry ground. |
| Read journal or mark caches | J, then M cycles cache tracking and off. |
| Pack, pause, hide HUD, fullscreen | I, Esc, H, F11. Tab also opens the pack in solo play. |
| Toggle mouse pointer | `` ` `` unlocks or locks the mouse pointer in play and photo mode. Menus and leaving photo mode re-lock it. |
| Multiplayer player list | Hold Tab during play. |
| Remap | From pause press F2, the default key, then its replacement. Occupied bindings swap. Both Enter keys and F11 are reserved. Esc cancels and F3 restores defaults. The photo and wheel prompts follow your bindings. |

Press **P** to freeze Sola for a photograph. First person opens in orbit. Use O to switch orbit and free view, C to hide Sola and the wheel to zoom. W/S changes orbit distance. Free view uses WASD plus Q/E and stays within 33 m. Press **T** for the time dial or **V** for the weather wheel. Repeat the key to cycle presets, or hold **T** to scrub time. These [photo previews](photo-mode.md) are private. **F8** opens live Sky & Weather controls for the host or a guest with permission. Enter confirms a panel and Esc cancels it. With panels closed, Enter saves a photograph to Pictures with a user-data fallback. P or Esc returns to play.

In Photo Mode press **G** for composition guides or **Shift+G** for the Meadow panel. The camera stays still while you drag the sliders. Close the panel with **Shift+G** or **Esc** before using **T** and **V** or capturing a photo.

- Lower **Ground pattern** to soften the grass color on the terrain. Zero removes the meadow pattern from the ground. **Patch contrast** affects both blades and ground. **Patch size** changes the spacing of the color patches.
- Lower **Blade relief** for softer lighting, **Root shade** for lighter roots or **Brightness** for a darker meadow.
- **Wind strength** changes how far grass bends. **Wind shimmer** changes how the tips brighten and darken in a gust.
- Changes carry into play. **Save** keeps them on this device across sessions and worlds. **Revert** reloads the last saved settings. **Defaults** previews the original settings. Press Save afterwards to keep them.

Leafy trees shelter the ground and water below their crowns in rain and thunderstorms. Rain still falls through gaps and returns when you fell the tree.

## Your first garden

New worlds start with an axe in slot 1 and a hammer in slot 2.

1. Look down for the gold ring. Collect one branch, two flints and four clumps of shoreline reeds. Each clump gives three stems.
2. Press I. Make four bindings and shears. Use the shears on a lupine or a Mistbell Orchid for a cutting.
3. Equip the axe and strike a tree three times. Wait for each swing to finish. Collect five logs near the stump. Keep the axe selected and craft timber three times for twelve pieces. Make a bucket, planter and chest.
4. Select the bucket by the lake or stream and use it to fill four measures. Right click with the bucket to pour one away.
5. Place the planter off the path, on dry, gently sloping ground. Use the cutting on it, then use the full bucket. After 65 seconds in play, collect three blooms. An uncut bloom is a display you can retrieve. Dyes use two matching lupines, poppies or daisies and a measure of water. Use a dye to tint Sola’s trim.
6. Set down the chest and use it to store supplies. A sapling keeps its parent tree's variety and takes 220 seconds to mature. Young trees can be lifted and replanted. Mature trees take three axe strikes to fell. Logs and saplings stack by variety, and any log works for timber. Trees and freestanding boulders stay gone. Loose resources and wild plants return after 360 seconds of play. Time away costs nothing.

Stand on the side opposite where you want a tree to fall. Wind can shift the direction slightly. A slope or nearby obstacle can stop the fall early. Once the trunk settles, aim at any of the five logs to collect them together. If your pack fills up, the remaining logs stay on the ground. Pick up the sapling separately near the stump. Turn on **Reduced motion** in Settings to skip the initial shudder, bounce and camera shake.

For stone, equip the hammer. Break a freestanding boulder in three hits. Four stones make a stone planter. Cliffs and the terrain stay fixed.

**Pack shortcuts.** Click a source then a destination to move, swap or merge. Right click a source to split and a destination for one. Shift-click transfers with a chest open. Select a bucket and right click another to pour one measure, or right click the source and left click the destination for as much as fits. Tab changes panels. Arrows move, Enter selects, X splits, Shift+Enter transfers, G drops a pack stack. Press / to filter recipes and Enter to finish typing. Space crafts and P pins a recipe. Close with I or Esc.

## Finding the Mistbell Orchid

On seed 74 use J for East and North coordinates. Fly east and a little north from the grove toward East 104 North 21. Approach the fluted trees on foot. The journal changes to Emerald Rainforest around East 109 along this route. At East 135 turn toward the water on the left. Follow it upstream past the fork toward the gray boulder near East 142 North 24. The spring starts at East 144 North 24. The outlet drops north toward the lake. Look for the pale orchid beside the water. A watered mature cutting spreads and glows at dusk.

For a short visit in the packaged build, `./Play.sh -- emerald` opens a separate test journey near the spring. Normal saves stay in Living.
