shader_type spatial;
#include "res://sky/shelter.gdshaderinc"
#include "res://sky/wind.gdshaderinc"
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D gesso: repeat_enable, filter_linear_mipmap;
uniform sampler2D scene: hint_screen_texture, filter_linear;
uniform sampler2D depth_tex: hint_depth_texture, filter_nearest;
uniform vec3 sun;
uniform float rough=1.;
uniform bool simple;
uniform float day;
uniform float storm;
uniform float gold;
varying vec3 p;
float distance_z(vec2 uv, mat4 inv){
	float d=textureLod(depth_tex,uv,0.).r;
	return 1./(inv[2].w*d+inv[3].w);
}
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float impact_hash(vec2 cell){
	return fract(sin(dot(cell,vec2(127.1,311.7)))*43758.5453);
}
void fragment(){
	vec2 q=p.xz;
	float pixel_width=length(fwidth(q))*2.1;
	vec2 uv=q*vec2(.046,.105);
	vec4 a=texture(gesso,uv+vec2(-.024,.008)*AIR_TIME);
	vec4 b=texture(gesso,uv*1.6+vec2(.013,.016)*AIR_TIME);
	vec2 ripple=(a.ra+b.ar-1.)*.16;
	ripple+=.019*sin(vec2(q.x+q.y,q.y*2.)-AIR_TIME*1.5);
	ripple*=rough;
	ripple+=highland_wind.xy*.016*sin(q.x*1.7+q.y-AIR_TIME*2.);
	if(!simple && storm>.01){
		vec2 cell=q*2.6;
		float seed=fract(sin(dot(floor(cell),vec2(7.1,81.7)))*7321.);
		float age=fract(AIR_TIME*1.7+seed);
		vec2 radial=fract(cell)-.5;
		ripple+=rain_exposure(p)*storm*radial*(1.-age)*.38*exp(-80.*abs(length(radial)-age*.49));
	}
	vec3 n=normalize(vec3(ripple.x,1.,ripple.y));
	vec3 eye=normalize(CAMERA_POSITION_WORLD-p);
	float fresnel=pow(1.-clamp(dot(n,eye),0.,1.),3.);
	float thickness=max(0.,distance_z(SCREEN_UV,INV_PROJECTION_MATRIX)+VERTEX.z);
	vec2 refr=SCREEN_UV+ripple*.05*min(thickness,1.);
	if(distance_z(refr,INV_PROJECTION_MATRIX)<-VERTEX.z)refr=SCREEN_UV;
	vec3 bed=textureLod(scene,refr,0.).rgb;
	vec3 shallow=vec3(.041,.49,.39);
	vec3 deep=vec3(.009,.127,.17);
	vec3 base=mix(shallow,deep,smoothstep(.2,6.,thickness*.32+a.r*.42+b.a*.36));
	vec3 lit=mix(vec3(.11,.19,.37),vec3(1.),day)*mix(vec3(1.),vec3(1.,.59,.36),gold)*(1.-storm*.47);
	float lace=smoothstep(.39,.42,a.r*.46+b.g*.54)*(1.-smoothstep(.14,.39,thickness*eye.y+a.a*.18));
	base=mix(bed*(.85+.4*a.a),base*lit,1.-exp(-thickness*.63));
	vec3 dir=reflect(-eye,n);
	vec3 reflection=mix(vec3(.19,.48,.68),vec3(.094,.43,.82),dir.y)*lit;
	// March reflected view ray until it passes behind the opaque landscape.
	vec3 ray=mat3(VIEW_MATRIX)*dir;
	for(int i=1;i<=22;i++){
		if(simple && i>7) break;
		float u=float(i);
		vec3 pos=VERTEX+ray*(.19*u+.098*u*u);
		vec4 h=PROJECTION_MATRIX*vec4(pos,1.);
		vec2 tc=h.xy/h.w*.5+.5;
		if(min(tc.x,tc.y)<=0. || max(tc.x,tc.y)>=1. || h.w<=0.)break;
		float dz=-pos.z-distance_z(tc,INV_PROJECTION_MATRIX);
		if(dz>0. && dz<.33+u*.31){
			reflection=mix(reflection,textureLod(scene,tc,0.).rgb,smoothstep(.0,.12,min(tc.y,1.-tc.y)));
			break;
		}
	}
	float glint=pow(max(0.,dot(dir,sun)),650./rough)*day+pow(max(0.,dot(dir,-sun)),520./rough)*(1.-day)*.6;
	float sparkle=smoothstep(.72,.83,a.g*.58+b.g*.42);
	float drift=smoothstep(.48,.76,b.g*.55+a.r*.45);
	base+=(.09*drift+.04*(a.a-.5))*lit*vec3(.45,.87,1.);
	vec3 water=mix(base,reflection,.135+.63*fresnel)+lit*(glint*6.+lace*.68+sparkle*1.05);
	float view_distance=length(VERTEX);
	if(!simple && storm>0. && view_distance<30.){
		vec2 grid=q*2.1;
		grid.x+=impact_hash(vec2(floor(grid.y),7.));
		vec2 cell=floor(grid);
		float clock=AIR_TIME*1.45+impact_hash(cell);
		vec2 event=cell+floor(clock)*vec2(19.,37.);
		float age=fract(clock);
		float size=mix(.55,1.,impact_hash(event+3.));
		vec2 center=.5+(vec2(impact_hash(event+13.),impact_hash(event+47.))-.5)*(1.-.56*size);
		float radius=length(fract(grid)-center)/size;
		float width=min(.06,.035+pixel_width*.35/size);
		float spread=age*(1.65-.65*age);
		float ring=(1.-smoothstep(0.,width,abs(radius-mix(.018,.215,spread))))*.035/width;
		float splash=(1.-smoothstep(.015,.061,radius))*(1.-smoothstep(0.,.16,age));
		float strength=smoothstep(0.,.12,storm*.82-impact_hash(event+71.));
		float fade=smoothstep(0.,.09,age)*(1.-smoothstep(.12,.94,age))*(1.-smoothstep(10.,30.,view_distance));
		water+=vec3(.33,.47,.53)*(ring*.29+splash*.64)*strength*fade*mix(.24,1.,day)*rain_exposure(p);
	}
	ALBEDO=mix(water,lit*vec3(.32,.54,.79),smoothstep(55.,660.,view_distance));
}
