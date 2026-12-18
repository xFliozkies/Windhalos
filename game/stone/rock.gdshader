shader_type spatial;
render_mode specular_disabled;
uniform vec2 snow_band=vec2(58.,72.);
uniform sampler2D gesso: repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 w=pow(abs(n),vec3(5.0));
	w/=dot(w,vec3(1.));
	vec3 q=p*.45;
	q.y+=q.x*.13+q.z*.07;
	vec4 a=texture(gesso,q.zy)*w.x+texture(gesso,q.xz)*w.y+texture(gesso,q.xy)*w.z;
	vec4 b=texture(gesso,q.zy*.24)*w.x+texture(gesso,q.xz*.24)*w.y+texture(gesso,q.xy*.24)*w.z;
	float strata=a.g*.26+b.g*.3+b.r*.5+a.b*.1;
	vec3 stone=mix(vec3(.082,.099,.145),vec3(.48,.45,.38),smoothstep(.14,.92,strata));
	stone+=vec3(.12,.113,.085)*smoothstep(.75,.815,a.g*.5+b.g*.5);
	float moss=n.y+.8*(a.a-.5)+.7*(b.r-.5)+.32*(a.b-.5);
	stone=mix(stone,mix(vec3(.065,.112,.019),vec3(.36,.415,.078),a.r),smoothstep(.68,.82,moss)*smoothstep(.05,.6,p.y));
	stone*=mix(.46,1.,smoothstep(-.15,.34,p.y))*mix(.6,1.15,smoothstep(-.5,.75,n.y));
	stone=mix(stone,vec3(.85,.9,.95),smoothstep(snow_band.x,snow_band.y,p.y+6.*a.a+9.*b.g+7.*n.y));
	ALBEDO=stone*(.82+a.b*.36);
	ROUGHNESS=.93;
	NORMAL=normalize(NORMAL+vec3(a.gb-.5,0.)*.23);
}
