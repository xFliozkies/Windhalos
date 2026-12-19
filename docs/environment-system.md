# World clock and light

Open `game/project.godot` in Godot 4.8 stable with Forward+. New slots start at 06:00. An hour passes every 75 real seconds. Menus suspend the solo simulation. The clock and weather have separate pause controls.

## Change the day

Open [day.tres](../game/sky/day.tres) in the Inspector. Set **Day Seconds** to the duration of a full day, **Start Hour** to the initial hour and **Running** to control automatic progression. The initial scale is 86,400 divided by Day Seconds. Existing slots keep their saved scale. **Phases** maps names to start hours. Keep Midnight at 0 and Night at 19 unless you also adjust the desired night trigger.

Edit **Sunrise**, **Sunset**, **Azimuth**, **Tilt** and **Moon Brightness** to set the orbit. The two lights point in opposite directions. Only the light above the horizon casts shadows. The sky shader and lake use the same direction. Gradient and Curve positions run from 0 to 1. Stops at 0.25 and 0.75 follow the configured sunrise and sunset. Match both ends of each resource for a seamless midnight. Inspect the grove, canopy, distant ridges and lake at all four times.

## State and ownership

[main.gd](../game/main.gd) creates a [Climate](../game/sky/climate.gd) for each slot. Its [clock](../game/sky/clock.gd) counts world seconds from day one. Read `hours()`, `minute()`, `day()`, `phase()` and `sun_direction()`. Use `set_time(18, 30)` to change that day's time, `advance(120)` to skip two hours across day boundaries, and `paused` or `scale` to control progression. A skip reports the resulting day, hour, minute and phase once. Sunrise, sunset and night signals fire once each if crossed.

[Heavens](../game/sky/heavens.gd) owns the WorldEnvironment, the sky and lake materials and both lights. The main loop passes it the live simulation or a [private photo preview](photo-mode.md). Only live event changes emit gameplay notifications. The visual clock in Heavens samples the orbit without ticking or writing a slot. Terrain workers never access the new objects. Existing quality levels control shadow distance, rain budget, sky texture sampling, reflected water rays, ground splashes and volumetric fog.

## Save and network

The outer slot version remains 2. The optional `environment` dictionary has its own version 1. It stores time, scale, pause, [weather](weather-system.md), wind and cloud phase, pending thunder and flash. Day and scheduled event identity derive from these values and the resource settings. Older slots start on day one at the saved fraction of a day. Slots keep the legacy `time` field. Changing a photo never writes either value.

Use matching protocol 7 builds. Hosts send the full state on admission. The one-second update packs the two weather samples in `Climate.CHANNELS` order. Keep the order identical on all peers. Guests extrapolate the clock and interpolate the current blend between updates. Only the host chooses the next state. Host photo previews stay private while the shared climate continues. A host menu suspends the climate, with up to one update interval of delay. Corrections under latency can still be visible.

[Storm zones](weather-system.md#lightning) follow the saved cloud drift. The optional `environment.strike_area` stores the last target and zone coordinates for nearby repeats. During a flash, `environment.bolt` holds world-space endpoints, a branch seed, the ground-contact flag and an optional internal flash flag. Earlier saves without either record retain their flash and thunder.

The host chooses each strike and sends its position and thunder delay at onset and again with movement updates while the bolt fades. Guests reconstruct the shape at their own world origin. The regular world update interval stays at one second.

## Check a change

In a debug build outside multiplayer, press **F8** in play. Changes here affect the live slot. Pick an hour, edit the day, weather or scale, or use **Fast** for a 48-second day. **Normal** restores the configured scale. **R** restores the opening snapshot. F8, Enter or Esc returns to play. The panel shows quality, blend, active event, approximate rain budget, FPS and milliseconds per frame.

On Linux run `./dev test gameplay`, `./dev test integration photo`, `./dev test integration journey` and `./dev test integration lan`. Use `./dev capture` and `./dev capture shoot` for matched views. Check [visual standards](VISUALS.md) before comparing timings. Use disposable profiles for every automated run.
