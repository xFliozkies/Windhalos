shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://sky/shelter.gdshaderinc"
varying vec3 world_position;
varying float drop_seed;

void vertex(){
	world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	drop_seed=fract(sin(float(INSTANCE_ID)*12.9898+78.233)*43758.5453);
}

void fragment(){
	float exposure=rain_exposure(world_position);
	if(exposure<=0.)discard;
	float edge=abs(UV.x*2.-1.);
	float body=1.-smoothstep(.0,1.,edge);
	float ends=smoothstep(0.,.28,UV.y)*(1.-smoothstep(.66,1.,UV.y));
	float dist=length(VERTEX);
	float distance_fade=smoothstep(.9,3.0,dist)*(1.-smoothstep(18.,32.,dist));
	float tone=mix(.62,1.15,drop_seed);
	ALBEDO=vec3(.50,.58,.66)*tone;
	EMISSION=vec3(.075,.095,.115)*tone;
	ROUGHNESS=.32;
	ALPHA=.30*tone*body*ends*distance_fade*exposure;
}

void light(){
	float scatter=.32+.68*pow(abs(dot(LIGHT,VIEW)),4.);
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*scatter/PI;
}
