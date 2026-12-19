shader_type sky;
render_mode disable_fog;
uniform sampler2D gesso: repeat_enable, filter_linear_mipmap;
uniform float day=1.;
uniform float gold=0.;
uniform float storm=0.;
uniform float thunder=0.;
uniform float aurora=0.;
uniform float rainbow=0.;
uniform vec3 sun;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float stars;
uniform float coverage;
uniform float density;
uniform float cloud_light;
uniform float flash;
uniform vec4 storm_grid;
uniform vec2 drift;
uniform vec3 sky_events;
uniform float event_time;
uniform bool moon_disc;
uniform bool simple;

float cloud(vec2 uv){
	vec4 a=texture(gesso,uv);
	if(simple)return a.r;
	vec4 b=texture(gesso,uv*2.18+a.rr*.03);
	return (a.r*.65+b.a*.26+a.a*.22+b.r*.18)/1.31;
}
void sky(){
	vec3 d=EYEDIR;
	float up=max(0.,d.y);
	float s=clamp(storm,0.,1.);
	float th=clamp(thunder,0.,1.);
	float sunward=clamp(dot(d,sun),0.,1.);
	vec3 c=mix(horizon*(1.+.36*gold),zenith,smoothstep(.0,.81,pow(up,.58)));
	vec3 overcast_h=mix(vec3(.042,.056,.092),mix(vec3(.34,.39,.45),vec3(.42,.34,.33),gold*.35),day);
	vec3 overcast_z=mix(vec3(.018,.026,.048),vec3(.19,.24,.30),day);
	vec3 overcast=mix(overcast_h,overcast_z,smoothstep(.0,.85,pow(up,.52)));
	overcast=mix(overcast,overcast*vec3(.56,.62,.72),th*.7);
	c=mix(c,overcast,smoothstep(.0,.92,s));
	vec2 uv=d.xz/(up+.075)*.057-drift;
	float clear_sky=1.-smoothstep(.12,.68,s);
	if(day<.98&&up>.01&&clear_sky>.001){
		float night_vis=smoothstep(.02,.28,up)*stars*clear_sky*(1.-smoothstep(.88,.995,sunward)*.85);
		vec2 p1=d.xz/(up+1.)*165.;
		float px1=length(fwidth(p1));
		vec2 c1=floor(p1);
		vec2 f1=fract(p1);
		float h1=fract(sin(dot(c1,vec2(127.1,311.7)))*43758.5453);
		if(h1>.993){
			float h2=fract(sin(dot(c1,vec2(269.5,183.3)))*43758.5453);
			float h3=fract(sin(dot(c1,vec2(419.2,371.9)))*43758.5453);
			float h4=fract(sin(dot(c1,vec2(113.5,271.9)))*43758.5453);
			vec2 offset=vec2(.24+.52*h2,.24+.52*h3);
			float dist=length(f1-offset);
			float mag=pow(h4,2.4);
			float base_r=mix(.038,.10,mag);
			float rad=max(base_r,px1*1.35);
			float core=exp(-pow(dist/(rad*.52),2.));
			float taa_halo=exp(-pow(dist/(max(base_r*1.8,px1*1.9)),2.))*.08;
			float glow=exp(-dist*16.)*.05*mag;
			float twinkle=.90+.10*sin(TIME*(1.0+h2*1.8)+h3*6.2831);
			vec3 scol=mix(vec3(1.0,.89,.72),vec3(.74,.87,1.0),h3);
			scol=mix(scol,vec3(.97,.98,1.0),.45);
			c+=scol*((core+taa_halo)*mix(.26,.78,mag)+glow)*twinkle*night_vis;
		}
		vec2 p2=d.xz/(up+1.)*285.+vec2(31.7,17.3);
		float px2=length(fwidth(p2));
		vec2 c2=floor(p2);
		vec2 f2=fract(p2);
		float j1=fract(sin(dot(c2,vec2(213.7,417.1)))*43758.5453);
		if(j1>.997){
			float j2=fract(sin(dot(c2,vec2(341.3,129.7)))*43758.5453);
			float j3=fract(sin(dot(c2,vec2(157.9,289.3)))*43758.5453);
			vec2 offset2=vec2(.24+.52*j2,.24+.52*j3);
			float dist2=length(f2-offset2);
			float rad2=max(.045,px2*1.32);
			float core2=exp(-pow(dist2/(rad2*.52),2.))+exp(-pow(dist2/(px2*1.8),2.))*.07;
			float dim_mag=mix(.12,.28,j2*j3);
			vec3 scol2=mix(vec3(.95,.92,.85),vec3(.78,.88,1.0),j3);
			c+=scol2*core2*dim_mag*night_vis;
		}
	}
	vec3 halo=vec3(1.,.85,.56)*(pow(sunward,18.)*.34+pow(sunward,280.)*1.35)*(.11+.89*day)*clear_sky;
	c+=halo;
	c+=mix(vec3(.72,.94,1.),vec3(1.,.85,.56),day)*smoothstep(.99936,.99954,sunward)*(2.+day*9.)*clear_sky;
	float moonward=max(dot(d,-sun),0.);
	c+=vec3(.64,.8,1.)*(.22*pow(moonward,36.)+float(moon_disc)*smoothstep(.9991,.99924,moonward)*2.2)*smoothstep(-.01,.02,d.y);
	if(aurora>.001&&d.y>.02){
		vec2 auv=d.xz/(up+.28);
		float wave=sin(auv.x*2.4+TIME*.18+sin(auv.y*1.7-TIME*.11)*.9)*.5+.5;
		float curtain=sin(auv.x*6.2-auv.y*2.9+TIME*.34)*.5+.5;
		float n=texture(gesso,auv*.14+vec2(TIME*.004,-TIME*.002)).r;
		float band=smoothstep(.32,.86,wave*.55+curtain*.3+n*.35)*smoothstep(.04,.3,up)*(1.-smoothstep(.72,.96,up));
		vec3 acol=mix(vec3(.09,.96,.56),vec3(.44,.28,.96),smoothstep(.15,.65,up));
		c+=acol*band*aurora*mix(.28,1.15,1.-day);
	}
	if(d.y>0.){
		float cover=cloud(uv);
		float deck=simple?cover:cloud(uv*.48+vec2(.0004,-.00025)*TIME);
		float v=cover+.48*(coverage-.34);
		vec2 view_dir=d.xz/max(length(d.xz),.001);
		float rim=simple?cover:cloud(uv+sun.xz*.006+view_dir*.005);
		vec3 low=mix(vec3(.42,.63,.91),vec3(.63,.28,.28),gold);
		vec3 hi=mix(vec3(1.7,1.67,1.52),vec3(2.,.88,.33),gold);
		float diffuse=smoothstep(-.04,.18,(cover-rim)*.69+(cover-.48)*.55);
		vec3 billow=mix(low,hi,diffuse);
		billow+=vec3(1.,.83,.55)*smoothstep(.065,.17,cover-rim)*.45;
		billow=mix(vec3(.034,.052,.111)+diffuse*.04,billow,day);
		float relief=smoothstep(.20,.82,cover*.58+deck*.42);
		vec3 rain_lo=mix(vec3(.024,.033,.056),mix(vec3(.17,.21,.27),vec3(.23,.19,.21),gold*.32),day);
		vec3 rain_hi=mix(vec3(.058,.075,.110),mix(vec3(.42,.47,.54),vec3(.46,.36,.33),gold*.35),day);
		vec3 storm_col=mix(rain_lo,rain_hi,relief);
		storm_col=mix(storm_col,storm_col*vec3(.55,.61,.72),th*.72);
		billow=mix(billow,storm_col,smoothstep(.05,.82,s));
		if(th>0. && up>.06){
			vec2 cell_uv=storm_grid.xy+d.xz*(storm_grid.z/up);
			cell_uv.x-=.5*mod(floor(cell_uv.y+.5),2.);
			float radius=length(fract(cell_uv+.5)-.5)/storm_grid.w;
			float bank=1.-smoothstep(.13,1.37,radius*(.94+cover*.23));
			float strength=th*bank*smoothstep(.06,.19,up);
			billow*=mix(vec3(1.),vec3(.52,.57,.71),strength);
			v+=strength*.13;
		}
		float base_opacity=smoothstep(.475,.535,v)*smoothstep(.005,.13,d.y);
		float overcast_opacity=smoothstep(.005,.15,d.y)*mix(.86,.98,th);
		float opacity=mix(base_opacity,max(base_opacity,overcast_opacity),smoothstep(.22,.92,s));
		billow+=halo*(1.-smoothstep(.475,.76,v))*(1.-s);
		c=mix(c,billow*cloud_light,clamp(opacity*density,0.,1.));
		if(rainbow>.001){
			vec3 anti=normalize(-sun);
			float cos_a=clamp(dot(d,anti),-1.,1.);
			float deg=degrees(acos(cos_a));
			float horizon_fade=smoothstep(.0,.09,d.y);
			float veil=mix(.82,1.12,smoothstep(.25,.75,cover));
			vec3 spec=vec3(0.);
			spec+=vec3(1.00,.24,.18)*exp(-pow((deg-42.65)/.78,2.));
			spec+=vec3(1.00,.58,.18)*exp(-pow((deg-42.05)/.72,2.));
			spec+=vec3(1.00,.92,.28)*exp(-pow((deg-41.50)/.68,2.));
			spec+=vec3(.30,.92,.44)*exp(-pow((deg-40.95)/.68,2.));
			spec+=vec3(.20,.82,.98)*exp(-pow((deg-40.42)/.68,2.));
			spec+=vec3(.28,.46,1.00)*exp(-pow((deg-39.92)/.70,2.));
			spec+=vec3(.56,.30,.92)*exp(-pow((deg-39.42)/.75,2.));
			float super_glow=smoothstep(40.2,37.8,deg)*smoothstep(35.0,39.0,deg)*.08;
			float dark_band=smoothstep(43.2,45.2,deg)*(1.-smoothstep(48.2,50.2,deg));
			vec3 sec=vec3(0.);
			sec+=vec3(1.00,.26,.20)*exp(-pow((deg-49.75)/1.05,2.));
			sec+=vec3(1.00,.62,.22)*exp(-pow((deg-50.35)/1.00,2.));
			sec+=vec3(.98,.92,.32)*exp(-pow((deg-50.90)/.95,2.));
			sec+=vec3(.32,.90,.48)*exp(-pow((deg-51.45)/.95,2.));
			sec+=vec3(.24,.78,.96)*exp(-pow((deg-51.98)/.95,2.));
			sec+=vec3(.34,.48,.98)*exp(-pow((deg-52.50)/1.00,2.));
			sec+=vec3(.58,.34,.90)*exp(-pow((deg-53.05)/1.05,2.));
			float rb_str=clamp(rainbow,0.,1.)*horizon_fade*veil;
			float sun_mode=smoothstep(.08,.22,day);
			vec3 day_rb=spec*.30+vec3(.78,.86,.95)*super_glow+sec*.065;
			float lum=dot(day_rb,vec3(.299,.587,.114));
			vec3 moonbow=mix(vec3(lum),day_rb,.22)*vec3(.76,.86,1.05)*.58;
			vec3 rb_col=mix(moonbow,day_rb,sun_mode);
			c*=1.-dark_band*rb_str*.065*sun_mode;
			c+=rb_col*rb_str;
		}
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
