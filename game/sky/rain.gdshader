shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://sky/shelter.gdshaderinc"
varying vec3 world_position;

void vertex(){
	world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	float exposure=rain_exposure(world_position);
	if(exposure<=0.)discard;
	float edge=abs(UV.x*2.-1.);
	float body=1.-smoothstep(.0,1.,edge);
	float ends=smoothstep(0.,.28,UV.y)*(1.-smoothstep(.66,1.,UV.y));
	float distance_fade=smoothstep(.8,3.,length(VERTEX));
	ALBEDO=vec3(.42,.49,.56);
	EMISSION=vec3(.13,.16,.19);
	ROUGHNESS=.32;
	ALPHA=.32*body*ends*distance_fade*exposure;
}

void light(){
	float scatter=.32+.68*pow(abs(dot(LIGHT,VIEW)),4.);
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*scatter/PI;
}
