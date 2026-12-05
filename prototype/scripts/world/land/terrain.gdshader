shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Streamed regional ground and backdrop hills. Vertex COLOR carries weights:
// r scrub cover of raised relief, g bare stone, b shade variation.
#include "res://scripts/world/land/land_surface.gdshaderinc"

uniform sampler2D scree_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D scree_relief : repeat_enable, filter_linear_mipmap;
uniform float scree_uv_scale = 0.043;
uniform bool scree_pbr = false;
uniform vec3 scrub_tint = vec3(0.72, 0.86, 0.74);
uniform vec3 stone_tint : source_color = vec3(0.86, 0.80, 0.68);
uniform float relief_strength = 0.75;
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform float snow_cover : hint_range(0.0,1.0) = 0.0;
// Forest floor under the wooded slopes (CC0 source bank); off without it.
uniform sampler2D litter_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_relief : repeat_enable, filter_linear_mipmap;
uniform float litter_uv_scale = 0.476;
uniform bool has_litter = false;
varying vec3 land_position;
varying vec3 land_normal;

void vertex() {
	land_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	land_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Ground meshes carry no tangents; x-aligned like the village plane.
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec2 p = land_position.xz;
	float distance_m = length(VERTEX);
	float grain = land_grain(p);
	vec3 large = land_macro(p);
	vec3 fine = land_fine(p);
	vec2 vuv = p * verge_uv_scale;
	float turn = land_turf_blend(p);
	// Beyond the reach of the fine texture the turf settles on its mean and
	// the patch pattern carries the surface (no visible tiling).
	float close_up = 1.0 - smoothstep(45.0, 150.0, distance_m);
	vec3 sod = mix(verge_mean * (.9 + .2 * fine.g), land_turf_color(vuv, turn), close_up);
	vec3 ground = land_meadow(sod, p, grain * close_up, large, fine);
	ground = mix(ground, ground * scrub_tint * (1.0 - .24 * COLOR.b), COLOR.r);
	// Leaf litter under the wood, where the near texture can show it.
	float litter = 0.0;
	vec2 luv = p * litter_uv_scale;
	if (has_litter) {
		litter = land_wooded(land_position.y, land_wide(p)) * close_up * smoothstep(.25, .55, fine.r * .5 + land_noise(p * .09) * .5 + .2);
		ground = mix(ground, texture(litter_color, luv).rgb * season_tint * (.86 + .28 * fine.g), litter);
	}
	// Steep faces and high ground break into scree and bedrock.
	float slope = 1.0 - normalize(land_normal).y;
	float rocky = smoothstep(.17, .33, slope + (fine.b - .5) * .10 + (large.b - .5) * .06);
	rocky = max(rocky, COLOR.g * (.55 + .45 * fine.b));
	vec3 rock = mix(texture(scree_color, p * scree_uv_scale).rgb, texture(scree_color, p * .19).rgb, .35 + .4 * close_up) * stone_tint;
	if (scree_pbr) {
		rock = texture(scree_color, p * scree_uv_scale).rgb * stone_tint;
	}
	ground = mix(ground, rock, rocky);
	float wear = land_track_wear(p, grain);
	vec2 ruv = land_road_uv(p);
	vec3 soil = mix(vec3(.6, .49, .34) * season_tint, texture(road_color, ruv).rgb, close_up);
	ALBEDO = land_cover(mix(ground, soil, wear), p, land_position.y, slope, litter * (1.0 - rocky)).rgb*(1.0-wetness*mix(.08,.24,wear));
	vec3 turf = land_turf_relief(vuv, turn);
	if (has_litter) {
		turf = mix(turf, texture(litter_relief, luv).rgb, litter);
	}
	vec3 surface = mix(turf, texture(road_relief, ruv).rgb, wear);
	if (scree_pbr) {
		surface = mix(surface, texture(scree_relief, p * scree_uv_scale).rgb, rocky * (1.0 - wear));
	}
	NORMAL_MAP = vec3(surface.rg, sqrt(max(.012, 1.0 - dot(surface.rg * 2.0 - 1.0, surface.rg * 2.0 - 1.0))) * .5 + .5);
	NORMAL_MAP_DEPTH = relief_strength * close_up * (1.0 - rocky * .6);
	ROUGHNESS = mix(.95, clamp(surface.b-wetness*(.12+.20*wear), .33, 1.0), close_up);
	vec4 lying = land_snow(ALBEDO, p, snow_cover, slope, wear, fine);
	ALBEDO = lying.rgb;
	ROUGHNESS = mix(ROUGHNESS, .8, lying.a);
	NORMAL_MAP_DEPTH *= 1.0 - .7 * lying.a;
	SPECULAR = mix(.12, .27, close_up);
	FOG = land_haze(VERTEX, land_position.y, 0.0);
}
