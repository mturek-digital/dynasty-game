// Plac budowy: budynek z kostek „rośnie” od fundamentów – wszystko powyżej clip_height jest ukryte.
shader_type spatial;
render_mode cull_disabled;

instance uniform float clip_height = 0.0;
varying float local_y;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	if (local_y > clip_height) {
		discard;
	}
	ALBEDO = srgb_to_linear(COLOR.rgb);
	// świeżo budowana górna krawędź lekko jaśniejsza
	ALBEDO = mix(ALBEDO, ALBEDO * 1.35, smoothstep(clip_height - 0.08, clip_height, local_y));
	ROUGHNESS = 0.95;
}
