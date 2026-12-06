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
// Same prevailing direction as breeze.gdshader and canopy_wind.gdshader.
uniform vec2 wind_direction=vec2(.83,.56);
varying float fall_height;
varying float eye_distance;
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
	// Wind slants the fall: a shear proportional to height above the hit, so
	// every drop and flake still lands on its exact roof/terrain point while
	// it comes in from upwind. Instances carry a random yaw, so the world
	// wind direction is turned into instance space first. Rain leans up to
	// about 22 degrees; slow flakes drift further, capped so they stay over
	// the camera's 11 m field.
	vec3 downwind=transpose(mat3(MODEL_MATRIX))*vec3(wind_direction.x,0.0,wind_direction.y);
	downwind=normalize(downwind+vec3(.0001,0.0,0.0));
	float slant=mix(min(.16*wind,.4),min(.3*wind,.6),snow);
	VERTEX.xz-=downwind.xz*VERTEX.y*slant;
	VERTEX.x+=snow*.3*sin(t*1.3+phase*6.2832);
	VERTEX.z+=snow*.2*sin(t*.9+phase*4.1);
	eye_distance=length((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz-CAMERA_POSITION_WORLD);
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
	// A drop close to the ground or right in front of the eye is a blur, not
	// a white rod standing in the meadow: rain fades over its last 0.8 m and
	// within 2.5 m of the camera; flakes keep their full disc.
	float near_ground=smoothstep(.0,mix(.8,.25,snow),fall_height);
	float near_eye=mix(smoothstep(.6,2.5,eye_distance),1.0,snow);
	ALPHA=mix(.34*streak,.95*flake,snow)*clamp(intensity*1.4,0.0,1.0)*near_ground*near_eye;
}
