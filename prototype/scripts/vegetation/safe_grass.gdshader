shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Colour uses only authored local vertex attributes, not per-instance shader
// data. Wind (04.12.2026) moves only the upper blade in the mesh's own frame:
// CPU-baked grass cells carry a translation only, the roots never move and
// every vertex stays within WIND_TIP_MAX_M of its baked position, whatever
// the weather sets. Not yet confirmed on the physical Fold7.
uniform vec3 root_color : source_color = vec3(0.10,0.17,0.05);
uniform vec3 blade_color : source_color = vec3(0.25,0.39,0.11);
uniform vec3 tip_color : source_color = vec3(0.47,0.56,0.21);
uniform vec3 dry_color : source_color = vec3(0.66,0.58,0.31);
uniform vec3 season_tint : source_color = vec3(1.0);
uniform float dryness = 0.0;
// Lying weather snow (local_weather.gd snow_cover): blades sink into the
// cover by its depth, so short grass is buried and tall tufts poke out with
// lightly frosted tips. Sinking keeps the blade shape and its normals; a
// vertical squash flattened tufts into dark stars lying on the snow.
const float SNOW_DEPTH_M = 0.22;
uniform float snow_cover : hint_range(0.0,1.0) = 0.0;
// Same names as the desktop vegetation wind (vegetation_field.gd).
uniform float wind_time = -1.0;
uniform vec2 wind_direction = vec2(0.83, 0.56);
uniform float wind_strength = 1.0;
const float WIND_TIP_MAX_M = 0.12;
// wind_strength at which the tips reach the cap (a storm; ordinary weather about half).
const float WIND_FULL = 2.0;
varying vec3 tint;
varying float ao;

// Horizontal offset in metres of a blade vertex at world xz with height
// share h (0 root .. 1 tip). Gust fronts run downwind across the meadow, a
// lighter flutter crosses them. Length never exceeds WIND_TIP_MAX_M.
vec2 safe_grass_wind(vec2 at, float h, float t) {
	vec2 dir = length(wind_direction) > 0.0001 ? normalize(wind_direction) : vec2(1.0, 0.0);
	vec2 side = vec2(-dir.y, dir.x);
	float front = .6 * (sin(dot(at, dir) * .09 - t * 1.1) * .5 + .5)
		+ .4 * (sin(dot(at, side) * .031 + dot(at, dir) * .027 - t * .47) * .5 + .5);
	float flutter = sin(dot(at, vec2(1.7, 1.3)) + t * 3.1);
	vec2 offset = dir * (.3 + .7 * front) + side * flutter * .22;
	offset *= WIND_TIP_MAX_M * clamp(wind_strength / WIND_FULL, 0.0, 1.0) * h * h;
	float len = length(offset);
	return len > WIND_TIP_MAX_M ? offset * (WIND_TIP_MAX_M / len) : offset;
}

void vertex() {
	float h = clamp(COLOR.b,0.0,1.0);
	float shade = clamp(COLOR.g,0.0,1.0);
	vec3 green = mix(blade_color,tip_color,h*h)*mix(0.83,1.12,shade);
	vec3 c = mix(green,dry_color,clamp(dryness*(0.55+0.35*shade)*smoothstep(0.1,0.7,h),0.0,1.0));
	tint = mix(root_color,c,smoothstep(0.0,0.3,h))*season_tint;
	tint = mix(tint,vec3(.90, .92, .95),snow_cover*mix(.15,.45,h));
	VERTEX.y -= SNOW_DEPTH_M * snow_cover;
	ao = clamp(COLOR.a,0.0,1.0);
	float t = wind_time >= 0.0 ? wind_time : TIME;
	VERTEX.xz += safe_grass_wind(MODEL_MATRIX[3].xz + VERTEX.xz, h, t);
}
void fragment() {
	ALBEDO = tint*mix(0.5,1.0,ao);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.88;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
}
