# Weather and wind

[Weather](../game/sky/weather.gd) uses a private generator seeded from the slot number. Each preset specifies its duration in real seconds and the IDs that can follow it. The picker filters unsuitable daytime fog from clear weather, discounts nonpreferred phases and normalizes positive weights. A forecast reads the RNG without consuming the draw. The actual roll uses the phase at expiry, so the forecast can change before then.

`choose(id, seconds)` enforces the graph. `force(id, seconds)` is for previews and debugging. A change snapshots the visible sample and blends toward a new target with smoothstep. An interrupted transition starts from the current sample. Wetness follows a separate rate limiter to keep surfaces damp after a shower. Storm frequency is flashes per minute with a randomized interval. Thunder follows the simulated distance at 343 m/s. **Settings → Reduce flashes** suppresses the light pulse. **Settings → Nature sounds** adjusts wind, water, rain, birds, thunder and mist relative to Ambience.

## Lightning

Select **Thunderstorm** in the photo weather wheel, then press **Tab** to adjust **Flashes / min**. The preset averages about three strikes a minute. Set the rate to zero to stop new strikes. **Space** freezes a bolt during a private preview. **Reduce flashes** hides the bolt, its glow and its ground light along with the sky flash. Thunder still follows the strike.

[Storm zones](../game/sky/storm_zones.gd) are 300 m in radius. The world seed sets their initial positions and the wind carries them with the clouds. Each discharge samples a zone whose center is within 1,130 m of the traveler or multiplayer host. Strikes can happen behind you. Turning, zooming or flying the photo camera never redirects one. Thunder is delayed by the distance from the traveler to the ground contact or the middle of a cloud discharge.

Half the draws strike the ground. They favor the highest of four random points and end at terrain or lake level. Another 35% arc between clouds and 10% light a cloud from within. The final 5% try to strike near the previous discharge. If that zone has moved away, a fresh ground strike takes its place. Trees and ridges can obscure bolts. Strikes never damage the traveler, plants or structures.

The main thread builds one [lightning mesh](../game/sky/lightning.gd) per discharge. A separate random stream keeps the weather forecast and world placement unchanged. [The shader](../game/sky/lightning.gdshader) reveals the leader, brightens the channel and fades it with the existing flash. Between 350 and 930 m from the camera, the bright core gradually widens and brightens. Fine forks stay softer. Low quality omits fine branches and the local ground light.

[The sky](../game/sky/heavens.gd) darkens as storm clouds gather. Each strike briefly brightens the sky and casts blue-white light across the landscape. The pulse follows the existing bolt's timing, so freezing a photo holds the light too. Internal cloud flashes give a softer pulse. **Reduce flashes** disables both effects. [Raindrops](../game/sky/rain.gdshader) also catch sunlight, moonlight and nearby lights between strikes.

## Add or tune weather

1. Duplicate a resource under [weather](../game/sky/weather/). Give it a unique ID, icon and short title. Choose positive minimum and maximum durations. The default blend lasts 22 seconds. Keep normalized coverage, density, wetness, rain and particle amounts between 0 and 1.
2. Register it in `Weather.PRESETS`. Add incoming and outgoing IDs. Keep the eight primary entries in wheel order. For an extra selectable state, update the eight-way geometry, debug range and controller wrap in [photo mode](photo-mode.md).
3. Put new interpolated properties in `weather_preset.gd` and `sample()`. Update `Climate.CHANNELS`, migration defaults and protocol version for changes to the serialized channels. Test interrupted blends, late join and save recovery.
4. Edit **Breeze** in degrees, **Gust Hz**, **Turbulence**, **Rain Speed** and **Flash Energy** in [day.tres](../game/sky/day.tres). Presets set wind speed, angular variation and gust amplitude. The preview direction control offsets Breeze. Wind drives integrated cloud drift and the `highland_wind` vector shared by foliage, pennants, water and rain. Keep the original vertex weight masks.

## Environmental events

Fireflies and Celestial Mist are enabled. The six [optional events](../game/sky/events/) start disabled. Enable a resource and set its peak hour, half-width in hours, day interval, clear-sky filter and night requirement. Golden Breeze warms leaves and light. Moonveil adds mist and flower emission. Starfall and Aurora Halo draw sky accents. Spirit Wind boosts gusts and turquoise particles. Sunshower adds light rain in sun. Low quality omits the aurora.

Duplicate an [event](../game/sky/event.gd), add it to `Heavens.events` and set its mote color and size. The optional Weather ID field names a blended scalar channel such as `celestial`. Use a new effect index for bespoke shading. Events may overlap. The last strong event supplies the display name. Listen to `event_changed` for the active live name.

## Limits

A single cached upward collision query suppresses the local rain emitter under cover. Dense canopies may also block rain. Ground splashes are shader rings on nearby terrain at High and above, without individual drop collisions. Sunshower is a visual event and does not set the main wetness target. Spirit Wind affects the local presentation, without a physics force. Existing wind, surf, rain, thunder, bird and halo recordings supply the soundscape. There are no dedicated new night, forest or magical recordings.
