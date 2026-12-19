shader_type spatial;
global uniform float forest_wet;
#include "res://sky/wind.gdshaderinc"
render_mode cull_disabled, specular_disabled;
uniform vec2 origin_offset;
uniform vec4 traveler=vec4(0.,0.,0.,0.);
varying float wave;
varying float alt;
varying vec3 shade;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 root=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 away=root.xz-traveler.xz;
	float trail=(1.-smoothstep(.03,max(.05,traveler.w),length(away)))*(1.-smoothstep(.18,1.1,abs(traveler.y-p.y)));
	p.xz+=origin_offset;
	float t=AIR_TIME*1.84;
	float s=sin(p.x*.85+p.z*.44-t*1.3+1.5*sin(p.z*.66-t*.6));
	wave=.47+.29*s+.24*sin(p.x*1.8+p.z*.26-t*2.3);
	float v=UV.y;
	vec3 offset=BREEZE*.17*v*v*(wave+.17*sin(p.x*6.+t*4.+COLOR.r*5.));
	offset.xz+=away/(.05+length(away))*v*v*trail*.36;
	offset.y-=v*v*(.04*wave+.27*trail);
	float f=1.-smoothstep(29.,48.,distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD));
	// Per-instance closest footprint tangent, in world metres. Trim only tips crossing it.
	float edge=dot(root.xz+offset.xz-MODEL_MATRIX[3].xz,INSTANCE_CUSTOM.yz)+INSTANCE_CUSTOM.w;
	float clip_blade=mix(1.,smoothstep(-.08,.13,edge),step(.1,length(INSTANCE_CUSTOM.yz)));
	VERTEX.y*=f*clip_blade;
	VERTEX+=transpose(mat3(MODEL_MATRIX))*offset*f;
	NORMAL=normalize(vec3(VERTEX.x*.43,1.,VERTEX.z*.43));
	float hue=.48+.25*sin(p.x*.45+sin(p.z*.46))+.23*sin(p.z*.88+p.x*.4);
	alt=v;
	float warmth=INSTANCE_CUSTOM.x;
	vec3 green=mix(vec3(.068,.195,.045),vec3(.35,.44,.058),hue);
	vec3 tip=mix(vec3(.4,.62,.08),vec3(.92,.85,.21),hue);
	green=mix(green,vec3(.55,.295,.04),warmth);
	tip=mix(tip,vec3(1.,.73,.22),warmth);
	shade=mix(green*.49,tip,pow(v,1.18))*(.74+COLOR.r*.48+wave*.13);
	shade=mix(shade,vec3(.93,.69,.24),COLOR.g);
}
void fragment(){
	ALBEDO=shade*(1.-forest_wet*.22);
	ROUGHNESS=1.;
	BACKLIGHT=shade*.4;
}
