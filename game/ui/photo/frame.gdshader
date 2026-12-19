shader_type canvas_item;
render_mode unshaded;
uniform float vignette;
uniform float bars;
void fragment(){
	float edge = smoothstep(.22,.71,length(UV-.5));
	COLOR=vec4(0.,0.,0.,max(vignette*edge,step(.5-bars,abs(UV.y-.5))));
}
