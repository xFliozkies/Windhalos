shader_type spatial;
global uniform float forest_wet;
#include "res://sky/wind.gdshaderinc"
render_mode cull_disabled, specular_disabled, diffuse_lambert;
uniform sampler2D sprays : filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec3 low : source_color;
uniform vec3 middle : source_color;
uniform vec3 crown : source_color;
uniform float cutoff;
instance uniform vec4 landing_plane : instance_index(1) = vec4(0.);
varying vec3 sky_normal;

void vertex() {
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float gust=sin(dot(world.xz,vec2(-.69,-.24))+AIR_TIME*1.7);
	float rustle=highland_wind.w<1.?0.:sin(AIR_TIME*3.46-world.x*2.7+world.z*1.2+world.y*1.7);
	vec3 wave=BREEZE*(.087*gust+.032*rustle)+vec3(0.,.044*rustle+.02*gust,0.);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * wave * COLOR.g;
	VERTEX-=landing_plane.xyz*min(0.,dot(landing_plane.xyz,VERTEX)+landing_plane.w);
	sky_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec4 f=texture(sprays,UV);
	vec3 plane=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float foreshorten=abs(dot(plane,VIEW));
	ALPHA=f.a*(.18+.82*smoothstep(.0,.295,foreshorten));
	ALPHA_SCISSOR_THRESHOLD=cutoff;
	// Detached brush-like faceting and underside fill.
	float t=clamp(.31*f.r+.72*COLOR.r+.07*f.b-.055,0.,1.);
	vec3 base=mix(low,middle,smoothstep(.05,.59,t));
	base=mix(base,crown,smoothstep(.52,.99,t));
	ALBEDO=(1.-forest_wet*.18)*base*(.52+.77*f.r+.16*f.g);
	NORMAL=normalize(mat3(VIEW_MATRIX)*(sky_normal+vec3(.0,.155,.0)));
	BACKLIGHT=base*(.143+.13*f.b);
}
