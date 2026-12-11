shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D impostor_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut = 0.5;
uniform vec3 season_tint : source_color = vec3(1.0);
uniform vec3 autumn_color : source_color = vec3(0.74,0.50,0.17);
uniform float autumn = 0.0;
uniform float leaf_presence = 1.0;
// Leafless crowns (winter) read from afar as a thin grey-brown haze of twigs
// with a few dry leaves left, not as a full autumn-coloured crown.
uniform vec3 twig_color : source_color = vec3(0.36, 0.32, 0.27);
void fragment() {
	vec4 tex = texture(impostor_albedo,UV);
	vec3 c = tex.rgb*season_tint;
	c = mix(c,autumn_color*(0.5+0.9*tex.g),clamp(autumn,0.0,1.0)*smoothstep(0.08,0.2,tex.g-tex.r));
	float leafy = step(tex.r,tex.g);
	c = mix(c,twig_color*(0.8+0.5*tex.g),leafy*(1.0-clamp(leaf_presence,0.0,1.0))*0.8);
	float thin = step(fract(sin(dot(floor(UV*384.0),vec2(12.9898,78.233)))*43758.5453),mix(0.4,1.0,leaf_presence));
	ALBEDO = c;
	ALPHA = tex.a*mix(1.0,(0.75+0.25*leaf_presence)*thin,leafy);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
