extends SceneTree

var failures = 0

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

class LoopbackVoice extends "res://sound/voice.gd":
	var host_ip = ""
	var targets = []
	func listen():
		link = PacketPeerUDP.new()
		var result = link.bind(PORT, host_ip)
		assert(result == OK)
		local_ips = PackedStringArray([host_ip])
	func private_ip(ip: String):
		return ip.begins_with("127.")
	func send_to(ip, packet):
		if ip == "255.255.255.255":
			for target in targets:
				super.send_to(target, packet)
		else:
			super.send_to(ip, packet)

class DummyUI extends Node:
	var meadow = {"visible": false}
	var state = "play"
	var previous = "title"
	var last_msg = ""
	var show_hud = true
	func say(msg, _dur = 3.0): last_msg = msg
	func page(p): state = p

class DummyField:
	func region(_x, _z): return "Sunlake Grove"
	func height(_x, _z): return 2.0
	func emerald(_x, _z, _h): return 0.0
	func path(_x, _z): return 0.0

class DummyWorld extends Node3D:
	var anchor = Vector2i.ZERO
	var elapsed = 0.
	var rings = []
	var field = DummyField.new()
	func tick(_pos, _vel): pass
	func map_x(_p): return 0.
	func map_z(_p): return 0.
	func refresh_lan_changes(_a, _b, _c, _d, _e, _f): pass

class DummyMusic extends Node:
	func shore_gain(_dt, _field, _point, _altitude): return 0.
	var played = []
	func update(_dt, _pos, _sky, _spd, _surf, _under, _em, _storm = false): pass
	func play(name, _vol = 1.0, _pitch = 1.0): played.append(name)

class DummyVoice extends Node:
	signal message_received(sender, text)
	const MAX_NAME = preload("res://sound/voice.gd").MAX_NAME
	const MAX_TEXT = 120
	var session_rate = {}
	var link = false
	var open_mic = false
	var in_session = false
	var enabled = false
	func end_session(): pass
	func remove_player(_id): pass
	func mute_mic(): pass
	func suspend(): pass

# Exercise the same photo controller and camera as the running game.
func attach_photo(main):
	main.studio = preload("res://ui/photo/photo.tscn").instantiate()
	main.world.add_child(main.studio)
	main.pilot.game = main
	main.world.add_child(main.pilot)
	main.work = preload("res://field/work.gd").new()
	main.world.add_child(main.work)
	main.work.highlight = Node3D.new()
	main.world.add_child(main.work.highlight)

func _initialize():
	_run_tests.call_deferred()

