shader_type spatial;
#include "res://sky/wind.gdshaderinc"
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;
uniform float flex = 1.0;
global uniform vec4 forest_walker;
global uniform float forest_wet;
global uniform float highland_veil;
varying vec3 dye;

void vertex() {
    vec2 p = VERTEX.xz;
    float gust = sin(dot(p,vec2(0.62,0.27)) - AIR_TIME*2.0)
        + 0.42*sin(dot(p,vec2(1.9,-1.17)) - AIR_TIME*3.2);
    float tremor = sin(dot(p,vec2(4.9,2.1)) - AIR_TIME*4.1);
    float a = max(UV.x,0.0);
    float sway = flex * a * a * (0.048 + 0.061*gust + 0.014*tremor);
    if (flex < 0.35) {
        vec3 diff=VERTEX-forest_walker.xyz;
        float push=(1.-smoothstep(.18,forest_walker.w,length(diff)))*smoothstep(.03,.58,a);
        VERTEX.xz+=diff.xz*push;
        VERTEX.y-=push*.38;
    }
    VERTEX += BREEZE*sway+vec3(0.,-abs(sway)*0.18,0.012*tremor*flex*a);
    float climate = sin(dot(MODEL_MATRIX[3].xz,vec2(11.2,14.8)));
    dye = pow(COLOR.rgb, vec3(2.2)) * vec3(1.03+climate*0.08,1.0,1.0-climate*0.11);
}
void fragment() {
    if (!FRONT_FACING) NORMAL = -NORMAL;
    float vein = abs(UV.y-0.5);
    float marks = 1.0 - smoothstep(0.01,0.04+fwidth(UV.y),vein);
    marks *= 1.0-smoothstep(0.04,0.22,fwidth(UV.y));
    ALBEDO = dye * (1.-forest_wet*.19) * (0.46 + 0.1*marks);
    ROUGHNESS = 0.82 - forest_wet * .37;
    EMISSION = dye * vec3(.34,.48,.62) * highland_veil * smoothstep(.5,.9,UV.x);
    SPECULAR = 0.18;
    BACKLIGHT = dye * 0.048 * flex;
}
