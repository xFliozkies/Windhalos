shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
global uniform float forest_wet;
#include "res://sky/wind.gdshaderinc"
#include "res://stone/meadow.gdshaderinc"
global uniform float meadow_roots;
global uniform float meadow_wind;
global uniform float meadow_glint;
uniform sampler2D wind_map : repeat_enable, filter_linear;
uniform vec2 origin_offset;
uniform vec4 traveler=vec4(0.,0.,0.,0.);
varying vec3 tuft_normal;
varying vec2 meadow_pos;
varying float wave;
varying flat float warmth;

vec3 wind_rotate(vec3 point,vec2 axis,float c,float s){
	vec3 a=vec3(axis.x,0.,axis.y);
	return point*c+cross(a,point)*s+a*dot(a,point)*(1.-c);
}

void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	vec3 root=(MODEL_MATRIX*vec4(UV2.x,-.025,UV2.y,1.)).xyz;
	vec3 blade=VERTEX-root;
	float f=1.-smoothstep(29.,48.,distance(center,CAMERA_POSITION_WORLD));
	// Two advected Geometry Nodes fields. Rotate each tuft about its own
	// root in world space, independent of the random yaw of the patch.
	vec2 direction=vec2(.153496,.988149);
	vec2 p=root.xz/3.25+mod(origin_offset/3.25,40.);
	p.y=-p.y;
	float gust=textureLod(wind_map,(p-1.5*AIR_TIME*direction)*(.4/16.),0.).r;
	float ripple=textureLod(wind_map,(p-.75*AIR_TIME*direction)*(4./16.),0.).g;
	wave=.5-.7*(gust*2.-1.)+.25*(ripple*2.-1.);
	float cover=smoothstep(.05,.88,COLOR.r);
	float angle=wave*.65*meadow_wind*smoothstep(.456,1.,COLOR.r);
	vec2 axis=vec2(-direction.y,-direction.x);
	float c=cos(angle),s=sin(angle);
	blade=wind_rotate(blade,axis,c,s);
	tuft_normal=wind_rotate(NORMAL,axis,c,s);
	vec2 away=root.xz-traveler.xz;
	float trail=(1.-smoothstep(.03,max(.05,traveler.w),length(away)))*(1.-smoothstep(.18,1.1,abs(traveler.y-center.y)));
	blade.xz+=away/(.05+length(away))*UV.y*UV.y*trail*.36;
	blade.y*=1.-.82*trail;
	float edge=dot(root.xz+blade.xz-center.xz,INSTANCE_CUSTOM.yz)+INSTANCE_CUSTOM.w;
	float clip_blade=mix(1.,smoothstep(-.08,.13,edge),step(.1,length(INSTANCE_CUSTOM.yz)));
	VERTEX=root+blade*(f*clip_blade*cover);
	meadow_pos=VERTEX.xz;
	warmth=INSTANCE_CUSTOM.x;
}
void fragment(){
	vec3 grass=meadow_color(meadow_pos,origin_offset,normalize(tuft_normal),COLOR.r,warmth,1.);
	grass*=1.-meadow_roots*(1.-UV.y);
	grass*=1.+.26*meadow_glint*(wave-.5)*UV.y;
	ALBEDO=grass*(1.-forest_wet*.22);
	NORMAL=mat3(VIEW_MATRIX)*normalize(MODEL_MATRIX[1].xyz);
	ROUGHNESS=1.;
}
