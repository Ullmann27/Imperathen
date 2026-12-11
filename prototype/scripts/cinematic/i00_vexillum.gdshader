shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float wind_seconds = 0.0;
uniform float wind_phase = 0.0;
uniform bool use_atlas = false;
uniform sampler2D textile_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cloth_dye : source_color = vec4(0.52,0.105,0.085,1.0);

void vertex() {
	float v = clamp(UV.y,0.0,1.1);
	float a = 6.28318530718*(0.60*wind_seconds+1.10*UV.x)+3.6*v+wind_phase;
	float b = 6.28318530718*(1.25*wind_seconds-0.80*UV.x)+5.0*v+wind_phase;
	float fold = 0.09+0.075*sin(a)+0.028*sin(b);
	VERTEX.z += v*v*fold;
	float du = v*v*(0.075*6.28318530718*1.10*cos(a)-0.028*6.28318530718*0.80*cos(b));
	float dv = 2.0*v*fold+v*v*(0.075*3.6*cos(a)+0.028*5.0*cos(b));
	NORMAL = normalize(vec3(-du/0.68,dv/0.68,1.0));
}

void fragment() {
	vec2 p = UV;
	// A camp standard is plain dyed linen. The painted wreath, hem, fold wear
	// and dirt come from the baked atlas; without it the cloth stays plain
	// rather than showing an invented ornament.
	vec3 dye = cloth_dye.rgb;
	if (use_atlas) { dye = texture(textile_atlas,clamp(p,vec2(0.0),vec2(1.0))).rgb; }
	float pixel_weave = max(fwidth(p.x),fwidth(p.y))*125.0;
	float weave = sin(p.x*785.39816)*sin(p.y*785.39816);
	float yarn = weave*(1.0-smoothstep(0.35,1.0,pixel_weave));
	float mottling = sin(p.x*46.0+p.y*26.0)*sin(p.x*28.0-p.y*37.0);
	if (p.y > 1.0) {
		// Fringe: the knotted warp ends of the same cloth, darker towards the
		// tips where they drag through camp dirt.
		vec3 hem = use_atlas ? texture(textile_atlas,vec2(clamp(p.x,0.0,1.0),0.985)).rgb : cloth_dye.rgb;
		float uneven = fract(sin(floor(p.x*72.0)*12.9898)*43758.5453);
		dye = hem*(0.86+0.14*uneven)*mix(1.0,0.72,clamp((p.y-1.0)/0.10,0.0,1.0));
		yarn = 0.0;
	}
	// The atlas already carries its own weave and dye variation.
	ALBEDO = use_atlas ? dye*(0.97+0.03*yarn) : dye*(0.88+0.065*yarn+0.05*mottling);
	ROUGHNESS = clamp(0.90+0.04*yarn-0.03*mottling,0.84,0.96);
	// Unbleached linen has no sheen.
	SPECULAR = 0.12;
}
