shader_type spatial;
#include "res://sky/wind.gdshaderinc"
render_mode cull_disabled, diffuse_lambert_wrap;

void vertex(){
    vec3 rest=VERTEX;
    float knot=UV.y;
    float edge=UV.x-.5;
    float t=AIR_TIME*2.7+MODEL_MATRIX[3].x*.14+COLOR.r*7.;
    float phase=knot*10.-t;
    float flap=sin(phase);
    float gust=1.+.32*sin(t*.52);
    float m=knot*COLOR.g;
    vec3 wind=normalize(transpose(mat3(MODEL_MATRIX))*(BREEZE+vec3(.001,0.,0.)));
    VERTEX+=wind*m*clamp(length(BREEZE),.4,1.22)*(1.64*gust+.51*flap+.18*sin(phase*2.1+edge));
    VERTEX.z+=m*(.04+.13*cos(phase*1.3+edge*3.))+.045*sin(edge*11.+phase*.42)*sin(knot*3.14);
    // Reduce the component of wind that blows a pennant into the stone.
    // Outer yards flank the columns along X. Inner pennants face ±Z.
    vec3 out_axis=abs(rest.x)>5.0 ? vec3(sign(rest.x),0.,0.) : vec3(0.,0.,sign(rest.z));
    float toward=max(0.,dot(rest-VERTEX,out_axis));
    float room=abs(rest.x)>5.0 ? .24 : .27;
    VERTEX+=out_axis*(toward-room*tanh(toward/room));
    VERTEX.y+=m*(.42*gust+.18*sin(phase+1.2)+edge*.29*cos(phase));
    NORMAL=normalize(vec3(-m*.55*cos(phase*1.3+edge*3.)-.47*cos(edge*11.+phase*.42)*sin(knot*3.14),-.37*m*sin(phase),1.));
}

void fragment(){
    float x=abs(UV.x-.5)*2.;
    float y=UV.y;
    vec2 thread=UV*vec2(83.,640.);
    float aa=1.-smoothstep(.05,.9,length(fwidth(thread)));
    float weft=1.+.06*aa*(sin(thread.x*6.28)+sin(thread.y*6.28));
    vec3 dye = mix(vec3(.002,.067,.081),vec3(.012,.324,.315),.36+y*.54);
    float diamond=abs((y-.74)*9.)+x;
    float trim=min(min(abs(x-.885)-.045,abs(diamond-.74)-.086),abs(y-.15)*10.-.044);
    trim=min(trim,diamond-.29);
    trim=min(trim,abs(y-.095)*10.-.115);
    float w=max(.01,fwidth(trim));
    dye=mix(dye, vec3(1.,.67,.17),1.-smoothstep(-w,w,trim));
    ALBEDO=dye*weft*(.76+.24*abs(NORMAL.z));
    BACKLIGHT=dye*.32;
    ROUGHNESS=.83;
    if(!FRONT_FACING){ NORMAL=-NORMAL; }
}
