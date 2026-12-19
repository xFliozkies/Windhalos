shader_type spatial;
#include "res://sky/wind.gdshaderinc"
global uniform float forest_wet;
render_mode cull_disabled,diffuse_lambert;
uniform float birch=0.;
instance uniform vec2 felled_cut=vec2(0.);
instance uniform vec4 landing_plane : instance_index(1) = vec4(0.);
uniform sampler2D grain: filter_linear_mipmap_anisotropic,repeat_enable;

varying vec3 trunk;
void vertex(){
	if(felled_cut.x>0. && VERTEX.y<felled_cut.x){
		VERTEX.xz*=min(1.,felled_cut.y/max(.001,length(VERTEX.xz)))*smoothstep(0.,felled_cut.x,VERTEX.y);
		VERTEX.y=felled_cut.x;
	}
	trunk=VERTEX;
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y+=dot(INSTANCE_CUSTOM.xy,world.xz-MODEL_MATRIX[3].xz)*(1.-smoothstep(.28,1.4,VERTEX.y))/max(.01,length(MODEL_MATRIX[1].xyz));
	float sway=smoothstep(2.5,8.0,VERTEX.y)*sin(dot(world.xz,vec2(-.69,-.24))+AIR_TIME*1.7);
	VERTEX+=transpose(mat3(MODEL_MATRIX))*(BREEZE*.063+vec3(0.,.012,0.))*sway;
	VERTEX-=landing_plane.xyz*min(0.,dot(landing_plane.xyz,VERTEX)+landing_plane.w);
}
void fragment() {
	vec3 g=texture(grain,UV).rgb;
	vec3 micro=texture(grain,UV*vec2(4.9,7.5)).rgb;
	float slow=texture(grain,UV*2.76).r;
	// A continuous radial bark unwrap at the buttress avoids a material
	// discontinuity between wood growing vertically and wood turning out.
	if (trunk.y<1.72) {
		float theta=atan(trunk.z,trunk.x);
		float dist=length(trunk.xz);
		vec2 shared_uv=vec2(theta*.477465,trunk.y*.33-dist*.24);
		vec2 dx=vec2(fract(dFdx(shared_uv.x)+.5)-.5,dFdx(shared_uv.y));
		vec2 dy=vec2(fract(dFdy(shared_uv.x)+.5)-.5,dFdy(shared_uv.y));
		float blend=smoothstep(.78,1.72,trunk.y);
		g=mix(textureGrad(grain,shared_uv,dx,dy).rgb,g,blend);
		slow=mix(textureGrad(grain,shared_uv*3.,dx*3.,dy*3.).r,slow,blend);
		micro=mix(textureGrad(grain,shared_uv*5.,dx*5.,dy*5.).rgb,micro,blend);
	}
	vec3 dark=vec3(.034,.013,.024);
	vec3 amber=vec3(.365,.186,.094);
	float value=clamp(g.r*.86+slow*.17+micro.r*.22-.27,0.,1.);
	vec3 wood=mix(dark,amber,pow(value,1.42));
	wood*=.65+.59*smoothstep(.24,.75,g.g);
	wood=mix(wood,mix(vec3(.17,.12,.087),vec3(.81,.74,.59),smoothstep(.24,.42,texture(grain,UV*vec2(.35,3.4)).r)),birch);
	vec3 lichen=mix(vec3(.12,.154,.033),vec3(.47,.47,.2),smoothstep(.25,.74,slow));
	vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
	float amount=smoothstep(.706,.795,g.b+.21*COLOR.g+.086*n.y+.34*(micro.b-.5));
	ALBEDO=mix(wood,lichen,.73*amount)*(.45+.63*mix(.60,COLOR.r,smoothstep(.42,1.52,trunk.y)));
	if(felled_cut.x>0. && trunk.y<=felled_cut.x+.01){
		float r=length(trunk.xz)/felled_cut.y;
		float rings=.8+.15*sin(51.*r+2.*g.r);
		ALBEDO=mix(vec3(.72,.35,.12)*rings,wood,smoothstep(.79,.96,r));
	}
	SPECULAR=.23;
	ROUGHNESS=.85;
	ALBEDO*=1.-forest_wet*.24;
	// Surface gradient in screen space avoids UV seam tangent splits.
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 S=cross(dy,NORMAL),T=cross(NORMAL,dx);
	float det=dot(dx,S);
	float relief=g.g+.33*micro.g;
	vec3 grad=(S*dFdx(relief)+T*dFdy(relief))*sign(det);
	NORMAL=normalize(abs(det)*NORMAL-.006*grad);
}
