shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void vertex() {
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	mat4 upright = mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0),
		vec4(cross(right, vec3(0.,1.,0.)), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * upright;
}

void fragment() {
	float h = 1.0 - UV.y;
	float drift = (.1 * h + .07 * sin(h * 8.0 - TIME * .9)) * h;
	float edge = abs(UV.x - .5 - drift) / (.045 + h * .31);
	float plume = (1.0 - smoothstep(.1, 1.0, edge)) * smoothstep(0.0,.07,h) * (1.0 - h);
	ALBEDO = vec3(.34,.32,.28);
	ALPHA = plume * (.15 + .07 * sin(h * 16.0 - TIME * 1.3));
}
