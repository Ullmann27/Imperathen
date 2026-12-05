shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Regional cart-track strips (regional_footpath.gd). Without snow this is the
// former StandardMaterial3D: track texture times vertex shade, alpha-faded
// edges. Under lying snow (local_weather.gd snow_cover) the tread turns into
// trodden grey-white snow; the darker ruts of the texture stay darker.
uniform sampler2D track_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float snow_cover : hint_range(0.0,1.0) = 0.0;
void fragment() {
	vec4 tex = texture(track_color, UV);
	vec3 earth = tex.rgb * COLOR.rgb;
	float light = smoothstep(.18, .55, dot(tex.rgb, vec3(.333)));
	vec3 trodden = mix(vec3(.50, .48, .46), vec3(.84, .85, .87), light) * COLOR.rgb;
	float lie = snow_cover * .9;
	ALBEDO = mix(earth, trodden, lie);
	ROUGHNESS = mix(.98, .82, lie);
	ALPHA = tex.a * COLOR.a;
}
