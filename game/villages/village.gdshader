shader_type spatial;
render_mode cull_disabled;
uniform sampler2D gesso : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;
varying vec3 face;

void vertex() {
	local = VERTEX;
	face = NORMAL;
}

void fragment() {
	// A horizontal top cap viewed from below would seal the bell well.
	if (!FRONT_FACING && face.y > .999) discard;
	// Project along the dominant wall axis so courses meet at corners.
	float u = abs(face.x) > abs(face.z) ? local.z : local.x;
	vec2 plane = vec2(u,local.y);
	vec2 grain_uv = abs(face.y) > .95 ? local.xz : plane;
	vec4 brush = texture(gesso,grain_uv*.38);
	float grain = texture(gesso,grain_uv*vec2(1.4,.12)).g;
	vec3 paint = COLOR.rgb;
	float metal = UV.x;
	float glow = UV.y;
	bool wood = paint.r > 1.6*paint.g && metal < .1 && glow < .01;
	bool masonry = abs(paint.r-paint.g)<.045 && paint.r<.38 && metal<.1;
	bool tiles = face.y>.26 && face.y<.94 && local.y>2. && metal<.1;
	vec2 course = plane * (tiles ? vec2(2.7,4.8) : vec2(1.6,3.6));
	course += .065*(brush.rg-.5);
	vec2 aa = fwidth(course);
	course.x += .5*mod(floor(course.y),2.);
	vec2 edge = abs(fract(course)-.5);
	vec2 joint = smoothstep(vec2(.44)-aa*.5,vec2(.49)+aa*.5,edge);
	float relief = max(joint.x,joint.y)*(1.-smoothstep(.22,.75,max(aa.x,aa.y)));
	if (tiles || (masonry && abs(face.y)<.4)) {
		float tint = fract(dot(floor(course),vec2(.618,.413)));
		paint *= (1.-.46*relief)*(.88+.22*tint);
	} else if (wood) {
		paint *= .68+.64*grain;
	}
	paint *= (.76+.32*brush.r+.18*brush.a)*mix(.61,1.,smoothstep(.0,.65,local.y));
	ALBEDO = paint*(1.-.55*clamp(glow,0.,1.));
	EMISSION = COLOR.rgb*glow*.56;
	METALLIC = metal;
	ROUGHNESS = clamp(.86-.64*metal-.28*glow+.12*(brush.b-.5),.24,.96);
	NORMAL = normalize(NORMAL+(brush.rgb-.5)*.09);
}
