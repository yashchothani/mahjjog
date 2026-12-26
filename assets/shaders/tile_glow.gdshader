shader_type canvas_item;

// Animated golden-emerald rim highlight for selected & hinted porcelain Mahjong tiles.

uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.34, 0.95);
uniform float pulse_speed : hint_range(0.5, 8.0) = 3.2;
uniform float rim_thickness : hint_range(0.02, 0.25) = 0.09;
uniform float glow_intensity : hint_range(0.0, 1.5) = 0.95;
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 d = min(UV, vec2(1.0) - UV);
	float edge_dist = min(d.x, d.y);
	float rim = smoothstep(rim_thickness, 0.0, edge_dist);

	float pulse = 1.0;
	float shimmer = 0.0;
	if (reduced_motion < 0.5) {
		pulse = 0.82 + 0.18 * sin(TIME * pulse_speed);
		float angle = atan(UV.y - 0.5, UV.x - 0.5);
		shimmer = 0.25 * (0.5 + 0.5 * sin(angle * 2.0 - TIME * 2.6));
	}

	float alpha = clamp(rim * (glow_intensity * pulse + shimmer * 0.35), 0.0, 1.0) * rim_color.a;
	vec3 col = mix(rim_color.rgb, vec3(1.0, 0.98, 0.86), shimmer * 0.55);
	COLOR = vec4(col, alpha);
}
