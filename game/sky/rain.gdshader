shader_type spatial;
#include "res://sky/shelter.gdshaderinc"
render_mode cull_disabled, depth_draw_never;
#include "res://sky/wind.gdshaderinc"

varying float fade;
void vertex(){
	vec3 center=(VIEW_MATRIX*MODEL_MATRIX[3]).xyz;
	vec3 velocity=mat3(VIEW_MATRIX)*(BREEZE*.18-vec3(0.,1.,0.));
	vec2 axis=normalize(velocity.xy+vec2(.0001));
	vec2 side=vec2(-axis.y,axis.x);
	MODELVIEW_MATRIX=mat4(vec4(side,0.,0.),vec4(axis,0.,0.),vec4(0.,0.,1.,0.),vec4(center,1.));
	float dist=length(center);
	fade=rain_exposure(MODEL_MATRIX[3].xyz)*smoothstep(1.1,3.8,dist)*(1.-smoothstep(9.,16.,dist));
}
void fragment(){
	if(fade<=0.)discard;
	float edge=1.-smoothstep(.2,.5,abs(UV.x-.5));
	ALBEDO=vec3(.42,.49,.56);
	EMISSION=vec3(.13,.16,.19);
	ROUGHNESS=.32;
	ALPHA=.43*fade*edge*(1.-smoothstep(.16,.5,abs(UV.y-.5)));
}

void light(){
	float scatter=.32+.68*pow(abs(dot(LIGHT,VIEW)),4.);
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*scatter/PI;
}
