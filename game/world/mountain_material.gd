extends RefCounted

static func make(shell=false):
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	var flags="#define HIGHLANDS\n"
	if shell:flags+="#define SHELL\n"
	mat.shader.code=flags+preload("land.gdshader").code
	mat.set_shader_parameter("gesso",preload("../stone/gesso.png"))
	mat.set_shader_parameter("meadow_map",preload("../stone/meadow.png"))
	return mat
