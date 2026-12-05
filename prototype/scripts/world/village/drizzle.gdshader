shader_type spatial;
// Lit (not unshaded): drops and flakes darken at night and under cloud
// like everything else instead of glowing.
render_mode cull_disabled, shadows_disabled, depth_draw_never;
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
	// Face the camera around the vertical axis (local space, no billboard
	// matrix): an edge-on streak or flake would vanish.
	vec3 to_eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
	vec2 across=normalize(vec2(-to_eye.z,to_eye.x)+vec2(.0001,0.0));
	float side=VERTEX.x*mix(1.0,1.35,snow);
	VERTEX.x=across.x*side;
	VERTEX.z=across.y*side;
	VERTEX.y*=mix(1.0,.077,snow);
	VERTEX.y+=fall_height;
	VERTEX.x+=VERTEX.y*.012*wind*(1.0-snow);
	VERTEX.x+=snow*.3*sin(t*1.3+phase*6.2832);
	VERTEX.z+=snow*.2*sin(t*.9+phase*4.1);
}
void fragment() {
	// Soft streak across its width, thinning toward the trailing (upper) end;
	// in snow a soft round flake.
	float core=1.0-abs(UV.x-.5)*2.0;
	float streak=smoothstep(0.0,.7,core)*smoothstep(0.0,.35,UV.y);
	float flake=1.0-smoothstep(.22,.5,length(UV-vec2(.5)));
	NORMAL=vec3(0.0,0.0,1.0);
	ALBEDO=mix(vec3(.80,.85,.90),vec3(.97,.97,.98),snow);
	ROUGHNESS=mix(.35,1.0,snow);
	ALPHA=mix(.55*streak,.95*flake,snow)*clamp(intensity*1.4,0.0,1.0)*smoothstep(.0,.25,fall_height);
}
