shader_type canvas_item;
render_mode unshaded;

// Restrict the early cabinets to a phosphor display, then two spot colors.
// Keep the luminance steps in the meter tracks, glyphs and disabled actions.
uniform int era = 0;

void fragment() {
	vec3 ink = COLOR.rgb;
	float peak = max(max(ink.r, ink.g), ink.b);
	float value = dot(ink, vec3(0.26, 0.55, 0.19));
	vec3 phosphor = vec3(0.92, 0.98, 0.96);
	if (era == 1 && peak - min(min(ink.r, ink.g), ink.b) > 0.13) {
		phosphor = ink.r > ink.b ? vec3(1.0, 0.62, 0.28) : vec3(0.29, 0.92, 0.84);
	}
	COLOR.rgb = phosphor * mix(value, peak, 0.56);
}
