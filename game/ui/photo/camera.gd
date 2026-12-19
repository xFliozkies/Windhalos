extends RefCounted

# label, minimum, maximum, step, default
const OPTIONS := {
	"fov":["Field of view",15,100,1,65],
	"roll":["Roll",-180,180,1,0],
	"speed":["Move speed",1,25,.5,7],
	"look":["Sensitivity",.1,3,.1,1],
	"collision":["Collision",0,1,1,0],
	"blur":["Depth of field",0,1,.01,0],
	"auto":["Autofocus",0,1,1,1],
	"focus":["Focus distance",.4,150,.2,5],
	"exposure":["Exposure",.25,2,.05,1],
	"glow":["Bloom",0,1.5,.05,.38],
	"contrast":["Contrast",.5,1.5,.02,1.04],
	"saturation":["Saturation",0,2,.02,1.19],
	"brightness":["Brightness",.5,1.5,.02,1],
	"vignette":["Vignette",0,1,.05,0],
	"bars":["Letterbox",0,.22,.01,0],
}
var game
var cam: Camera3D
var start := Transform3D.IDENTITY
var previous := {}
var values := {}
var velocity := Vector3.ZERO
var orbit := false
var distance := 4.
var focus := 5.
var target := Vector3.ZERO
var lens := CameraAttributesPractical.new()

func enter(owner_game):
	game = owner_game
	cam = game.cam
	start = cam.transform
	previous = {"fov":cam.fov,"attributes":cam.attributes,"traveler":game.pilot.visible,
		"highlight":game.work.highlight.visible,"preview":game.work.preview and game.work.preview.visible,
		"hud":game.ui.show_hud,"mouse":Input.mouse_mode,"from_pause":game.ui.state=="pause","env":game.sky.env,"camera_env":cam.environment}
	game.sky.env = game.sky.env.duplicate()
	cam.environment = game.sky.env
	cam.attributes = lens
	game.pilot.model.first = false
	game.pilot.model.animate(0.,0.)
	game.work.highlight.hide()
	if game.work.preview: game.work.preview.hide()
	reset()

func reset():
	for key in OPTIONS: values[key] = float(OPTIONS[key][4])
	velocity = Vector3.ZERO
	orbit = game.pilot.first
	distance = game.pilot.distance
	target = game.pilot.position+Vector3.UP
	cam.transform = start
	game.pilot.visible = previous.traveler

func leave():
	cam.transform = start
	cam.fov = previous.fov
	cam.attributes = previous.attributes
	cam.environment = previous.camera_env
	game.sky.env = previous.env
	game.pilot.visible = previous.traveler
	game.pilot.model.first = game.pilot.first
	game.pilot.model.animate(0.,0.)
	game.work.highlight.visible = previous.highlight
	if game.work.preview: game.work.preview.visible = previous.preview
	game.ui.page("play")
	game.ui.show_hud = previous.hud
	if previous.mouse != Input.MOUSE_MODE_VISIBLE or game.testing or not previous.from_pause:
		Input.mouse_mode = previous.mouse
	previous.clear()

func rotate(delta: Vector2):
	var sense: float = game.prefs.sense*.00022*values.look
	cam.rotation.y -= delta.x*sense
	cam.rotation.x = clampf(cam.rotation.x-delta.y*sense*(-1 if game.prefs.invert else 1),-1.55,1.55)

func update(dt: float, enabled: bool):
	var direction := Vector3.ZERO
	var speed: float = values.speed
	if enabled:
		direction = Vector3(game.key(KEY_D)-game.key(KEY_A),game.key(KEY_E)-game.key(KEY_Q),game.key(KEY_S)-game.key(KEY_W))
		speed *= 3. if Input.is_key_pressed(KEY_SHIFT) else (.25 if Input.is_key_pressed(KEY_CTRL) else 1.)
	velocity = velocity.lerp(direction.limit_length()*speed,1.-exp(-dt*12.)) if enabled else Vector3.ZERO
	cam.rotation.z = deg_to_rad(values.roll)
	cam.fov = values.fov
	var origin := cam.position
	var destination := origin + (cam.basis.x*velocity.x+Vector3.UP*velocity.y+cam.basis.z*velocity.z)*dt
	if orbit:
		distance = clampf(distance+dt*velocity.z,.35,29.)
		cam.rotation.y -= velocity.x*dt*.21
		target.y = clampf(target.y+velocity.y*dt,game.pilot.position.y-2.,game.pilot.position.y+5.)
		origin = target
		destination = target+cam.basis.z*distance
	if values.collision and not origin.is_equal_approx(destination):
		var hit = game.pilot.ray(origin,destination)
		if hit: destination = hit.position+hit.normal*.13
	cam.position = start.origin+(destination-start.origin).limit_length(33.)

func grade(dt: float):
	var env = game.sky.env
	env.glow_intensity = values.glow
	env.adjustment_saturation = values.saturation
	env.adjustment_contrast = values.contrast
	env.adjustment_brightness = values.brightness
	lens.exposure_multiplier = values.exposure
	lens.dof_blur_far_enabled = values.blur > 0
	lens.dof_blur_near_enabled = values.blur > 0
	if values.blur <= 0: return
	lens.dof_blur_amount = values.blur
	var desired: float = values.focus
	if values.auto:
		var hit = game.pilot.ray(cam.position,cam.position-cam.basis.z*150)
		desired = cam.position.distance_to(hit.position) if hit else 150.
	focus = lerpf(focus,desired,1.-exp(-dt*12.))
	lens.dof_blur_far_distance = focus+.4
	lens.dof_blur_near_distance = maxf(.05,focus-.4)
