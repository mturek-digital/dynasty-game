// Materiał kostek: kolor z wierzchołka + mgła wojny (chmury nad nieodkrytym terenem).
shader_type spatial;
render_mode cull_back;   // ściany kostek są przodem na zewnątrz (voxel_builder.gd)

global uniform sampler2D fog_tex : filter_linear, hint_default_white;
global uniform vec4 fog_rect;     // x0, z0, szerokość, głębokość mapy (m)
global uniform float snow;        // 0..1 – zima
global uniform float autumn;      // 0..1 – jesień (liście żółkną)

// Teren: górne ściany scalone w duże płaty, kolor kostki z tekstury (1 teksel = 1 kostka).
// Wierzchołki z alfą 0 biorą kolor z tekstury – wygląd identyczny, wielokrotnie mniej trójkątów.
uniform sampler2D cell_tex : filter_nearest_mipmap, repeat_disable;
uniform vec4 cell_rect = vec4(0.0, 0.0, 1.0, 1.0);   // x0, z0, szerokość, głębokość (m)
uniform bool use_cell = false;

varying vec3 wpos;
varying vec3 wnormal;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (use_cell && COLOR.a < 0.5) {
		base = texture(cell_tex, (wpos.xz - cell_rect.xy) / cell_rect.zw).rgb;
	}
	vec3 albedo = srgb_to_linear(base);
	// jesień: zielone kostki żółkną i czerwienieją
	float green = clamp((base.g - max(base.r, base.b)) * 4.0, 0.0, 1.0);
	float leafy = step(0.5, fract(sin(dot(floor(wpos.xz * 10.0), vec2(12.9, 78.2))) * 437.5));
	vec3 fall = srgb_to_linear(mix(vec3(0.85, 0.55, 0.15), vec3(0.75, 0.28, 0.12), leafy));
	albedo = mix(albedo, fall * (0.6 + base.g), green * autumn * 0.85);
	// zima: śnieg na górnych ścianach
	float up = smoothstep(0.6, 0.9, wnormal.y);
	float flake = noise(wpos.xz * 3.0) * 0.25;
	albedo = mix(albedo, vec3(0.92, 0.95, 1.0), clamp(up * (snow * 1.2 - flake), 0.0, 1.0));
	vec2 uv = (wpos.xz - fog_rect.xy) / max(fog_rect.zw, vec2(0.001));
	float outside = (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) ? 1.0 : 0.0;
	float seen = mix(texture(fog_tex, clamp(uv, vec2(0.0), vec2(1.0))).r, 1.0, outside);
	float fog = 1.0 - smoothstep(0.0, 1.0, seen);
	ALBEDO = albedo;
	if (fog > 0.002) {
		// chmury: kilka warstw szumu, powoli płyną (liczone tylko tam, gdzie jest mgła)
		vec2 q = wpos.xz * 0.35 + vec2(TIME * 0.04, TIME * 0.02);
		float n = noise(q) * 0.6 + noise(q * 2.3) * 0.3 + noise(q * 5.1) * 0.1;
		vec3 cloud = mix(vec3(0.72, 0.76, 0.84), vec3(0.97, 0.97, 0.99), n);
		ALBEDO = mix(albedo, cloud * 0.55, fog);
		EMISSION = cloud * 0.45 * fog;
	}
	ROUGHNESS = 0.95;
}
