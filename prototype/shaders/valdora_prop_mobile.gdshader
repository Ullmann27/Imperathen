shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// Opt-in material candidate for baked, opaque static props.
// Requires actual albedo, tangent-space normal and linear ORM textures.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint_color : source_color = vec3(1.0);
uniform vec3 dirt_color : source_color = vec3(0.24, 0.19, 0.14);
uniform float base_local_y = 0.0;
uniform float dirt_height_m : hint_range(0.001, 1.5) = 0.25;
uniform float dirt_strength : hint_range(0.0, 1.0) = 0.0;
uniform float macro_scale : hint_range(0.01, 2.0) = 0.35;
uniform float macro_strength : hint_range(0.0, 0.5) = 0.10;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform bool exposed_to_rain = false;
// glTF COLOR_0 is already linear; opt in only for verified authored masks.
uniform bool use_vertex_color = false;
varying vec3 world_pos;
varying vec3 world_normal;
varying float local_height;

float hash12(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local_height = VERTEX.y - base_local_y;
}
void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * tint_color;
	base *= use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 orm = texture(orm_tex, UV).rgb;
	float macro = value_noise(world_pos.xz * macro_scale + vec2(world_pos.y * 0.13));
	base *= 1.0 + (macro * 2.0 - 1.0) * macro_strength;
	float dirt = (1.0 - smoothstep(0.0, max(0.001, dirt_height_m), max(local_height, 0.0))) * dirt_strength;
	base = mix(base, dirt_color, dirt);
	float rough = mix(orm.g, max(orm.g, 0.88), dirt);
	float metal = orm.b * (1.0 - dirt * 0.5);
	float wet = 0.0;
	if (exposed_to_rain) {
		float up = smoothstep(0.55, 0.95, normalize(world_normal).y);
		wet = wetness * up * smoothstep(0.35, 0.72, macro);
	}
	ALBEDO = base * (1.0 - 0.22 * wet);
	ROUGHNESS = clamp(mix(rough, min(rough, 0.19), wet), 0.05, 1.0);
	METALLIC = clamp(metal, 0.0, 1.0);
	AO = mix(1.0, orm.r, ao_strength);
	AO_LIGHT_AFFECT = 0.15;
	// Godot expects the encoded 0..1 tangent-space normal map, not a signed vector.
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - wet * 0.25);
}
