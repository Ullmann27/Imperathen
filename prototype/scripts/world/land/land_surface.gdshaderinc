// Shared ground of Valdora: the village ground, the streamed regional terrain,
// the backdrop hills and the far relief all build their albedo from these
// functions, so the surfaces continue into each other without a seam.
// Colours: textures and colour uniforms are declared source_color and vertex
// attributes carry weights only, never colours. The engine then does the
// colour-space handling itself in every renderer (Compatibility shades in the
// stored sRGB values and linearises ALBEDO afterwards; Forward+/Mobile
// linearise the inputs).
#include "res://scripts/world/village/valdora_land.gdshaderinc"

uniform sampler2D road_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D verge_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D verge_relief : repeat_enable, filter_linear_mipmap;
uniform float verge_uv_scale = 0.31;
// R moisture patches, G mottling, B ridged streaks (tools/world/landscape_textures.py).
uniform sampler2D macro_field : repeat_enable, filter_linear_mipmap;
uniform vec3 season_tint : source_color = vec3(1.0);
// Mean of verge_color: the distant ground keeps the hue of the near turf.
uniform vec3 verge_mean : source_color = vec3(0.376, 0.376, 0.227);
// Drier and fresher open land around the village, relative to the turf.
uniform vec3 dry_tint = vec3(1.10, 1.00, 0.80);
uniform vec3 fresh_tint = vec3(0.84, 0.97, 0.88);
// Haze: the environment's fog, written by the shader so that high, distant
// relief can stay readable above the valley haze (linear RGB).
uniform vec3 haze_color = vec3(0.5, 0.6, 0.65);
uniform float haze_density = 0.0;
uniform float haze_height = 0.0;
uniform float haze_height_density = 0.0;
uniform float haze_cap = 1.0;

// Quarter turn used to decorrelate noise octaves and the second turf copy.
const mat2 LAND_TURN = mat2(vec2(.8, .6), vec2(-.6, .8));

