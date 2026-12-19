shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform float age;
uniform bool ground;
uniform sampler2D gesso : repeat_enable, filter_linear_mipmap;
varying float distance_gain;

void vertex() {
	// Expand each pair across its projected tangent, keeping the depth of
	// the actual discharge. Negative radii mark the diffuse endpoint glows.
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
	vec3 direction = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec2 tangent = direction.xy - p.xy * direction.z / min(p.z, -.01);
	vec2 across = vec2(-tangent.y, tangent.x) / max(.001, length(tangent));
	vec2 aspect = ground && UV2.y > .5 ? vec2(1., .7) : vec2(1., .53);
	// A distant fork still needs a bright core after temporal antialiasing.
	float pixel = abs(p.z) * 2. / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float width = max(UV2.x, 10. * pixel * UV2.y);
	distance_gain = smoothstep(350., 930., length(p));
	p.xy += UV2.x < 0. ? UV * (-UV2.x) * aspect : across * UV.x * width;
	POSITION = PROJECTION_MATRIX * vec4(p, 1.);
}

void fragment() {
	bool glow = UV2.x < 0.;
	float along = glow ? UV2.y : UV.y;
	float travel = ground ? .24 : .49;
	float leader = 1. - smoothstep(age, age + .12, travel * along);
	float stroke = smoothstep(travel - .10, travel + .05, age + .09 * along);
	float tail = 1. - smoothstep(travel + .06, 1., age);
	float energy = leader * (.42 + .58 * stroke) * tail;
	float peak = 2.4;
	if (glow) {
		vec2 uv = UV * vec2(.31, .17) + vec2(.43, .61) * along;
		float billow = texture(gesso, uv).r * .65 + texture(gesso, uv * 2.3).a * .35;
		float r = length(UV) * (1.32 - .94 * billow);
		float edge = 1. - smoothstep(.65, 1., length(UV));
		ALBEDO = vec3(.46, .57, 1.) * edge * (exp(-4. * r) + .72 * exp(-10. * r));
	} else {
		// Widen the core inside the ribbon. Keep thin forks softer than the
		// main channel to avoid dark speckles from temporal antialiasing.
		float r = abs(UV.x);
		float channel = smoothstep(.65, 1., UV2.y);
		r *= 1. - mix(.72, ground ? .48 : .68, channel) * distance_gain * (1. - r);
		energy *= 1. + distance_gain * (1. - energy);
		float distant_peak = mix(1.45, ground ? 4.0 : 4.6, channel);
		peak = mix(peak, distant_peak, distance_gain);
		float core = 1. - smoothstep(.036, .13, r);
		vec3 plasma = vec3(.28, .47, 1.) * (exp(-4.5 * r) + 2. * exp(-12. * r));
		ALBEDO = (vec3(5.6, 6., 7.) * core + plasma) * UV2.y;
	}
	// Bound the brightness where distant forks overlap in the same pixels.
	float radiance = max(ALBEDO.b, .001);
	ALBEDO *= peak / radiance;
	ALPHA = energy * (1. - exp(-radiance * .42));
}
