extends RefCounted

static func make(shell=false, grass_peaks=false):
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	var flags="#define HIGHLANDS\n"
	if grass_peaks and not shell:flags+="#define GEOLOGY_SKIRTS\n"
	if shell and not grass_peaks:flags+="#define SHELL\n"
	mat.shader.code=flags+preload("land.gdshader").code
	mat.set_shader_parameter("gesso",preload("../stone/gesso.png"))
	mat.set_shader_parameter("meadow_map",preload("../stone/meadow.png"))
	if grass_peaks:mat.set_shader_parameter("snow_band",Vector2(10,11))
	return mat
