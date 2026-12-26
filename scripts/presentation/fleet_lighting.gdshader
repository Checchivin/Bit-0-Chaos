shader_type canvas_item;
render_mode unshaded;

uniform vec4 rim : source_color;
uniform vec4 trim : source_color;
uniform int era;

// Each pose occupies a square in a horizontal strip. Keep the lighting inside
// its own frame, especially on the small separated parts of the chaos fleet.
void fragment() {
	vec2 uv = UV;
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	float side = 1.0 / pixel.y;
	vec2 local = mod(floor(uv / pixel), side);
	vec2 dx = vec2(pixel.x, 0.0);
	vec2 dy = vec2(0.0, pixel.y);
	float left = local.x < 1.0 ? 0.0 : texture(TEXTURE, uv - dx).a;
	float right = local.x >= side-1.0 ? 0.0 : texture(TEXTURE, uv + dx).a;
	float top = local.y < 1.0 ? 0.0 : texture(TEXTURE, uv - dy).a;
	float bottom = local.y >= side-1.0 ? 0.0 : texture(TEXTURE, uv + dy).a;
	float edge = max(max(left, right), max(top, bottom));
	if (COLOR.a > 0.0) {
		float light = (1.0-top)*0.48 + (1.0-left)*0.22;
		vec3 highlight = mix(rim.rgb, vec3(1.0), 0.56);
		COLOR.rgb = mix(COLOR.rgb, highlight, light);
		if (era >= 5 && bottom == 0.0) {
			COLOR.rgb = mix(COLOR.rgb, rim.rgb, 0.63);
		}
		if (era == 6 && light > 0.0 && mod(local.x + local.y, 5.0) < 1.0) {
			COLOR.rgb = trim.rgb;
		}
	} else if (edge > 0.0 && era >= 4) {
		COLOR = vec4(rim.rgb, era == 4 ? 0.14 : 0.32);
	}
}
