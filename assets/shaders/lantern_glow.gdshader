shader_type canvas_item;

// Warm breathing radial amber lantern halo / golden sunbeam glow.
// Designed for ColorRect overlays with mouse_filter = IGNORE.

uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.28, 0.42);
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.35;
uniform float pulse_amount : hint_range(0.0, 0.4) = 0.16;
uniform float phase_offset : hint_range(0.0, 6.283) = 0.0;
uniform float softness : hint_range(0.5, 4.0) = 2.1;
uniform float reduced_motion : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float r = length(centered);
	float falloff = clamp(1.0 - r, 0.0, 1.0);
	float radial = pow(falloff, softness);

	float pulse = 1.0;
	if (reduced_motion < 0.5) {
		pulse = 1.0 + sin(TIME * pulse_speed + phase_offset) * pulse_amount;
	}

	float core = pow(falloff, softness * 2.4) * 0.45;
	float alpha = clamp((radial + core) * glow_color.a * pulse, 0.0, 0.85);
	vec3 col = mix(glow_color.rgb, vec3(1.0, 0.96, 0.82), core);
	COLOR = vec4(col, alpha);
}