func _run_tests():
	var Main = load("res://main.gd")
	var Lan = load("res://network/lan.gd")
	var Heavens = load("res://sky/heavens.gd")
	var Life = load("res://sky/life.gd")
	var Storm = load("res://sky/storm.gd")

	check(Lan.PROTOCOL == 9, "sky controls use LAN protocol 9")

	var main = Main.new()
	var lan = main.lan
	var sky = Heavens.new()
	var life = Life.new()
	var storm = Storm.new()
	var dummy_world = DummyWorld.new()
	var dummy_ui = DummyUI.new()
	var dummy_voice = DummyVoice.new()
	var dummy_music = DummyMusic.new()

	lan.game = main
	main.sky = sky
	main.life = life
	main.storm = storm
	main.world = dummy_world
	main.ui = dummy_ui
	main.music = dummy_music
	var orig_voice = main.voice
	main.voice = dummy_voice
	main.title_after_load = false
	main.benchmark = false
	main.testing = true
	main.record = {"version": 2, "time": 0.37, "location": [0., 9., -.113, 0.], "bells": [], "pins": [], "areas": ["Sunlake Grove"], "changes": {}, "elapsed": 0.}

	root.add_child(main.cam)
	root.add_child(sky)
	root.add_child(storm)
	root.add_child(life)
	root.add_child(lan)
	root.add_child(dummy_world)
	root.add_child(dummy_ui)
	root.add_child(dummy_voice)
	root.add_child(dummy_music)

	# 1. Check required methods exist on main.gd and lan.gd
	for m in ["can_use_devtool", "is_devtool_host", "dev_set_time", "dev_step_time",
			"dev_set_time_speed", "dev_set_weather", "dev_trigger_shooting_star",
			"dev_trigger_lightning", "dev_toggle_event", "dev_reset_sky", "dev_time_text", "dev_weather_name"]:
		check(main.has_method(m), "main.gd has method " + m)
	for m in ["grant_dev_access", "revoke_all_dev_access", "guest_has_dev_access",
			"set_dev_access", "sync_sky_state", "sync_sky_event", "request_dev_action"]:
		check(lan.has_method(m), "lan.gd has method " + m)

	if failures > 0:
		print("Stopping early due to missing API methods")
		_cleanup(main, orig_voice)
		quit(failures)
		return

	# 2. Baseline invariance check
	check(sky.sky.shader != null and "uniform float aurora" in sky.sky.shader.code, "cloud.gdshader declares aurora uniform")
	check(sky.sky.shader != null and "uniform float rainbow" in sky.sky.shader.code, "cloud.gdshader declares rainbow uniform")
	var aurora_param = sky.sky.get_shader_parameter("aurora")
	check(is_equal_approx(sky.aurora, 0.0) and (aurora_param == null or is_equal_approx(float(aurora_param), 0.0)), "baseline aurora is 0.0")
	var rainbow_param = sky.sky.get_shader_parameter("rainbow")
	check(is_equal_approx(sky.get("rainbow") if sky.get("rainbow") != null else -1.0, 0.0) and (rainbow_param == null or is_equal_approx(float(rainbow_param), 0.0)), "baseline rainbow is 0.0")
	check(is_equal_approx(sky.storm, 0.0), "baseline sky.storm is 0.0")
	check(not life.meteor_shower and not life.firefly_surge, "baseline sky events are off")
	check(not life.fireflies.visible and not life.fireflies.emitting, "baseline fireflies hidden")
	check(life.meteors.is_empty(), "baseline meteors empty")
	check(main.weather == -1 and is_equal_approx(main.time_speed, 1.0), "baseline weather=-1 and time_speed=1.0")
	var base_sun_energy = sky.sun.light_energy
	var base_fog = sky.env.fog_density

	# 3. Access control: solo / host vs title / benchmark / guest
	check(main.is_devtool_host() and main.can_use_devtool(), "solo in-world has devtool access")
	main.title_after_load = true
	check(not main.is_devtool_host() and not main.can_use_devtool(), "title screen has no devtool access")
	main.title_after_load = false
	main.benchmark = true
	check(not main.is_devtool_host() and not main.can_use_devtool(), "benchmark has no devtool access")
	main.benchmark = false

	lan.visiting = true
	lan.dev_granted = false
	check(not main.is_devtool_host() and not main.can_use_devtool(), "guest has no devtool access by default")
	check(not main.dev_set_time(0.5), "guest without grant cannot call dev_set_time")
	lan.set_dev_access(true)
	check(lan.dev_granted and not main.is_devtool_host() and main.can_use_devtool(), "guest with temporary grant can use devtool")
	lan.set_dev_access(false)
	check(not lan.dev_granted and not main.can_use_devtool(), "revoked guest loses devtool access")
	lan.set_dev_access(true)
	lan.leaving = true
	lan.server_left()
	check(not lan.dev_granted, "guest grant cleared on server_left")
	lan.close()

	# 4. Solo/Host time, speed, weather, and events
	check(main.dev_set_time(0.50) and is_equal_approx(sky.phase, 0.50), "dev_set_time sets noon 0.50")
	check("12:00" in main.dev_time_text(), "dev_time_text formats noon: " + main.dev_time_text())
	check(main.dev_step_time(0.25) and is_equal_approx(sky.phase, 0.75), "dev_step_time advances phase")
	check(main.dev_step_time(0.30) and is_equal_approx(sky.phase, 0.05), "dev_step_time wraps around 1.0")
	check(main.dev_set_time_speed(0.0) and is_equal_approx(main.time_speed, 0.0), "dev_set_time_speed pause 0.0")
	check(main.dev_set_time_speed(20.0) and is_equal_approx(main.time_speed, 20.0), "dev_set_time_speed rapid 20.0")

	check(main.dev_weather_name(-1) == "Auto" and main.dev_weather_name(0) == "Clear" and main.dev_weather_name(1) == "Rain" and main.dev_weather_name(2) == "Mist" and main.dev_weather_name(3) == "Thunderstorm", "dev_weather_name maps -1..3")
	check(main.dev_set_weather(3) and main.weather == 3 and storm.active, "dev_set_weather accepts Thunderstorm (3) and activates storm.gd")
	check(not main.dev_set_weather(99) and main.weather == 3, "dev_set_weather rejects invalid weather")
	sky.phase = 0.37
	sky.rain = 1.0
	sky.mist = 0.45
	sky.storm = 1.0
	sky.refresh()
	check(sky.sun.light_energy < base_sun_energy and sky.env.fog_density > base_fog, "Thunderstorm darkens sun and thickens fog")
	check(main.dev_set_weather(0) and not storm.active, "leaving Thunderstorm clears storm.gd")
	check(main.dev_set_weather(3) and storm.active, "re-entering Thunderstorm re-activates storm.gd")

	# On-demand Lightning strike one-shot event when storm.active is false
	main.dev_set_weather(0)
	dummy_music.played.clear()
	check(not storm.active and main.dev_trigger_lightning() and storm.flash_left > 0.0 and storm.thunder_left > 0.0, "dev_trigger_lightning fires bolt, flash and delayed thunder even when storm.active is false")
	for _i in 30:
		storm.update(0.05, main, true)
	check("thunder" in dummy_music.played and is_equal_approx(storm.flash_left, 0.0) and is_equal_approx(storm.flash.light_energy, 0.0) and is_equal_approx(sky.env.background_energy_multiplier, 1.0), "one-shot lightning strike animates flash, plays thunder, and restores clean baseline")

	# Aurora toggle
	check(main.dev_toggle_event("aurora") and main.aurora_enabled and is_equal_approx(sky.aurora, 1.0), "aurora toggle on sets sky.aurora=1.0")
	check(main.dev_toggle_event("aurora") and not main.aurora_enabled and is_equal_approx(sky.aurora, 0.0), "aurora toggle off resets sky.aurora=0.0")

	# Rainbow toggle & natural post-rain / post-thunderstorm spawn rules
	check(main.has_method("try_spawn_natural_rainbow"), "main.gd has method try_spawn_natural_rainbow")
	if main.has_method("try_spawn_natural_rainbow"):
		main.dev_reset_sky()
		main.dev_set_time(0.37)
		check(main.try_spawn_natural_rainbow(false, 0.44) and main.rainbow_natural_timer >= 55.0 and main.rainbow_natural_timer <= 90.0, "post-rain roll 0.44 spawns natural rainbow (45% threshold)")
		main.rainbow_natural_timer = 0.0
		check(not main.try_spawn_natural_rainbow(false, 0.46) and is_equal_approx(main.rainbow_natural_timer, 0.0), "post-rain roll 0.46 does not spawn natural rainbow")
		check(main.try_spawn_natural_rainbow(true, 0.59) and main.rainbow_natural_timer >= 55.0 and main.rainbow_natural_timer <= 90.0, "post-thunderstorm roll 0.59 spawns natural rainbow (60% threshold)")
		main.rainbow_natural_timer = 0.0
		check(not main.try_spawn_natural_rainbow(true, 0.61) and is_equal_approx(main.rainbow_natural_timer, 0.0), "post-thunderstorm roll 0.61 does not spawn natural rainbow")
		main.dev_set_time(0.02)
		check(not main.try_spawn_natural_rainbow(false, 0.01) and not main.try_spawn_natural_rainbow(true, 0.01) and is_equal_approx(main.rainbow_natural_timer, 0.0), "natural rainbow does not spawn at night (phase 0.02)")
		main.dev_set_time(0.37)
	check(main.dev_toggle_event("rainbow") and main.get("rainbow_enabled") == true and main.dev_sky_state().get("rainbow", false), "rainbow toggle on enables rainbow and updates dev_sky_state")
	check(main.dev_toggle_event("rainbow") and main.get("rainbow_enabled") == false and not main.dev_sky_state().get("rainbow", true), "rainbow toggle off disables rainbow")

	# Shooting star & meteor shower
	check(main.dev_trigger_shooting_star() and life.meteors.size() == 1, "shooting star spawns 3D streak")
	for i in 40:
		life.update(0.1, main.cam, sky)
	check(life.meteors.is_empty(), "shooting star expires and frees cleanly")

	check(main.dev_toggle_event("meteor_shower", true) and life.meteor_shower, "meteor shower enabled")
	for i in 20:
		life.update(0.1, main.cam, sky)
	check(life.meteors.size() >= 1, "meteor shower spawns streaks over time")

	# Firefly surge & rainbow before reset
	check(main.dev_toggle_event("firefly_surge", true) and life.firefly_surge, "firefly surge enabled")
	check(main.dev_toggle_event("rainbow", true) and main.get("rainbow_enabled") == true, "rainbow enabled before reset")
	life.update(0.05, main.cam, sky)
	check(life.fireflies.visible and life.fireflies.emitting, "firefly surge shows fireflies")

	# Reset sky restores exact baseline
	check(main.dev_reset_sky(), "dev_reset_sky succeeds")
	sky.rain = 0.0
	sky.mist = 0.0
	sky.phase = 0.37
	sky.refresh()
	life.update(0.05, main.cam, sky)
	check(main.weather == -1 and is_equal_approx(main.time_speed, 1.0) and is_equal_approx(sky.storm, 0.0), "reset restores weather/speed/storm")
	check(is_equal_approx(sky.aurora, 0.0) and not main.aurora_enabled and not life.meteor_shower and not life.firefly_surge, "reset clears all events")
	check(is_equal_approx(sky.get("rainbow") if sky.get("rainbow") != null else -1.0, 0.0) and main.get("rainbow_enabled") == false and is_equal_approx(main.get("rainbow_natural_timer") if main.get("rainbow_natural_timer") != null else -1.0, 0.0), "reset clears rainbow state")
	check(not life.fireflies.visible and life.meteors.is_empty(), "reset hides fireflies and clears meteors")
	check(is_equal_approx(sky.sun.light_energy, base_sun_energy) and is_equal_approx(sky.env.fog_density, base_fog), "reset restores exact baseline lighting and fog")

	# 5. Host-authoritative guest permissions & RPC validation
	lan.hosting = true
	lan.guests = {2: true, 3: true}
	check(not lan.guest_has_dev_access(2), "connected guest 2 has no access by default")
	lan.grant_dev_access(999, true)
	check(not lan.guest_has_dev_access(999), "cannot grant access to unconnected peer")

	# Unauthorized guest action rejected
	var prev_phase = sky.phase
	check(not lan._handle_dev_action(2, "set_time", {"phase": 0.68}), "ungranted guest dev action rejected")
	check(not lan._handle_dev_action(2, "lightning_strike", {}), "ungranted guest lightning_strike rejected")
	check(not lan._handle_dev_action(2, "toggle_event", {"event": "rainbow", "enabled": true}), "ungranted guest rainbow toggle rejected")
	check(is_equal_approx(sky.phase, prev_phase), "sky.phase unchanged after rejected guest action")
	lan.request_dev_action("set_time", {"phase": 0.68})
	check(is_equal_approx(sky.phase, prev_phase), "direct request_dev_action with sender 0 rejected")

	# Granted guest action accepted and validated
	lan.grant_dev_access(2, true)
	check(lan.guest_has_dev_access(2) and not lan.guest_has_dev_access(3), "grant applies only to target peer")
	check(lan._handle_dev_action(2, "set_time", {"phase": 0.68}) and is_equal_approx(sky.phase, 0.68), "granted guest set_time accepted")
	check(not lan._handle_dev_action(2, "set_time", {"phase": NAN}), "granted guest NaN phase rejected")
	check(not lan._handle_dev_action(2, "set_weather", {"weather": 42}), "granted guest invalid weather rejected")
	check(not lan._handle_dev_action(2, "toggle_event", {"event": "invalid"}), "granted guest invalid event rejected")
	check(not lan._handle_dev_action(2, "unknown_action", {}), "granted guest unknown action rejected")
	check(lan._handle_dev_action(2, "set_weather", {"weather": 2}) and main.weather == 2, "granted guest valid weather accepted")
	check(lan._handle_dev_action(2, "toggle_event", {"event": "rainbow", "enabled": true}) and main.get("rainbow_enabled") == true, "granted guest rainbow toggle accepted")
	check(lan._handle_dev_action(2, "shooting_star", {}) and life.meteors.size() == 1, "granted guest shooting_star accepted")
	storm.clear(sky)
	check(lan._handle_dev_action(2, "lightning_strike", {}) and storm.flash_left > 0.0, "granted guest lightning_strike accepted")
	check(lan._handle_dev_action(2, "reset_sky", {}) and main.weather == -1 and not storm.active, "granted guest reset_sky accepted")

	# Disconnect & revoke cleanup
	lan.grant_dev_access(3, true)
	lan.remove_guest(2)
	check(not lan.dev_grants.has(2) and not lan.guest_has_dev_access(2), "remove_guest clears guest 2 grant")
	check(lan.guest_has_dev_access(3), "remove_guest preserves guest 3 grant")
	lan.revoke_all_dev_access()
	check(lan.dev_grants.is_empty() and not lan.guest_has_dev_access(3), "revoke_all_dev_access clears all grants")
	lan.grant_dev_access(3, true)
	lan.close()
	check(lan.dev_grants.is_empty() and not lan.dev_granted, "lan.close clears all grants")

	# 6. Guest sync_sky_state / sync_sky_event
	lan.visiting = true
	lan.sync_sky_state({"phase": 0.255, "time_speed": 6.0, "weather": 3, "rain": 1.0, "mist": 0.45, "storm": 1.0, "aurora": true, "meteor_shower": true, "firefly_surge": true, "rainbow": true})
	check(is_equal_approx(sky.phase, 0.255) and is_equal_approx(main.time_speed, 6.0) and main.weather == 3, "sync_sky_state updates guest time/speed/weather")
	check(is_equal_approx(sky.storm, 1.0) and is_equal_approx(sky.aurora, 1.0) and main.aurora_enabled and life.meteor_shower and life.firefly_surge and main.get("rainbow_enabled") == true, "sync_sky_state updates guest storm and events including rainbow")
	lan.sync_sky_event("shooting_star", {"seed": 12345})
	check(life.meteors.size() >= 1, "sync_sky_event triggers guest shooting star")
	storm.clear(sky)
	lan.sync_sky_event("lightning_strike", {"seed": 67890})
	check(storm.flash_left > 0.0 and storm.thunder_left > 0.0, "sync_sky_event triggers guest lightning strike")
	lan.close()

	# 7. Save record never contains dev_grants or dev_granted
	check(not main.record.has("dev_grants") and not main.record.has("dev_granted"), "record does not store dev_grants or dev_granted")

	# 8. Check devtool_guests and devtool state live sky ticking behavior
	dummy_ui.state = "devtool"
	main.dev_set_time(0.50)
	main.dev_set_time_speed(20.0)
	var before_tick = sky.phase
	main._process(0.05)
	check(is_equal_approx(sky.phase, before_tick + 0.05 * 20. / main.climate.clock.profile.day_seconds), "time_speed 20.0 advances sky phase faster")
	main.dev_reset_sky()

	# 9. Real Folio UI tests: pause indices, devtool navigation, controls, guest subpage, F8 hotkey
	var Folio = load("res://ui/folio.gd")
	var ui = Folio.new()
	ui.game = main
	ui.size = Vector2(1600, 900)
	main.ui = ui
	root.add_child(ui)

	# 9a. Pause menu index invariant for solo/host
	lan.hosting = false
	lan.visiting = false
	lan.dev_granted = false
	ui.page("pause")
	check(ui.rows.size() == 9, "solo pause has 9 rows including Sky & weather")
	check(ui.rows[6] == "Host world", "solo pause preserves index 6 = Host world")
	check(ui.rows[7] == "Nearby voice", "solo pause preserves index 7 = Nearby voice")
	check(ui.rows[8] == "Sky & weather", "solo pause appends Sky & weather at index 8")

	# Pause -> Sky & weather -> Back returns to pause
	ui.index = 8
	ui.activate()
	check(ui.state == "devtool" and ui.previous == "pause", "pause row 8 opens devtool with previous=pause")
	ui.index = ui.rows.size() - 1
	ui.activate()
	check(ui.state == "pause", "Back from devtool returns to pause")

	# Pause menu for unauthorized guest hides Sky & weather
	lan.visiting = true
	lan.dev_granted = false
	ui.page("pause")
	check(ui.rows.size() == 7 and ui.rows[6] == "World merge" and not ("Sky & weather" in ui.rows), "unauthorized guest pause hides Sky & weather")

	# Pause menu for granted guest appends Sky & weather at index 6
	lan.dev_granted = true
	ui.page("pause")
	check(ui.rows.size() == 8 and ui.rows[7] == "World merge" and ui.rows[5] == "Nearby voice" and ui.rows[6] == "Sky & weather", "granted guest pause appends Sky & weather at index 6")
	ui.index = 6
	ui.activate()
	check(ui.state == "devtool", "granted guest pause row 6 opens devtool")
	lan.visiting = false
	lan.dev_granted = false

	# 9b. F8 hotkey toggle and guest blocking
	var f8 = InputEventKey.new()
	f8.keycode = KEY_F8
	f8.pressed = true
	ui.page("play")
	main._input(f8)
	check(ui.state == "devtool" and ui.previous == "play", "F8 during play opens devtool for host/solo")
	main._input(f8)
	check(ui.state == "play", "F8 during devtool returns to play")

	lan.visiting = true
	lan.dev_granted = false
	ui.message = ""
	ui.page("play")
	main._input(f8)
	check(ui.state == "play" and "Only the host" in ui.message, "F8 blocked for unauthorized visiting guest with message")
	lan.dev_granted = true
	main._input(f8)
	check(ui.state == "devtool", "F8 opens devtool for granted guest")
	main._input(f8)
	check(ui.state == "play", "F8 closes devtool for granted guest")
	lan.visiting = false
	lan.dev_granted = false

	# 9c. Devtool controls via keyboard (Right/Left/A/D/Enter/Esc)
	ui.page("play")
	ui.page("devtool")
	check(ui.rows.size() == 12 and not ("Guest access" in ui.rows), "solo devtool has 12 rows without Guest access")
	check(ui.rows[0] == "Time of day" and ui.rows[1] == "Time preset" and ui.rows[2] == "Time flow" and ui.rows[3] == "Weather", "devtool first 4 rows match spec")
	check(ui.rows[4] == "Shooting star" and ui.rows[5] == "Lightning strike" and ui.rows[6] == "Meteor shower" and ui.rows[7] == "Aurora veil" and ui.rows[8] == "Firefly drift" and ui.rows[9] == "Rainbow" and ui.rows[10] == "Reset to natural" and ui.rows[11] == "Back", "devtool remaining rows match spec")

	var key_right = InputEventKey.new()
	key_right.keycode = KEY_RIGHT
	key_right.pressed = true
	var key_left = InputEventKey.new()
	key_left.keycode = KEY_LEFT
	key_left.pressed = true
	var key_d = InputEventKey.new()
	key_d.keycode = KEY_D
	key_d.pressed = true
	var key_enter = InputEventKey.new()
	key_enter.keycode = KEY_ENTER
	key_enter.pressed = true
	var key_esc = InputEventKey.new()
	key_esc.keycode = KEY_ESCAPE
	key_esc.pressed = true

	# Time of day step
	main.dev_set_time(0.50)
	ui.index = 0
	ui.handle(key_right)
	check(is_equal_approx(sky.phase, 0.50 + 1.0 / 48.0), "Right on Time of day steps +30 min")
	ui.handle(key_left)
	check(is_equal_approx(sky.phase, 0.50), "Left on Time of day steps -30 min")

	# Time preset cycle
	ui.index = 1
	ui.handle(key_d)
	check(is_equal_approx(sky.phase, 0.68), "D on Time preset cycles Noon -> Golden")

	# Time flow cycle
	ui.index = 2
	ui.handle(key_right)
	check(is_equal_approx(main.time_speed, 6.0), "Right on Time flow cycles Normal -> Fast")

	# Weather cycle
	ui.index = 3
	ui.handle(key_right)
	check(main.weather == 0, "Right on Weather cycles Auto -> Clear")

	# Shooting star
	life.clear_meteors()
	ui.index = 4
	ui.handle(key_enter)
	check(life.meteors.size() == 1 and ui.life > 0.0, "Enter on Shooting star spawns meteor with feedback")

	# Lightning strike
	storm.clear(sky)
	ui.message = ""
	ui.index = 5
	ui.handle(key_enter)
	check(storm.flash_left > 0.0 and ui.message == "Lightning strike" and ui.life > 0.0, "Enter on Lightning strike fires bolt with feedback")

	# Event toggles
	ui.index = 6
	ui.handle(key_enter)
	check(life.meteor_shower, "Enter on Meteor shower toggles on")
	ui.index = 7
	ui.handle(key_right)
	check(main.aurora_enabled, "Right on Aurora veil toggles on")
	ui.index = 8
	ui.handle(key_enter)
	check(life.firefly_surge, "Enter on Firefly drift toggles on")
	ui.index = 9
	ui.handle(key_enter)
	check(main.get("rainbow_enabled") == true, "Enter on Rainbow toggles on")

	# Reset to natural
	ui.index = 10
	ui.handle(key_enter)
	check(main.weather == -1 and is_equal_approx(main.time_speed, 1.0) and not main.aurora_enabled and not life.meteor_shower and not life.firefly_surge and main.get("rainbow_enabled") == false and not storm.active, "Enter on Reset to natural restores defaults")

	# Mouse interaction: clicking left/right side of Weather value row
	ui.zoom = 1.0
	ui.margin = Vector2.ZERO
	var row3_y = ui.top + 3.0 * ui.gap
	var click_right = InputEventMouseButton.new()
	click_right.button_index = MOUSE_BUTTON_LEFT
	click_right.pressed = true
	click_right.position = Vector2(540, row3_y)
	ui.handle(click_right)
	check(main.weather == 0, "Mouse click right side of Weather cycles forward to Clear")
	var click_left = InputEventMouseButton.new()
	click_left.button_index = MOUSE_BUTTON_LEFT
	click_left.pressed = true
	click_left.position = Vector2(430, row3_y)
	ui.handle(click_left)
	check(main.weather == -1, "Mouse click left side of Weather cycles back to Auto")

	# 9d. Host-only Guest Access subpage
	lan.hosting = true
	lan.guests = {5: true, 2: true}
	ui.page("devtool")
	check(ui.rows.size() == 13 and ui.rows[11] == "Guest access" and ui.rows[12] == "Back", "hosting devtool includes Guest access before Back")
	check(ui.top + float(ui.rows.size() - 1) * ui.gap + 8.0 < 785.0, "hosting devtool 13 rows fit cleanly above feedback and footer at 1600x900")
	ui.index = 11
	ui.activate()
	check(ui.state == "devtool_guests", "Guest access row opens devtool_guests")
	check(ui.rows.size() == 4 and ui.rows[0] == "Guest 1" and ui.rows[1] == "Guest 2" and ui.rows[2] == "Revoke all" and ui.rows[3] == "Back", "devtool_guests lists sorted guests, Revoke all, Back")

	# Toggle Guest 1 (peer 2, sorted first)
	ui.index = 0
	ui.handle(key_enter)
	check(lan.guest_has_dev_access(2) and not lan.guest_has_dev_access(5), "toggling Guest 1 grants access to lowest peer ID 2")

	# Revoke all
	ui.index = 2
	ui.handle(key_enter)
	check(not lan.guest_has_dev_access(2) and not lan.guest_has_dev_access(5), "Revoke all clears all guest grants")

	# Live guest leave update in _process
	lan.guests.erase(5)
	ui._process(0.016)
	check(ui.rows.size() == 3 and ui.rows[0] == "Guest 1" and ui.rows[1] == "Revoke all", "devtool_guests updates live when guest leaves")

	# Empty guest state
	lan.guests.clear()
	ui._process(0.016)
	check(ui.rows.size() == 1 and ui.rows[0] == "Back", "devtool_guests shows only Back when no guests connected")

	# F8 from devtool_guests returns directly to play
	main._input(f8)
	check(ui.state == "play", "F8 from devtool_guests returns to play")

	# Esc from devtool_guests returns to devtool, and Esc from devtool returns to previous
	ui.page("pause")
	ui.page("devtool")
	ui.page("devtool_guests")
	ui.handle(key_esc)
	check(ui.state == "devtool", "Esc from devtool_guests returns to devtool")
	ui.handle(key_esc)
	check(ui.state == "pause", "Esc from devtool returns to previous (pause)")

	# 9e. Live grant/revoke refreshes already-open pause menu immediately
	lan.visiting = true
	lan.dev_granted = true
	ui.page("pause")
	ui.index = 7
	check(ui.rows.size() == 8 and ui.rows[7] == "World merge" and ui.rows[6] == "Sky & weather", "granted guest pause starts with Sky & weather at index 6")
	lan.set_dev_access(false)
	check(ui.state == "pause" and ui.rows.size() == 7 and ui.rows[6] == "World merge" and not ("Sky & weather" in ui.rows) and ui.index == 6, "live revoke removes Sky & weather from open pause menu and clamps index")
	lan.set_dev_access(true)
	check(ui.state == "pause" and ui.rows.size() == 8 and ui.rows[7] == "World merge" and ui.rows[6] == "Sky & weather" and ui.index == 6, "live grant adds Sky & weather to open pause menu and preserves index")
	lan.dev_granted = false
	ui.index = 6
	ui._process(0.016)
	check(ui.state == "pause" and ui.rows.size() == 7 and ui.rows[6] == "World merge" and not ("Sky & weather" in ui.rows) and ui.index == 6, "pause _process keeps rows consistent if dev access changes")
	lan.visiting = false
	lan.dev_granted = false

	# 10. Periodic host sync_sky_state reconciles diverged guest phase via lan.tick(dt)
	var host_box = Node.new()
	var guest_box = Node.new()
	root.add_child(host_box)
	root.add_child(guest_box)
	var host_mp = SceneMultiplayer.new()
	var guest_mp = SceneMultiplayer.new()
	set_multiplayer(host_mp, host_box.get_path())
	set_multiplayer(guest_mp, guest_box.get_path())

	var host_main = Main.new()
	var host_lan = host_main.lan
	var host_sky = Heavens.new()
	var host_life = Life.new()
	var host_storm = Storm.new()
	var host_world = DummyWorld.new()
	var host_ui = DummyUI.new()
	var host_voice = DummyVoice.new()
	var host_orig_voice = host_main.voice
	host_lan.name = "Lan"
	host_lan.game = host_main
	host_main.sky = host_sky
	host_main.life = host_life
	host_main.storm = host_storm
	host_main.world = host_world
	host_main.ui = host_ui
	host_main.voice = host_voice
	host_main.title_after_load = false
	host_main.benchmark = false
	host_main.testing = true
	host_main.record = {"version": 2, "time": 0.50, "location": [0., 9., -.113, 0.], "bells": [], "pins": [], "areas": ["Sunlake Grove"], "changes": {}, "sites": {}, "elapsed": 0.}
	host_box.add_child(host_main.cam)
	host_box.add_child(host_sky)
	host_box.add_child(host_storm)
	host_box.add_child(host_life)
	host_box.add_child(host_lan)
	host_box.add_child(host_world)
	host_box.add_child(host_ui)
	host_box.add_child(host_voice)

	var guest_main = Main.new()
	var guest_lan = guest_main.lan
	var guest_sky = Heavens.new()
	var guest_life = Life.new()
	var guest_storm = Storm.new()
	var guest_world = DummyWorld.new()
	var guest_ui = DummyUI.new()
	var guest_voice = DummyVoice.new()
	var guest_orig_voice = guest_main.voice
	guest_lan.name = "Lan"
	guest_lan.game = guest_main
	guest_main.sky = guest_sky
	guest_main.life = guest_life
	guest_main.storm = guest_storm
	guest_main.world = guest_world
	guest_main.ui = guest_ui
	guest_main.voice = guest_voice
	guest_main.title_after_load = false
	guest_main.benchmark = false
	guest_main.testing = true
	guest_main.record = {"version": 2, "time": 0.50, "location": [0., 9., -.113, 0.], "bells": [], "pins": [], "areas": ["Sunlake Grove"], "changes": {}, "sites": {}, "elapsed": 0.}
	guest_box.add_child(guest_main.cam)
	guest_box.add_child(guest_sky)
	guest_box.add_child(guest_storm)
	guest_box.add_child(guest_life)
	guest_box.add_child(guest_lan)
	guest_box.add_child(guest_world)
	guest_box.add_child(guest_ui)
	guest_box.add_child(guest_voice)
	attach_photo(host_main)
	attach_photo(guest_main)

	var srv = ENetMultiplayerPeer.new()
	var cli = ENetMultiplayerPeer.new()
	var port = 27484
	var srv_err = srv.create_server(port, 2, 2)
	var cli_err = cli.create_client("127.0.0.1", port, 2) if srv_err == OK else ERR_CANT_CONNECT
	if srv_err == OK and cli_err == OK:
		host_mp.multiplayer_peer = srv
		guest_mp.multiplayer_peer = cli
		host_lan.hosting = true
		guest_lan.visiting = true
		var connected = false
		for _i in 80:
			host_mp.poll()
			guest_mp.poll()
			if host_mp.get_peers().size() > 0 and guest_mp.get_peers().size() > 0:
				connected = true
				break
			OS.delay_msec(10)
		check(connected, "loopback host and guest ENet peers connected")
		if connected:
			var gid = host_mp.get_peers()[0]
			host_lan.guests[gid] = true
			host_lan.last_world = host_lan.shared_world().duplicate(true)
			host_ui.state = "pause"
			host_main.climate.clock.set_time(12.)
			host_main.time_speed = 20.0
			guest_ui.state = "devtool"
			guest_sky.phase = 0.62
			guest_main.time_speed = 20.0
			host_lan.check_in = 0.0
			host_lan.send_in = 1.0
			host_lan.next_ping = Time.get_ticks_msec() + 60000
			host_lan.tick(0.05)
			for _i in 30:
				host_mp.poll()
				guest_mp.poll()
				if is_equal_approx(guest_sky.phase, 0.50):
					break
				OS.delay_msec(10)
			check(is_equal_approx(guest_sky.phase, 0.50) and not guest_main.lan_clock_running, "host periodic tick reconciles diverged guest phase while host is paused")

			# Guest in photo mode with local T/V preview is not clobbered by periodic sync,
			# host local photo preview never leaks to guest, and host F8 weather change overrides guest preview
			host_ui.state = "play"
			host_main.dev_set_time(0.54)
			host_main.dev_set_weather(0)
			for _i in 30:
				host_mp.poll()
				guest_mp.poll()
				if is_equal_approx(guest_sky.phase, 0.54) and guest_main.weather == 0:
					break
				OS.delay_msec(10)
			guest_main.begin_photo()
			guest_main.photo_preview_phase = 0.80
			guest_sky.phase = 0.80
			var key_v_guest = InputEventKey.new()
			key_v_guest.keycode = KEY_V
			key_v_guest.pressed = true
			guest_main._input(key_v_guest) # Clear
			guest_main._input(key_v_guest) # Rain
			guest_sky.rain = 1.0
			guest_sky.mist = 0.0
			guest_sky.storm = 0.0
			host_lan.check_in = 0.0
			host_lan.tick(0.05)
			for _i in 15:
				host_mp.poll()
				guest_mp.poll()
				OS.delay_msec(10)
			check(is_equal_approx(guest_sky.phase, 0.80), "periodic sync does not clobber guest photo mode phase")
			check(guest_main.photo_preview_weather == 1 and is_equal_approx(guest_sky.rain, 1.0) and guest_main.weather == 0, "periodic sync does not clobber guest photo mode local weather preview")

			# Host local photo preview T/V never leaks to guest via periodic sync
			host_main.begin_photo()
			host_main.photo_preview_phase = 0.12
			host_sky.phase = 0.12
			host_main._input(key_v_guest) # Clear
			host_main._input(key_v_guest) # Rain
			host_main._input(key_v_guest) # Mist
			host_main._input(key_v_guest) # Storm
			host_sky.storm = 1.0
			check(is_equal_approx(host_main.dev_sky_state().phase, 0.54) and host_main.dev_sky_state().weather == 0 and is_equal_approx(host_main.dev_sky_state().storm, 0.0), "host dev_sky_state never leaks local photo T/V preview")
			var key_p_exit = InputEventKey.new()
			key_p_exit.keycode = KEY_P
			key_p_exit.pressed = true
			guest_main._input(key_p_exit)
			check(is_equal_approx(guest_sky.phase, 0.54) and guest_main.weather == 0, "guest exiting photo mode restores real shared world phase and weather immediately")
			host_lan.check_in = 0.0
			host_lan.tick(0.05)
			for _i in 20:
				host_mp.poll()
				guest_mp.poll()
				OS.delay_msec(10)
			check(is_equal_approx(guest_sky.phase, 0.54) and guest_main.weather == 0 and is_equal_approx(guest_sky.storm, 0.0), "host periodic sync while host is in photo mode does not leak host local T/V preview to guest")

			# Host F8 change while host is in photo mode updates real shared world and broadcasts to guest
			host_main.dev_set_time(0.68)
			host_main.dev_set_weather(2)
			for _i in 30:
				host_mp.poll()
				guest_mp.poll()
				if is_equal_approx(guest_sky.phase, 0.68) and guest_main.weather == 2:
					break
				OS.delay_msec(10)
			check(is_equal_approx(guest_sky.phase, 0.68) and guest_main.weather == 2, "host F8 dev_set_time/weather while in photo mode syncs to guest")
			host_main._input(key_p_exit)
			check(is_equal_approx(host_sky.phase, 0.68) and host_main.weather == 2, "host exiting photo mode keeps F8 real world changes")

			# 10b. Hosted join sky_state snapshot + host weather/event changes arrive while guest is in photo mode
			host_main.dev_set_time(0.735)
			host_main.dev_set_weather(3)
			host_main.dev_toggle_event("aurora", true)
			host_main.dev_toggle_event("meteor_shower", true)
			host_main.dev_toggle_event("firefly_surge", true)
			var join_snap = host_main.dev_sky_state()
			guest_main.dev_reset_sky()
			guest_ui.state = "loading"
			guest_main.apply_lan_sky_state(join_snap)
			check(is_equal_approx(guest_sky.phase, 0.735) and guest_main.weather == 3 and guest_main.aurora_enabled and guest_life.meteor_shower and guest_life.firefly_surge, "hosted join sky_state snapshot applies active weather/time/events immediately")

			guest_main.begin_photo()
			guest_main.photo_preview_phase = 0.80
			guest_sky.phase = 0.80
			guest_main._input(key_v_guest) # Clear preview
			guest_life.clear_meteors()
			guest_storm.clear(guest_sky)
			host_main.dev_set_weather(1)
			host_main.dev_trigger_shooting_star()
			host_main.dev_trigger_lightning()
			for _i in 30:
				host_mp.poll()
				guest_mp.poll()
				if guest_main.weather == 1 and guest_life.meteors.size() >= 1 and guest_storm.flash_left > 0.0:
					break
				OS.delay_msec(10)
			check(guest_main.weather == 1 and guest_main.photo_preview_weather == -2 and is_equal_approx(guest_sky.phase, 0.80), "host F8 weather change clears guest photo weather preview and reaches guest without clobbering guest photo phase")
			check(guest_life.meteors.size() >= 1, "host shooting star reaches guest even in photo mode")
			check(guest_storm.flash_left > 0.0, "host lightning strike reaches guest even in photo mode")
	else:
		check(false, "loopback ENet server/client setup failed")

	guest_lan.close()
	host_lan.close()
	host_mp.multiplayer_peer = null
	guest_mp.multiplayer_peer = null
	root.remove_child(guest_box)
	root.remove_child(host_box)
	guest_box.free()
	host_box.free()
	_cleanup(guest_main, guest_orig_voice)
	_cleanup(host_main, host_orig_voice)

	# 11. Photo Mode dev-tool support (F8 open/close, state preservation, HUD, V weather, guest revoke, live events)
	lan.hosting = false
	lan.visiting = false
	lan.dev_granted = false
	main.dev_reset_sky()
	attach_photo(main)
	main.begin_photo()
	main.studio.camera.start = Transform3D(Basis(), Vector3(1, 2, 3))
	main.studio.camera.orbit = true
	main.studio.camera.distance = 7.5
	main.studio.camera.values.fov = 50.0
	main.cam.fov = 50.0
	main.cam.transform = Transform3D(Basis(), Vector3(3, 4, 5))
	main.pilot.visible = false
	ui.page("photo")
	check(ui.has_method("photo_hud_text") and "F8   Sky" in ui.photo_hud_text(), "photo HUD includes F8 Sky when authorized")

	# F8 opens devtool from photo and returns to photo preserving state
	main._input(f8)
	check(ui.state == "devtool" and ui.previous == "photo", "F8 during photo opens devtool with previous=photo")
	main._input(f8)
	check(ui.state == "photo", "F8 during devtool opened from photo returns to photo")
	check(main.studio.camera.orbit and is_equal_approx(main.studio.camera.distance, 7.5) and is_equal_approx(main.studio.camera.values.fov, 50.0) and is_equal_approx(main.cam.fov, 50.0) and main.cam.position == Vector3(3, 4, 5) and not main.pilot.visible, "F8 photo roundtrip preserves camera, orbit, FOV and pilot visibility")

	# Esc from devtool opened from photo returns to photo
	main._input(f8)
	ui.handle(key_esc)
	check(ui.state == "photo", "Esc from devtool opened from photo returns to photo")

	# Photo Mode T scrubbing: smooth per-frame update + immediate sky.refresh(), strictly local
	main.studio.leave()
	main.dev_set_time(0.50)
	main.dev_set_weather(0)
	main.begin_photo()
	var sun_before_scrub = sky.sun.rotation
	main.climate_clock = 0.0
	main.photo_scrub_time(0.05)
	var phase_after_scrub = sky.phase
	check(phase_after_scrub > 0.50 and not sky.sun.rotation.is_equal_approx(sun_before_scrub), "holding T in photo mode smoothly scrubs sky.phase and refreshes sky immediately")
	check(is_equal_approx(main.dev_sky_state().phase, 0.50), "holding T in photo mode does not mutate dev_sky_state().phase")
	var key_t_up = InputEventKey.new()
	key_t_up.keycode = KEY_T
	key_t_up.pressed = false
	main._input(key_t_up)
	check(is_equal_approx(main.dev_sky_state().phase, 0.50), "releasing T in photo mode does not call dev_set_time or mutate dev_sky_state().phase")

	# Photo Mode V cycles 0..3 locally without mutating shared weather
	var key_v = InputEventKey.new()
	key_v.keycode = KEY_V
	key_v.pressed = true
	main.weather = -1
	main._input(key_v)
	check(main.photo_preview_weather == 0 and main.weather == -1 and main.dev_sky_state().weather == -1 and ui.message == "Photo: Clear", "photo V cycles local preview -> Clear without mutating world weather")
	main._input(key_v)
	check(main.photo_preview_weather == 1 and main.weather == -1 and ui.message == "Photo: Rain", "photo V cycles local preview Clear -> Rain")
	main._input(key_v)
	check(main.photo_preview_weather == 2 and main.weather == -1 and ui.message == "Photo: Mist", "photo V cycles local preview Rain -> Mist")
	main._input(key_v)
	check(main.photo_preview_weather == 3 and main.weather == -1 and storm.active and ui.message == "Photo: Thunderstorm", "photo V cycles local preview Mist -> Thunderstorm and activates storm.gd")
	main._input(key_v)
	check(main.photo_preview_weather == 0 and main.weather == -1 and not storm.active and ui.message == "Photo: Clear", "photo V wraps local preview Thunderstorm -> Clear and clears storm.gd")

	# Exiting Photo Mode restores real shared world phase and weather
	var key_p = InputEventKey.new()
	key_p.keycode = KEY_P
	key_p.pressed = true
	main._input(key_p)
	check(ui.state == "play" and main.photo_preview_phase < 0.0 and main.photo_preview_weather == -2 and is_equal_approx(sky.phase, 0.50) and main.weather == -1, "exiting photo mode restores real world phase and clears local previews")

	# Regression: Photo Mode T-scrub under Auto weather (-1) must not leak preview rain/mist/storm into dev_sky_state()
	main.dev_set_time(0.37)
	main.dev_set_weather(-1)
	var real_037 = main._world_weather_values(0.37, -1)
	sky.rain = real_037.x
	sky.mist = real_037.y
	sky.storm = real_037.z
	sky.refresh()
	main.begin_photo()
	for _i in 45:
		main.photo_scrub_time(0.05) # scrubs 0.37 -> 0.55 where Auto weather produces rain (smoothstep > 0.3)
	for _i in 40:
		main._process(0.05) # advances climate_clock so local sky.rain rises from preview phase
	var leaked_state = main.dev_sky_state()
	check(sky.rain > 0.25, "photo T-scrub under Auto weather raises local sky.rain for preview")
	check(is_equal_approx(leaked_state.phase, 0.37) and is_equal_approx(leaked_state.rain, real_037.x) and is_equal_approx(leaked_state.mist, real_037.y) and is_equal_approx(leaked_state.storm, real_037.z), "photo T-scrub under Auto weather does not leak preview rain/mist/storm into dev_sky_state()")
	main._input(key_p)
	check(ui.state == "play" and is_equal_approx(sky.phase, 0.37) and is_equal_approx(sky.rain, real_037.x) and is_equal_approx(sky.mist, real_037.y) and is_equal_approx(sky.storm, real_037.z), "exiting photo mode after Auto T-scrub restores real-world phase and rain/mist/storm immediately")
	main.begin_photo()

	# Live events in photo mode and devtool opened from photo
	life.clear_meteors()
	check(main.dev_trigger_shooting_star() and life.meteors.size() == 1, "shooting star spawns in photo mode")
	check(main.dev_toggle_event("firefly_surge", true), "firefly surge toggles in photo mode")
	life.update(0.05, main.cam, sky)
	check(life.fireflies.visible and life.fireflies.emitting, "fireflies tick live in photo mode")
	main.dev_reset_sky()

	# Unauthorized guest in photo mode: HUD omits F8 Sky, F8 blocked, V still works locally!
	lan.visiting = true
	lan.dev_granted = false
	check(ui.has_method("photo_hud_text") and not ("F8   Sky" in ui.photo_hud_text()), "photo HUD omits F8 Sky for unauthorized guest")
	ui.message = ""
	main._input(f8)
	check(ui.state == "photo" and "Only the host" in ui.message, "F8 in photo blocked for unauthorized guest")
	ui.message = ""
	main.weather = 1
	main.photo_preview_weather = -2
	main._input(key_v)
	check(main.weather == 1 and main.photo_preview_weather == 0 and ui.message == "Photo: Clear", "V in photo works locally for unauthorized guest without mutating world weather")

	# Granted guest in photo mode: F8 opens devtool, live revoke returns to photo
	lan.dev_granted = true
	main._input(f8)
	check(ui.state == "devtool" and ui.previous == "photo", "granted guest opens devtool from photo")
	lan.set_dev_access(false)
	check(ui.state == "photo", "revoking granted guest in devtool opened from photo returns to photo")
	lan.visiting = false
	lan.dev_granted = false

	# 12. Same-seed LAN peer UDP sky_state / sky_event sync via voice.gd
	var peer_a = LoopbackVoice.new()
	var peer_b = LoopbackVoice.new()
	var peer_c = LoopbackVoice.new()
	peer_a.host_ip = "127.0.0.11"
	peer_b.host_ip = "127.0.0.12"
	peer_c.host_ip = "127.0.0.13"
	peer_a.targets = [peer_b.host_ip, peer_c.host_ip]
	peer_b.targets = [peer_a.host_ip, peer_c.host_ip]
	peer_c.targets = [peer_a.host_ip, peer_b.host_ip]
	root.add_child(peer_a)
	root.add_child(peer_b)
	root.add_child(peer_c)
	peer_a.listen()
	peer_b.listen()
	peer_c.listen()

	var b_states = []
	var b_events = []
	var c_states = []
	var joined_ips = []
	peer_a.peer_joined.connect(func(ip):
		joined_ips.append(ip)
		peer_a.send_sky_state(74, {"phase": 0.68, "time_speed": 6.0, "weather": 3, "rain": 1.0, "mist": 0.45, "storm": 1.0, "aurora": true, "meteor_shower": true, "firefly_surge": false, "clock_running": true}, ip))
	peer_b.sky_state_received.connect(func(st): b_states.append(st))
	peer_b.sky_event_received.connect(func(ev, pl): b_events.append([ev, pl]))
	peer_c.sky_state_received.connect(func(st): c_states.append(st))

	# Discover peers on seed 74 (A & B) vs seed 75 (C)
	for _i in 10:
		peer_a.tick(74, Vector3.ZERO)
		peer_b.tick(74, Vector3.ZERO)
		peer_c.tick(75, Vector3.ZERO)
		OS.delay_msec(15)
	check(peer_b.host_ip in joined_ips and b_states.size() >= 1 and b_states[-1].weather == 3 and b_states[-1].aurora and b_states[-1].meteor_shower, "voice.gd peer_joined pushes active sky_state to newly joined same-seed peer")
	check(c_states.is_empty(), "different-seed LAN peer does not receive sky_state")

	# Subsequent sky_state & sky_event broadcasts
	b_states.clear()
	b_events.clear()
	peer_a.send_sky_state(74, {"phase": 0.255, "time_speed": 1.0, "weather": 1, "rain": 0.8, "mist": 0.0, "storm": 0.0, "aurora": false, "meteor_shower": false, "firefly_surge": true, "rainbow": true, "clock_running": true})
	peer_a.send_sky_event(74, "shooting_star", {"seed": 4242})
	peer_a.send_sky_event(74, "lightning_strike", {"seed": 9876})
	for _i in 10:
		peer_b.tick(74, Vector3.ZERO)
		OS.delay_msec(10)
	check(b_states.size() == 1 and b_states[0].weather == 1 and b_states[0].firefly_surge and b_states[0].get("rainbow", false) and is_equal_approx(b_states[0].phase, 0.255), "voice.gd broadcasts sky_state changes including rainbow to same-seed peers")
	check(b_events.size() == 2 and b_events[0][0] == "shooting_star" and int(b_events[0][1].seed) == 4242, "voice.gd broadcasts sky_event shooting_star to same-seed peers")
	check(b_events.size() == 2 and b_events[1][0] == "lightning_strike" and int(b_events[1][1].seed) == 9876, "voice.gd broadcasts sky_event lightning_strike to same-seed peers")

	# Strict validation: malformed packets rejected
	b_states.clear()
	b_events.clear()
	var bad_state = PackedByteArray()
	bad_state.resize(30)
	bad_state.encode_u32(0, peer_a.SKY_STATE)
	bad_state.encode_u32(4, 74)
	bad_state.encode_float(8, NAN)
	bad_state.encode_s8(28, 1)
	peer_b.receive(peer_a.host_ip, bad_state, 74, Vector3.ZERO, Time.get_ticks_msec())
	var bad_weather = PackedByteArray()
	bad_weather.resize(30)
	bad_weather.encode_u32(0, peer_a.SKY_STATE)
	bad_weather.encode_u32(4, 74)
	bad_weather.encode_float(8, 0.5)
	bad_weather.encode_s8(28, 99)
	peer_b.receive(peer_a.host_ip, bad_weather, 74, Vector3.ZERO, Time.get_ticks_msec())
	var bad_event = PackedByteArray()
	bad_event.resize(13)
	bad_event.encode_u32(0, peer_a.SKY_EVENT)
	bad_event.encode_u32(4, 74)
	bad_event[8] = 9
	peer_b.receive(peer_a.host_ip, bad_event, 74, Vector3.ZERO, Time.get_ticks_msec())
	check(b_states.is_empty() and b_events.is_empty(), "voice.gd strictly rejects malformed UDP sky packets")

	# Hosted session strictly ignores UDP sky_state and sky_event
	peer_b.in_session = true
	var good_state = peer_a._encode_sky_state(74, {"phase": 0.5, "time_speed": 1.0, "weather": 2, "rain": 0.0, "mist": 1.0, "storm": 0.0, "aurora": false, "meteor_shower": false, "firefly_surge": false, "clock_running": true})
	var good_event = PackedByteArray()
	good_event.resize(13)
	good_event.encode_u32(0, peer_a.SKY_EVENT)
	good_event.encode_u32(4, 74)
	good_event[8] = 1
	good_event.encode_u32(9, 777)
	peer_b.receive(peer_a.host_ip, good_state, 74, Vector3.ZERO, Time.get_ticks_msec())
	peer_b.receive(peer_a.host_ip, good_event, 74, Vector3.ZERO, Time.get_ticks_msec())
	check(b_states.is_empty() and b_events.is_empty(), "voice.gd strictly ignores UDP sky packets when in_session is true")
	peer_b.in_session = false

	for p in [peer_a, peer_b, peer_c]:
		p.leave()
		root.remove_child(p)
		p.free()

	lan.close()
	root.remove_child(ui)
	ui.free()
	main.ui = dummy_ui

	# 13. Spawn height, starter tools, key_label, and loading ground-snap regression checks
	check(main.key_label(KEY_F) == OS.get_keycode_string(KEY_F), "key_label returns keycode string for KEY_F")

	var spawn_main = Main.new()
	spawn_main.args = PackedStringArray(["devtool_sky_test"])
	root.add_child(spawn_main)

	# Fresh Atlas generation=1 entry (testing=true, empty save)
	var Atlas = load("res://world/atlas.gd")
	var Highlands = load("res://world/highlands.gd")
	check(spawn_main.world != null and spawn_main.work != null and spawn_main.pilot != null, "fresh enter() initializes world, work, and pilot")
	check(spawn_main.world.field.get_script() == Atlas and spawn_main.world.field.generation == 1, "fresh testing enter() uses Atlas generation 1")
	check(spawn_main.pilot.position.y >= spawn_main.world.field.height(0., 9.) + 0.12 - 0.001, "Atlas gen=1 spawn height >= terrain + 0.12")
	check(spawn_main.work.pack.count("axe") == 1 and spawn_main.work.pack.count("hammer") == 1, "fresh world entry grants starter axe and hammer")

	var geology_save = "user://qa-II/valley-999991.dat"
	if FileAccess.file_exists(geology_save):
		DirAccess.remove_absolute(geology_save)
	spawn_main.testing = false
	spawn_main.enter(999991)
	spawn_main.testing = true
	check(spawn_main.world.field.get_script() == preload("res://world/geology.gd"), "fresh non-testing enter() uses Geology")
	check(spawn_main.pilot.position.y >= spawn_main.world.field.height(0., 9.) + 0.12 - 0.001, "Geology spawn height >= terrain + 0.12")
	check(spawn_main.work.pack.count("axe") == 1 and spawn_main.work.pack.count("hammer") == 1, "fresh Geology entry grants starter axe and hammer")

	# Atlas generation=0 entry
	var gen0_snap = {"version": 2, "generation": 0, "generator": "atlas", "time": 0.37, "location": [0., 9., -.113, 0.], "bells": [], "pins": [], "areas": ["Sunlake Grove"]}
	spawn_main.enter(74, false, false, gen0_snap)
	check(spawn_main.world.field.get_script() == Atlas and spawn_main.world.field.generation == 0, "Atlas gen=0 enter() loads generation 0")
	check(spawn_main.pilot.position.y >= spawn_main.world.field.height(0., 9.) + 0.12 - 0.001, "Atlas gen=0 spawn height >= terrain + 0.12")

	# Saved altitude below terrain is clamped up to >= terrain + 0.12
	var low_alt_snap = {"version": 2, "generation": 1, "generator": "atlas", "time": 0.37, "location": [0., 9., -.113, 0.], "altitude": -50.0, "bells": [], "pins": [], "areas": ["Sunlake Grove"]}
	spawn_main.enter(74, false, false, low_alt_snap)
	check(spawn_main.pilot.position.y >= spawn_main.world.field.height(0., 9.) + 0.12 - 0.001, "saved altitude below terrain still spawns >= terrain + 0.12")

	# enter_visit() with Highlands
	var visit_snap = {"version": 2, "generator": Highlands.GENERATOR, "time": 0.37, "location": [12., -18., -.113, 0.], "bells": [], "pins": [], "areas": ["Sunlake Grove"]}
	check(spawn_main.enter_visit(74, visit_snap), "enter_visit() succeeds for Highlands snapshot")
	check(spawn_main.pilot.position.y >= spawn_main.world.field.height(12., -18.) + 0.12 - 0.001, "enter_visit() spawn height >= terrain + 0.12")

	# home() resets player above terrain at [0, 9]
	spawn_main.pilot.position = Vector3(100., -20., 100.)
	spawn_main.home()
	check(spawn_main.pilot.position.y >= spawn_main.world.field.height(0., 9.) + 0.12 - 0.001, "home() spawns player >= terrain + 0.12")

	# Loading -> play ground-snap when pilot is >5m below ground surface
	var ground_body = StaticBody3D.new()
	ground_body.collision_layer = 1
	var ground_shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(10.0, 1.0, 10.0)
	ground_shape.shape = box
	ground_body.add_child(ground_shape)
	ground_body.position = Vector3(0.0, 10.0, 0.0)
	spawn_main.add_child(ground_body)
	await physics_frame
	await physics_frame
	spawn_main.benchmark = true
	spawn_main.ui.state = "loading"
	spawn_main.frames = 6
	spawn_main.title_after_load = false
	spawn_main.glide = false
	spawn_main.pilot.position = Vector3(0.0, 2.0, 0.0)
	spawn_main._process(0.016)
	check(spawn_main.ui.state == "play" and is_equal_approx(spawn_main.pilot.position.y, 10.548), "loading ground-snap lifts pilot from >5m below surface onto hit.position.y + 0.048")

	for p in spawn_main.find_children("*", "AudioStreamPlayer", true, false):
		p.stop()
	await spawn_main.shutdown()
	root.remove_child(spawn_main)
	spawn_main.free()

	print("TOTAL FAILURES: ", failures)
	_cleanup(main, orig_voice)
	quit(failures)
	return

func _cleanup(main, orig_voice):
	if is_instance_valid(main.pilot):
		if main.pilot.model:
			if main.pilot.model.rig: main.pilot.model.rig.free()
			if main.pilot.model.hand: main.pilot.model.hand.free()
			main.pilot.model.free()
		main.pilot.free()
	if main.cam and is_instance_valid(main.cam):
		if main.cam.get_parent(): main.cam.get_parent().remove_child(main.cam)
		main.cam.free()
	if orig_voice:
		if orig_voice.mic: orig_voice.mic.free()
		orig_voice.free()
	main.free()

