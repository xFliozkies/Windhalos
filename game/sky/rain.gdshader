shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment(){
	float edge=abs(UV.x*2.-1.);
	float body=1.-smoothstep(.0,1.,edge);
	float ends=smoothstep(0.,.28,UV.y)*(1.-smoothstep(.66,1.,UV.y));
	float distance_fade=smoothstep(1.4,4.,length(VERTEX));
	ALBEDO=vec3(.66,.73,.79);
	ALPHA=.29*body*ends*distance_fade;
}
