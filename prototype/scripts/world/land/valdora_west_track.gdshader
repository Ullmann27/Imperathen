shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley;

uniform sampler2D trampled_earth : source_color, repeat_enable, filter_linear_mipmap;

float stone_pattern(vec2 p) {
	return fract(sin(dot(floor(p),vec2(127.1,311.7)))*43758.5453);
}

void fragment() {
	float grit = stone_pattern(UV*38.0);
	float verge = abs(UV2.x) + 0.13*(stone_pattern(UV*11.0)-0.5);
	float edge = 1.0-smoothstep(0.65,0.99,verge);
	float reach = smoothstep(0.001,0.025,UV2.y)*(1.0-smoothstep(0.964,1.0,UV2.y));
	ALBEDO = mix(vec3(0.20,0.133,0.075),texture(trampled_earth,UV).rgb,0.72) * (0.90+grit*0.14);
	ROUGHNESS = 0.97;
	SPECULAR = 0.05;
	ALPHA = edge * reach;
}
