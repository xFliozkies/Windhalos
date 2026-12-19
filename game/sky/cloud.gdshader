shader_type sky;
render_mode disable_fog;
uniform sampler2D gesso: repeat_enable, filter_linear_mipmap;
uniform float day=1.;
uniform float gold=0.;
uniform float storm=0.;
uniform vec3 sun;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float stars;
uniform float coverage;
uniform float density;
uniform float cloud_light;
uniform float flash;
uniform float charge;
uniform vec4 storm_grid;
uniform vec2 drift;
uniform vec3 sky_events;
uniform float event_time;
uniform bool moon_disc;
uniform bool simple;
float cloud(vec2 uv){
	vec4 a=texture(gesso,uv);
	if(simple) return a.r;
	vec4 b=texture(gesso,uv*2.18+a.rr*.03);
	return (a.r*.65+b.a*.26+a.a*.22+b.r*.18)/1.31;
}
void sky(){
	vec3 d=EYEDIR;
	float up=max(0.,d.y);
	float sunward=clamp(dot(d,sun),0.,1.);
	vec3 c=mix(horizon*(1.+.36*gold),zenith,smoothstep(.0,.81,pow(up,.58)));
	c=mix(c,vec3(.23,.34,.44)*(.13+.87*day),storm*.79);
	vec2 uv=d.xz/(up+.075)*.057-drift;
	vec2 coords=d.xz/(up+1.)*490.;
	vec2 cell=floor(coords);
	float r=fract(sin(dot(cell,vec2(413.81,111.37)))*8573.76);
	c+=step(.986,r)*(1.-smoothstep(.03,.32,length(fract(coords)-.5)))*smoothstep(.02,.3,up)*stars;
	vec3 halo=vec3(1.,.85,.56)*(pow(sunward,18.)*.48+pow(sunward,280.)*2.)*(.17+.83*day);
	c+=mix(vec3(.72,.94,1.),vec3(1.,.85,.56),day)*smoothstep(.99936,.99954,sunward)*(2.+day*9.)*smoothstep(-.02,.012,d.y);
	c+=halo;
	float moonward=max(dot(d,-sun),0.);
	c+=vec3(.64,.8,1.)*(.22*pow(moonward,36.)+float(moon_disc)*smoothstep(.9991,.99924,moonward)*2.2)*smoothstep(-.01,.02,d.y);
	if(d.y>0.){
		float cover=cloud(uv);
		if(!simple){
			float wisp=texture(gesso,uv*1.65+drift*.42+vec2(.37,.19)).a;
			cover+=.11*(wisp-.5);
		}
		float v=cover+.48*(coverage-.34);
		float rim=simple?cover:cloud(uv+sun.xz*.006+(d.xz/max(length(d.xz),.001))*.005);
		vec3 low=mix(vec3(.42,.63,.91),vec3(.63,.28,.28),gold);
		vec3 hi=mix(vec3(1.7,1.67,1.52),vec3(2.,.88,.33),gold);
		float diffuse=smoothstep(-.04,.18,(cover-rim)*.69+(cover-.48)*.55);
		vec3 billow=mix(low,hi,diffuse);
		billow+=vec3(1.,.83,.55)*smoothstep(.065,.17,cover-rim)*.45;
		billow=mix(billow,low*.6,storm);
		billow=mix(vec3(.034,.052,.111)+diffuse*.04,billow,day);
		if(charge>0. && up>.06){
			vec2 cell_uv=storm_grid.xy+d.xz*(storm_grid.z/up);
			cell_uv.x-=.5*mod(floor(cell_uv.y+.5),2.);
			float radius=length(fract(cell_uv+.5)-.5)/storm_grid.w;
			float bank=1.-smoothstep(.13,1.37,radius*(.94+cover*.23));
			float strength=charge*bank*smoothstep(.06,.19,up);
			billow*=mix(vec3(1.),vec3(.52,.57,.71),strength);
			v+=strength*.13;
		}
		halo+=vec3(.64,.8,1.)*.22*pow(moonward,36.)*smoothstep(-.01,.02,d.y);
		billow+=halo*(1.-smoothstep(.475,.76,v))*(1.-storm);
		c=mix(c,billow*cloud_light,density*smoothstep(.475,.535,v)*smoothstep(.005,.13,d.y));
	}
	if(!simple && sky_events.z>0. && up>.05){
		float bend=sin(d.x*6.+d.z*4.+event_time*.17)*.09;
		float height=up-.38-bend-.07*sin(d.z*13.-event_time*.32);
		float veil=exp(-8.*abs(height))*smoothstep(-.07,.02,height);
		c+=sky_events.z*mix(vec3(.03,.76,.58),vec3(.31,.14,.56),smoothstep(.0,.23,height))*veil*(.76+.22*sin(d.x*97.+bend*36.));
	}
	if(sky_events.y>0. && up>.2){
		float tick=event_time*.16;
		float t=fract(tick)*6.;
		vec2 offset=d.xz/(1.+up)-vec2(.29*sin(floor(tick)*51.),.23*cos(floor(tick)*17.));
		vec2 path=vec2(.9,.43589);
		float tail=t*.7-.36-dot(offset,path);
		float width=abs(dot(offset,vec2(-path.y,path.x)));
		c+=vec3(.74,.88,1.)*sky_events.y*(1.-smoothstep(.0,.002,width))*(1.-smoothstep(0.,.21,tail))*step(0.,tail)*(1.-smoothstep(.86,1.3,t));
	}
	COLOR=c+vec3(.68,.81,1.)*flash;
}
