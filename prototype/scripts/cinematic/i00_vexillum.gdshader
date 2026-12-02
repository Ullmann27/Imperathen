shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float wind_seconds = 0.0;
uniform float wind_phase = 0.0;
uniform bool use_atlas = false;
uniform sampler2D textile_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cloth_dye : source_color = vec4(0.52,0.105,0.085,1.0);
uniform vec4 ochre_thread : source_color = vec4(0.67,0.49,0.26,1.0);
uniform bool aquileia_linen = false;
uniform vec4 linen_dye : source_color = vec4(0.35,0.089,0.071,1.0);
uniform vec4 linen_thread : source_color = vec4(0.49,0.348,0.218,1.0);

float embroidered_line(float distance_to_seam, float thickness, vec2 p) {
	float smoothing = max(max(fwidth(p.x),fwidth(p.y)),0.0007);
	return 1.0-smoothstep(thickness,thickness+smoothing,distance_to_seam);
}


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
	float edge = min(min(p.x,1.0-p.x),min(p.y,1.0-p.y));
	float seam = (1.0-smoothstep(0.022,0.030,edge))*smoothstep(0.009,0.015,edge);
	float band = (1.0-smoothstep(0.064,0.075,edge))*smoothstep(0.045,0.052,edge);
	vec2 q = p-vec2(0.5,0.49);
	float radius = length(q);
	float ring = 1.0-smoothstep(0.010,0.016,abs(radius-0.17));
	float theta = atan(q.y,q.x);
	float petal = 1.0-smoothstep(0.006,0.015,abs(radius-(0.076+0.035*cos(8.0*theta))));
	float gold = max(max(seam,band),max(ring,petal)*(1.0-smoothstep(0.19,0.22,radius)));
	vec3 dye = mix(cloth_dye.rgb,ochre_thread.rgb,gold);
	if (use_atlas) { dye = texture(textile_atlas,clamp(p,vec2(0.0),vec2(1.0))).rgb; }
	if (p.y > 1.0) { dye = ochre_thread.rgb*0.88; }
	float pixel_weave = max(fwidth(p.x),fwidth(p.y))*125.0;
	float weave = sin(p.x*785.39816)*sin(p.y*785.39816);
	float yarn = weave*(1.0-smoothstep(0.35,1.0,pixel_weave));
	float mottling = sin(p.x*46.0+p.y*26.0)*sin(p.x*28.0-p.y*37.0);
	ALBEDO = dye*(0.88+0.065*yarn+0.05*mottling);
	ROUGHNESS = clamp(0.77+0.07*yarn-0.07*mottling,0.60,0.91);
	SPECULAR = 0.32;
	if (aquileia_linen) {
		// A reconstruction, not a purported surviving standard of 58 BC.
		// A plain sewn border and restrained paired branches replace the
		// conspicuous medallion. The branch pattern reads from either side.
		float inner = step(0.05,edge) * step(p.y,0.94);
		float stitching = embroidered_line(abs(edge-0.034),0.0025,p);
		float running_stitch = mix(0.60,1.0,smoothstep(0.12,0.34,abs(sin((p.x+p.y)*395.0))));
		float stem_center = 0.111 + 0.66 * pow(p.y-0.40,2.0);
		float stem = embroidered_line(abs(abs(q.x)-stem_center),0.0022,p);
		float stem_span = smoothstep(0.27,0.30,p.y)*(1.0-smoothstep(0.63,0.66,p.y));
		float offset = abs(q.x)-stem_center;
		float leaf = abs(fract((p.y+offset*1.6)*23.0)-0.50);
		float leaf_span = smoothstep(0.001,0.007,offset)*(1.0-smoothstep(0.023,0.033,offset));
		float leaves = (1.0-smoothstep(0.065,0.105,leaf))*leaf_span;
		float device = clamp((stem+leaves)*stem_span*inner,0.0,1.0);
		float thread = max(stitching*running_stitch*0.68,device*0.66);
		vec3 linen = mix(linen_dye.rgb,linen_thread.rgb,thread);
		float rain_wick = smoothstep(0.56,1.04,p.y+0.065*sin(p.x*39.0));
		float grain = 0.92+0.085*yarn+0.045*mottling+0.025*sin(p.x*84.0+p.y*17.0);
		ALBEDO = linen * grain * (1.0-0.27*rain_wick);
		ROUGHNESS = clamp(0.88+0.045*yarn-0.12*rain_wick,0.70,0.94);
		SPECULAR = 0.22;
	}
}
