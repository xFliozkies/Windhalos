// Anime Grass V2a in Godot Y-up coordinates. The same lighting and ramps
// shade the tufts and their underlying terrain, including beyond the tuft LOD.
global uniform float meadow_scale;
global uniform float meadow_contrast;
global uniform float meadow_ground;
global uniform float meadow_relief;
global uniform float meadow_brightness;
uniform sampler2D gesso : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_map : repeat_enable, filter_linear_mipmap;

// The study's key determines the pigment ramp. The real sky, cast
// shadows, lanterns and weather still illuminate the resulting material.
float meadow_diffuse(vec3 n,vec3 tilt,float strength){
	// Linear Light blend, converted from Blender (x,y,z) to (x,z,-y).
	vec3 v=normalize(n+strength*tilt);
	return .8*(.050876+3.29/PI*max(0.,dot(v,vec3(.73641795,.470211,.4864054))));
}

vec3 meadow_grade(vec3 c){
	// Local hue +.01, saturation x1.10 and contrast +2. The environment
	// supplies bloom, so no full-screen filter touches flowers or other props.
	vec4 k=vec4(0.,-1./3.,2./3.,-1.);
	vec4 p=mix(vec4(c.bg,k.wz),vec4(c.gb,k.xy),step(c.b,c.g));
	vec4 q=mix(vec4(p.xyw,c.r),vec4(c.r,p.yzx),step(p.x,c.r));
	float delta=q.x-min(q.w,q.y);
	float hue=abs(q.z+(q.w-q.y)/(6.*delta+.0000001))+.01;
	float sat=min(1.,1.1*delta/(q.x+.0000001));
	vec3 wheel=abs(fract(hue+vec3(0.,2./3.,1./3.))*6.-3.);
	vec3 rgb=q.x*mix(vec3(1.),clamp(wheel-1.,0.,1.),sat);
	return max(vec3(0.),(rgb-.5)*(100./98.)+.5);
}

vec3 meadow_sample(vec2 uv,vec3 n,float coverage,float warmth){
	vec3 baked=normalize(texture(meadow_map,uv).rgb*2.-1.);
	vec3 tilt=2.*vec3(baked.x,baked.z,-baked.y)-vec3(1.,1.,-1.);
	float t=meadow_diffuse(n,tilt,meadow_relief);
	t=mix(.315,t,meadow_contrast);
	vec3 dark=vec3(.01444384,.08437624,.05448029);
	vec3 grass=mix(dark,vec3(.57112485,1.,.12213878),clamp((t-.08239276)/.91760724,0.,1.));
	if(t<.08239276)grass=mix(vec3(.02518686),dark,t/.08239276);
	// Retain Windhalos's golden grass regions and the demo's earth ramp.
	grass=mix(grass,vec3(.12,.045,.015)+t*vec3(1.2,.88,.12),warmth);
	float u=meadow_diffuse(n,tilt,.08);
	vec3 earth=mix(vec3(.07720085,.0567662,.0447273),vec3(1.,.7294595,.4504958),clamp((u-.0959368)/.554176,0.,1.));
	return mix(earth,grass,coverage);
}

vec3 meadow_color(vec2 xz,vec2 origin,vec3 n,float coverage,float warmth,float pattern){
	// Wrap the origin separately to retain detail far from the starting valley.
	vec2 coord=xz/meadow_scale+mod(origin/meadow_scale,16.);
	vec2 warp=texture(gesso,coord/4.).ra-.5;
	vec2 uv=coord+vec2(1.42110121,.31835327)+warp*.295;
	// Integrate the study's UV jitter with a small variance-weighted
	// filter in material space. Prefer uniform sectors at painted edges.
	vec3 total=vec3(0.);
	float weight=0.;
	for(int i=0;i<4;i++){
		float a=float(i)*1.5707963;
		vec2 dir=vec2(cos(a),sin(a));
		vec3 x=meadow_sample(uv+dir*.004,n,coverage,warmth);
		vec3 y=meadow_sample(uv+dir*.012+vec2(-dir.y,dir.x)*.006,n,coverage,warmth);
		float w=1./(1.+36.*dot(x-y,x-y));
		total+=(x+y)*w;
		weight+=2.*w;
	}
	vec3 color=total/weight;
	vec3 base=mix(vec3(.154,.315,.072),vec3(.50,.322,.055),warmth);
	return meadow_grade(mix(base,color,pattern))*meadow_brightness;
}
