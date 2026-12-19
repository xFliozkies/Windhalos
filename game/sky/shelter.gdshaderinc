uniform sampler2D canopy : filter_linear, repeat_disable;
uniform vec3 canopy_region;

float rain_exposure(vec3 position){
	vec2 uv=(position.xz-canopy_region.xy)*canopy_region.z;
	if(canopy_region.z==0. || any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.))))return 1.;
	vec2 sample_height=textureLod(canopy,uv,0.).rg;
	float top=sample_height.r/max(.001,sample_height.g);
	float cover=sample_height.g*(1.-smoothstep(top-.25,top+.25,position.y));
	return 1.-cover;
}
