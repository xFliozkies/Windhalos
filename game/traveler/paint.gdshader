shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform vec3 trim:source_color=vec3(.04,.68,.65);
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 vec3 c=COLOR.rgb;
 if(c.r<.06 && c.g>.6 && c.b>.51)c=trim;
 float gold=smoothstep(.7,.9,c.r)*smoothstep(.64,.72,c.g)*(1.-smoothstep(.48,.6,c.b));
 float grain=sin(416.*p.y+sin(p.x*90.))*sin(p.z*360.+p.x*302.);
 ALBEDO=pow(c,vec3(2.2))*(.98+.028*grain);
 ROUGHNESS=.91-.44*gold;
 SPECULAR=.18; METALLIC=.43*gold;
 BACKLIGHT=ALBEDO*.085;
 EMISSION=ALBEDO*.075;
}
