extends RefCounted

signal minute_changed(minutes: int)
signal hour_changed(hour: int)
signal day_changed(day: int)
signal phase_changed(phase: String)
signal sunrise_started
signal sunset_started
signal night_started

const DAY := 86400.0
var profile = preload("day.tres")
var seconds: float = profile.start_hour * 3600.0
var scale: float = DAY / profile.day_seconds
var paused: bool = not profile.running

func hours() -> float:
	return fposmod(seconds, DAY) / 3600.0

func hour() -> int:
	return int(hours())

func minute() -> int:
	return int(seconds / 60) % 60

func day() -> int:
	return 1 + floori(seconds / DAY)

func phase() -> String:
	var result := "Midnight"
	for key in profile.phases:
		if profile.phases[key] <= hours() and profile.phases[key] >= profile.phases[result]:
			result = key
	return result

func tick(delta: float):
	if not paused:
		advance(delta * maxf(0, scale) / 60.0)

func set_time(h: float, minutes := 0.0):
	advance((fposmod(h + minutes / 60, 24) - hours()) * 60)

func advance(minutes: float):
	var before := seconds
	seconds = maxf(0, seconds + minutes * 60)
	if abs(seconds - round(seconds)) < .000001:
		seconds = round(seconds)
	if int(before / 60) == int(seconds / 60):
		return
	minute_changed.emit(minute())
	if seconds<before:
		if int(before/DAY)+1!=day(): day_changed.emit(day())
		if int(before/3600)!=int(seconds/3600):
			hour_changed.emit(hour())
			phase_changed.emit(phase())
		return
	if int(before / DAY) + 1 != day():
		day_changed.emit(day())
	if int(before/3600)!=int(seconds/3600): hour_changed.emit(hour())
	for key in profile.phases:
		if crossed(before, profile.phases[key]):
			phase_changed.emit(phase())
			break
	if crossed(before, profile.sunrise): sunrise_started.emit()
	if crossed(before, profile.sunset): sunset_started.emit()
	if crossed(before, profile.phases.Night): night_started.emit()

func crossed(before: float, boundary: float) -> bool:
	return floor((before - boundary * 3600) / DAY) < floor((seconds - boundary * 3600) / DAY)

func daytime() -> bool:
	return hours() >= profile.sunrise and hours() < profile.sunset

# Map the actual sunrise and sunset onto the lighting stops at 06:00 and 18:00.
func solar_phase() -> float:
	var time := fposmod(hours() - profile.sunrise, 24)
	var length: float = profile.sunset - profile.sunrise
	return fposmod(.25 + .5 * (time / length if time < length else 1 + (time - length) / (24 - length)), 1.)

func sun_direction() -> Vector3:
	var angle := TAU * (solar_phase() - .25)
	return Vector3(cos(angle), sin(angle), 0).rotated(Vector3.RIGHT, deg_to_rad(profile.tilt)).rotated(Vector3.UP, deg_to_rad(profile.azimuth))
