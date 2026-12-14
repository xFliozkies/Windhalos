shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 stone;
varying vec3 nrm;

float dust(vec3 p) {
    p=fract(p*vec3(.1327,.1231,.1013));
    p+=dot(p,p.zxy+31.47);
    return fract((p.x+p.z)*p.y);
}
float pigment(vec3 q) {
    vec3 p=floor(q), f=fract(q);
    f=f*f*(3.0-2.0*f);
    vec2 v=vec2(0.,1.);
    return mix(mix(mix(dust(p),dust(p+v.yxx),f.x),mix(dust(p+v.xyx),dust(p+v.yyx),f.x),f.y),
               mix(mix(dust(p+v.xxy),dust(p+v.yxy),f.x),mix(dust(p+v.xyy),dust(p+v.yyy),f.x),f.y),f.z);
}

void vertex(){
    stone = VERTEX;
    nrm = NORMAL;
}

void fragment(){
    float metal = UV.x;
    float lit = UV.y;
    float p= pigment(stone*vec3(4.,2.,5.));
    float a= pigment(stone*vec3(45.,20.,45.));
    float b= pigment(stone*vec3(144.,184.,154.));
    float f= pigment(stone*vec3(1.5,.8,1.5));
    float dirt=.5*f+.3*p+.2*a;
    float wear=smoothstep(.53,.74,dirt-.09*nrm.y);
    vec3 paint=COLOR.rgb*(.448+.36*f+.24*p+.18*a+.12*b);
    vec3 patina=mix(vec3(.145,.105,.050),vec3(.026,.184,.143),step(.15,metal));
    paint=mix(paint,patina,wear*.74);
    float moss=smoothstep(.58,.684,.58*dirt+.27*a+.15*b+nrm.y*.06-.21*max(0.,stone.y-.35));
    paint=mix(paint,vec3(.13,.19,.034)*(.5+a),moss);
    paint*=.68+.32*smoothstep(.0,.6,stone.y);
    paint*=1.-.45*smoothstep(.74,.88,.5*b+.5*a);
    ALBEDO=paint*(.73+.19*metal);
    EMISSION=COLOR.rgb*lit*1.26;
    METALLIC=metal*(1.-wear);
    ROUGHNESS=clamp(.83-.81*metal+.17*(a-.5)+.22*wear,.22,.96);
    NORMAL=normalize(NORMAL+vec3(a-.5,p-.5,b-.5)*.085);
}
