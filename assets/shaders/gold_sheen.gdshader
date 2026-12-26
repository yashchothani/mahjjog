shader_type canvas_item;

// Metallic gold diagonal sheen sweep + subtle glossy jewel top highlight.
// 100% GL Compatibility safe for Android OpenGL ES 3.0.

uniform float speed : hint_range(0.1, 2.0) = 0.42;
uniform float pause_ratio : hint_range(1.0, 6.0) = 3.2;
uniform float band_width : hint_range(0.05, 0.45) = 0.16;
uniform float sheen_strength : hint_range(0.0, 0.8) = 0.34;
uniform float top_gloss : hint_range(0.0, 0.4) = 0.14;
uniform vec4 sheen_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a < 0.01) {
		COLOR = base;
	} else {
		// Glossy emerald-jewel top specular rim
		float top_curve = smoothstep(0.42, 0.0, UV.y) * top_gloss;

		// Periodic diagonal gold specular sweep
		float sheen = 0.0;
		if (reduced_motion < 0.5) {
			float cycle = fract(TIME * speed / pause_ratio) * pause_ratio;
			float sweep_pos = cycle * 1.65 - 0.35;
			float diag = UV.x + (1.0 - UV.y) * 0.38;
			float dist = abs(diag - sweep_pos);
			sheen = smoothstep(band_width, 0.0, dist) * sheen_strength;
			// Softly fade outside active pass
			sheen *= step(cycle, 1.15);
		}

		vec3 lit = base.rgb + sheen_color.rgb * (sheen + top_curve);
		COLOR = vec4(lit, base.a);
	}
}
