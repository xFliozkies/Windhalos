shader_type spatial;
global uniform float forest_wet;
render_mode specular_schlick_ggx;
uniform sampler2D gesso: repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=NORMAL;
}
void fragment(){
	vec2 q=p.xz;
	vec4 a=texture(gesso,q*.27);
	vec4 b=texture(gesso,q*.038+a.ra*.015);
	vec4 c=texture(gesso,q*.91);
	float soil=a.a*.17+a.r*.26+c.b*.2+b.a*.36;
	float strata=b.r*.46+b.g*.27+a.g*.27;
	vec3 meadow=mix(vec3(.056,.145,.048),vec3(.42,.51,.074),smoothstep(.18,.81,b.a*.35+b.r*.25+soil*.4));
	meadow=mix(meadow,vec3(.59,.344,.065),COLOR.g);
	if (COLOR.a>0.) {
		// Weight climate by coverage so protected vertices don't pull the transition toward a profile.
		vec2 climate=clamp(UV2/max(COLOR.a,.01),vec2(0.),vec2(1.));
		vec3 moonbloom=mix(vec3(.081,.061,.126),vec3(.28,.21,.40),smoothstep(.24,.72,strata));
		moonbloom=mix(moonbloom,vec3(.16,.35,.36),smoothstep(.50,.73,b.a)*.72);
		vec3 grassland=mix(vec3(.077,.18,.053),vec3(.33,.46,.15),smoothstep(.18,.78,b.a*.60+soil*.40));
		vec3 savanna=mix(vec3(.24,.14,.054),vec3(.64,.42,.132),smoothstep(.25,.74,strata));
		savanna=mix(savanna,vec3(.27,.33,.10),smoothstep(.40,.71,b.a)*.48);
		vec3 desert=mix(vec3(.40,.16,.069),vec3(.76,.44,.22),smoothstep(.24,.75,strata*.64+soil*.36));
		vec3 cool=mix(moonbloom,grassland,climate.y);
		vec3 warm=mix(savanna,desert,climate.y);
		meadow=mix(meadow,mix(cool,warm,climate.x),COLOR.a);
	}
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
	ground=mix(ground,stone,max(steep,smoothstep(27.,50.,p.y+15.*(b.r-.5))));
	float snow=smoothstep(55.,66.,p.y+15.*b.a+12.*n.y+6.*cliff.r-15.);
	ground=mix(ground,vec3(.87,.92,1.)*(.8+.4*b.r),snow*smoothstep(.24,.65,n.y+.26*b.r));
	float wet=1.-smoothstep(.02,.25,height);
	wet=max(wet,forest_wet*.57);
	ALBEDO=ground*(1.-.42*wet)*(.68+.44*a.b+.19*c.g);
	ROUGHNESS=.96-.62*wet;
	NORMAL=normalize(NORMAL+vec3(a.ba-.5,0.)*.23+vec3(c.ag-.5,0.)*.13);
}
