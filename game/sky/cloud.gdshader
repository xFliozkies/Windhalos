shader_type sky;
render_mode disable_fog;
uniform sampler2D gesso: repeat_enable, filter_linear_mipmap;
uniform float day=1.;
uniform float gold=0.;
uniform float storm=0.;
uniform vec3 sun;
float cloud(vec2 uv){
	vec4 a=texture(gesso,uv);
	vec4 b=texture(gesso,uv*2.18+a.rr*.03);
	return (a.r*.65+b.a*.26+a.a*.22+b.r*.18)/1.31;
}
void sky(){
	vec3 d=EYEDIR;
	float up=max(0.,d.y);
	float sunward=clamp(dot(d,sun),0.,1.);
	vec3 horizon=mix(vec3(.76,1.05,1.1),vec3(1.6,.56,.23),gold);
	vec3 zenith=mix(vec3(.038,.33,.77),vec3(.16,.18,.42),gold);
	vec3 c=mix(horizon,zenith,smoothstep(.0,.81,pow(up,.58)));
	vec3 night=mix(vec3(.052,.082,.17),vec3(.005,.009,.029),pow(up,.35));
	c=mix(night,c,day);
	c=mix(c,vec3(.23,.34,.44)*(.13+.87*day),storm*.79);
	vec2 uv=d.xz/(up+.075)*.057-vec2(.0012,.00034)*TIME;
	vec2 stars=d.xz/(up+1.)*490.;
	vec2 cell=floor(stars);
	float r=fract(sin(dot(cell,vec2(413.81,111.37)))*8573.76);
	c+=step(.986,r)*(1.-smoothstep(.03,.32,length(fract(stars)-.5)))*smoothstep(.02,.3,up)*(1.-day);
	vec3 halo=vec3(1.,.85,.56)*(pow(sunward,18.)*.48+pow(sunward,280.)*2.)*(.17+.83*day);
	c+=halo;
	c+=mix(vec3(.72,.94,1.),vec3(1.,.85,.56),day)*smoothstep(.99936,.99954,sunward)*(2.+day*9.);
	if(d.y>0.){
		float cover=cloud(uv);
		float v=cover+.19*storm;
		vec2 view_dir=d.xz/max(length(d.xz),.001);
		float rim=cloud(uv+sun.xz*.006+view_dir*.005);
		vec3 low=mix(vec3(.42,.63,.91),vec3(.63,.28,.28),gold);
		vec3 hi=mix(vec3(1.7,1.67,1.52),vec3(2.,.88,.33),gold);
		float diffuse=smoothstep(-.04,.18,(cover-rim)*.69+(cover-.48)*.55);
		vec3 billow=mix(low,hi,diffuse);
		billow+=vec3(1.,.83,.55)*smoothstep(.065,.17,cover-rim)*.45;
		billow=mix(billow,low*.6,storm);
		billow=mix(vec3(.034,.052,.111)+diffuse*.04,billow,day);
		float opacity=smoothstep(.475,.535,v)*smoothstep(.005,.13,d.y);
		billow+=halo*(1.-smoothstep(.475,.76,v))*(1.-storm);
		c=mix(c,billow,opacity);
	}
	COLOR=c;
}
