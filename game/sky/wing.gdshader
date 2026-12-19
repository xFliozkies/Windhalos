shader_type spatial;
#include "res://sky/wind.gdshaderinc"
render_mode cull_disabled;
void vertex(){
	float t=AIR_TIME*5.5+MODEL_MATRIX[3].x;
	float flap=sin(t)*smoothstep(-.25,.61,sin(t*.172))*.48+.19;
	VERTEX.y+=abs(VERTEX.x)*flap+pow(abs(VERTEX.x),2.)*.14*sin(t-1.4);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.87;
}
