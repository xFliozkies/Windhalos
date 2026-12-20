shader_type spatial;
#include "res://sky/shelter.gdshaderinc"
#include "res://stone/meadow.gdshaderinc"
uniform vec2 world_offset;
global uniform float forest_wet;
#ifdef GEOLOGY_SKIRTS
render_mode specular_schlick_ggx, cull_disabled;
#else
render_mode specular_schlick_ggx;
#endif
#ifdef HIGHLANDS
uniform float summit=3600.;
uniform vec2 snow_band=vec2(.74,.84);
uniform float snow_slope=.83;
#endif
#ifdef SHELL
uniform sampler2D coverage: filter_nearest;
bool chunk_covers(vec2 position_xz){
	vec2 cell=floor(position_xz/48.+.5)+48.5;
	return all(greaterThan(cell,vec2(0.))) && all(lessThan(cell,vec2(96.))) && texture(coverage,cell/96.).r>.5;
}
#endif
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=NORMAL;
}
void fragment(){
#ifdef SHELL
		if(chunk_covers(p.xz))discard;
#endif
	vec2 q=p.xz;
	vec4 a=texture(gesso,q*.27);
	vec4 b=texture(gesso,q*.038+a.ra*.015);
	vec4 c=texture(gesso,q*.91);
	float soil=a.a*.17+a.r*.26+c.b*.2+b.a*.36;
	float strata=b.r*.46+b.g*.27+a.g*.27;
	vec3 meadow=meadow_color(q,world_offset,normalize(n),1.,COLOR.g,meadow_ground)*(.85+.23*soil);
	vec3 clay=mix(vec3(.29,.143,.068),vec3(.8,.61,.29),soil);
	float path=smoothstep(.31,.69,COLOR.r+.56*(a.r-.5)+.42*(b.a-.5));
	vec3 ground=mix(meadow,clay,path);
	ground=mix(ground,mix(vec3(.042,.064,.031),vec3(.18,.095,.044),smoothstep(.34,.59,soil)),COLOR.b*.93);
	float height=p.y+.18*(a.a-.5)+.4*(b.g-.5);
	ground=mix(clay*.76,ground,smoothstep(.24,.66,height));
	float steep=1.-smoothstep(.61,.85,n.y+(b.r-.5)*.24);
	vec2 walls=vec2(p.x*.085+p.z*.069,p.y*.086+p.z*.032+p.x*.02+b.a*.09);
	vec4 cliff=texture(gesso,walls);
	vec3 stone=mix(vec3(.067,.086,.147),vec3(.48,.436,.40),smoothstep(.16,.87,cliff.g*.32+strata*.68));
#ifdef HIGHLANDS
	vec2 global_q=q+world_offset;
	vec2 warp=texture(gesso,global_q/3710.).rg-.5;
	vec2 stone_uv=vec2(global_q.x*.84+global_q.y*.56,p.y*.88+global_q.x*.14-global_q.y*.17);
	float wall=smoothstep(.06,.43,1.-n.y);
	vec4 large=mix(texture(gesso,global_q/3100.+warp*.31),texture(gesso,stone_uv/2700.+warp*.32),wall);
	vec4 brush=mix(texture(gesso,global_q/830.+large.ar*.14),texture(gesso,stone_uv/610.+large.ar*.13),wall);
	float h=p.y/summit+.29*(large.r-.5)+.16*(brush.a-.5);
	float ridged=smoothstep(.07,.49,1.-n.y);
	vec3 rock=mix(vec3(.052,.067,.148),vec3(.49,.32,.22),smoothstep(.19,.89,large.g*.65+brush.r*.35));
	float band=texture(gesso,vec2((global_q.x+global_q.y)*.00048,p.y*.0035+large.g*.2)).r;
	rock*=.55+.18*brush.a+.22*large.b+.59*band;
	float far_mix=smoothstep(28.,180.,length(q-CAMERA_POSITION_WORLD.xz));
	vec3 sage=mix(vec3(.057,.137,.073),vec3(.43,.47,.104),smoothstep(.14,.94,large.a*.55+brush.r*.45));
	sage=mix(sage,vec3(.58,.355,.056),COLOR.g);
	ground=mix(ground,sage,far_mix);
	ground=mix(ground,ground*(.6+large.a*.5+brush.r*.34),far_mix);
	ground=mix(ground,mix(stone,rock,far_mix),max(steep,max(ridged,smoothstep(.33,.58,h))));
	float snow=smoothstep(snow_band.x,snow_band.y,h+snow_slope*(n.y-1.));
#else
	const float far_mix=0.;
	ground=mix(ground,stone,max(steep,smoothstep(27.,50.,p.y+15.*(b.r-.5))));
	float snow=smoothstep(55.,66.,p.y+15.*b.a+12.*n.y+6.*cliff.r-15.);
#endif
	ground=mix(ground,vec3(.87,.92,1.)*(.8+.4*b.r),snow*smoothstep(.24,.65,n.y+.26*b.r));
	float wet=1.-smoothstep(.02,.25,height);
	if(forest_wet>0.)wet=max(wet,forest_wet*.57*rain_exposure(p));
	ALBEDO=ground*(1.-.42*wet)*mix(.68+.44*a.b+.19*c.g,.92,far_mix);
	ROUGHNESS=.96-.62*wet;
	NORMAL=normalize(NORMAL+(1.-far_mix)*(vec3(a.ba-.5,0.)*.23+vec3(c.ag-.5,0.)*.13));
}
