shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Each native instance starts at an exact static roof/terrain hit.
// No packed custom-data buffer; small, bounded displacement in local space.
uniform float fixed_time=-1.0;
uniform float intensity=0.0;
uniform float wind=1.0;
// Share of the precipitation that falls as snow (local_weather.gd snow_share):
// the streak becomes a slow, drifting flake. Sway stays within 0.3 m.
uniform float snow=0.0;
varying float fall_height;
void vertex() {
	float t=fixed_time>=0.0?fixed_time:TIME;
	vec3 at=MODEL_MATRIX[3].xyz;
	float phase=fract(sin(dot(at.xz,vec2(12.9898,78.233)))*43758.5453);
	float speed=mix(mix(.64,1.1,intensity),.11,snow);
	fall_height=9.0-fract(t*speed+phase)*9.0;
	VERTEX.y*=mix(1.0,.13,snow);
	VERTEX.x*=mix(1.0,1.7,snow);
	VERTEX.y+=fall_height;
	VERTEX.x+=VERTEX.y*.012*wind*(1.0-snow);
	VERTEX.x+=snow*.3*sin(t*1.3+phase*6.2832);
	VERTEX.z+=snow*.2*sin(t*.9+phase*4.1);
}
void fragment() {
	ALBEDO=mix(vec3(.53,.65,.76),vec3(.94,.95,.97),snow);
	ALPHA=mix(.34,.85,snow)*intensity*smoothstep(.0,.25,fall_height);
}