// Hash and value noise without trigonometry: no stripes or lattice that the
// eye could follow across a meadow. p in metres (world xz).
float land_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float land_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(land_hash(i), land_hash(i + vec2(1.0, 0.0)), u.x),
		mix(land_hash(i + vec2(0.0, 1.0)), land_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Small-scale unevenness of the ground, about -.25 .. .25.
float land_grain(vec2 p) {
	return (land_noise(p * .62) - .5) * .30 + (land_noise(LAND_TURN * p * 2.1 + 4.3) - .5) * .13
		+ (land_noise(p * 5.3 + 9.1) - .5) * .065;
}

// Turf without a visible repeat: a second copy of the texture, turned and
// shifted, takes over in irregular patches a few tiles wide.
float land_turf_blend(vec2 p) {
	return smoothstep(.36, .64, land_noise(LAND_TURN * p * .21 + vec2(3.7, 1.9)));
}

vec2 land_turf_uv2(vec2 uv) {
	return LAND_TURN * uv * 1.07 + vec2(.31, .57);
}

vec3 land_turf_color(vec2 uv, float blend) {
	return mix(texture(verge_color, uv).rgb, texture(verge_color, land_turf_uv2(uv)).rgb, blend);
}

// Relief layout RG = normal xy, B = roughness; the turned copy's normal is
// turned back so the light falls the same way on both.
vec3 land_turf_relief(vec2 uv, float blend) {
	vec3 a = texture(verge_relief, uv).rgb;
	vec3 b = texture(verge_relief, land_turf_uv2(uv)).rgb;
	b.rg = transpose(LAND_TURN) * (b.rg * 2.0 - 1.0) * .5 + .5;
	return mix(a, b, blend);
}

// Two scales of the macro field; .xyz = large, the fine one in land_fine().
vec3 land_macro(vec2 p) {
	return texture(macro_field, p * .0037).rgb;
}

vec3 land_fine(vec2 p) {
	return texture(macro_field, mat2(vec2(.8, .6), vec2(-.6, .8)) * p * .021).rgb;
}

// Tint of the open land: 1 inside the village, patchy meadow beyond it.
vec3 land_open_tint(vec2 p, vec3 large, vec3 fine) {
	float away = smoothstep(55.0, 170.0, max(abs(p.x), abs(p.y + 15.0)));
	float moisture = large.r * .62 + fine.r * .38;
	vec3 tint = mix(dry_tint, fresh_tint, smoothstep(.22, .78, moisture)) * (.84 + .32 * fine.g);
	return mix(vec3(1.0), tint, away);
}

// Light and dark patches of the sward, irregular and 5-40 m across.
float land_patches(vec2 p) {
	return (land_noise(LAND_TURN * p * .043) - .5) * 1.3 + (land_noise(p * .13 + 7.1) - .5) * .7;
}

// Turf as the village verge draws it. sod = land_turf_color(p * verge_uv_scale, ...).
vec3 land_meadow(vec3 sod, vec2 p, float grain, vec3 large, vec3 fine) {
	return sod * season_tint * (.88 + .22 * land_patches(p) + grain * .19) * land_open_tint(p, large, fine);
}

vec2 land_road_uv(vec2 p) {
	return mat2(vec2(.97, .24), vec2(-.24, .97)) * p * .42;
}

// Cover of high and steep land, the same on streamed terrain and far
// relief: wooded foothills, a ragged treeline, bare rock, snow above the
// seasonal snow line. h = height in metres, slope = 1 - normal.y.
uniform vec3 forest_color : source_color = vec3(0.118, 0.176, 0.098);
uniform vec3 rock_color : source_color = vec3(0.47, 0.45, 0.42);
uniform vec3 snow_color : source_color = vec3(0.90, 0.92, 0.95);
uniform float snowline = 2300.0;

vec3 land_wide(vec2 p) {
	return texture(macro_field, p * .00041).rgb;
}

// 0 open land .. 1 wooded: foothills from about 150 m up to the treeline.
float land_wooded(float h, vec3 wide) {
	return smoothstep(150.0, 420.0, h + 160.0 * (wide.r - .5)) * (1.0 - smoothstep(1450.0, 1850.0, h + 420.0 * (wide.b - .5)));
}

// floor_shown: share of the wood that the caller already draws as a textured
// forest floor up close (0 on the far relief); the flat canopy tint recedes there.
vec4 land_cover(vec3 ground, vec2 p, float h, float slope, float floor_shown) {
	if (h < 60.0) {
		return vec4(ground, 0.0);
	}
	vec3 wide = land_wide(p);
	float wooded = land_wooded(h, wide);
	ground = mix(ground, forest_color * season_tint * (.8 + .5 * wide.g), wooded * (.55 + .45 * smoothstep(.02, .10, slope)) * (1.0 - .8 * floor_shown));
	float bare = max(smoothstep(.30, .52, slope + .12 * (wide.b - .5)) * step(420.0, h), smoothstep(1500.0, 1950.0, h + 420.0 * (wide.b - .5)));
	ground = mix(ground, rock_color * (.82 + .36 * wide.g), bare);
	float snow = smoothstep(snowline - 160.0, snowline + 260.0, h + 380.0 * (wide.r - .5)) * (1.0 - .55 * smoothstep(.45, .7, slope));
	return vec4(mix(ground, snow_color, snow), snow);
}

// Lying weather snow (local_weather.gd snow_cover): closed on flat ground,
// patchy while it builds up or thaws, shed by steep faces; trodden tracks
// turn to grey slush. Returns colour and the lying share (for roughness).
vec4 land_snow(vec3 base, vec2 p, float cover, float slope, float wear, vec3 fine) {
	if (cover <= .001) {
		return vec4(base, 0.0);
	}
	float patchy = land_noise(p * .11) * .6 + fine.r * .4;
	float lie = smoothstep(1.0 - cover - .08, 1.0 - cover + .08, patchy);
	lie = max(lie, smoothstep(.88, 1.0, cover));
	lie *= 1.0 - smoothstep(.30, .50, slope);
	vec3 snow = mix(snow_color * (.95 + .08 * fine.g), vec3(.56, .53, .50), wear * .75);
	return vec4(mix(base, snow, lie), lie);
}

// view_vertex = VERTEX in fragment(); clear = 0 valley floor .. 1 high relief.
vec4 land_haze(vec3 view_vertex, float world_y, float clear) {
	float amount = 1.0 - exp(-length(view_vertex) * haze_density);
	if (abs(haze_height_density) >= 0.0001) {
		amount = max(amount, 1.0 - exp(min(0.0, (world_y - haze_height) * haze_height_density)));
	}
	return vec4(haze_color, mix(amount, min(amount, haze_cap), clear));
}
