shader_type spatial;
render_mode cull_disabled;
float hash2(vec2 p){return fract(sin(dot(p,vec2(43.17,92.41)))*4567.123);}
float noise2(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(i),hash2(i+vec2(1.,0.)),f.x),mix(hash2(i+vec2(0.,1.)),hash2(i+1.),f.x),f.y);
}
void fragment(){
	vec2 q=vec2(UV.x*8.,(UV.y-TIME*1.4)*3.);
	float waves=noise2(q)+.42*noise2(q*3.3+TIME*.45);
	float froth=smoothstep(.96,1.32,COLOR.r*.4+abs(UV.x)*.2+waves);
	ALBEDO=mix(mix(vec3(.023,.16,.16),vec3(.065,.43,.39),waves*.76),vec3(.81,.98,.91),froth);
	ROUGHNESS=.54;
	SPECULAR=.12;
	EMISSION=ALBEDO*.13;
}
