shader_type spatial;
render_mode diffuse_lambert;

uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D flecks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool glare = true;
uniform bool refinished = false;
uniform float rear;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Blue modular carpet with the pile turned on alternate squares.
// Filter the narrow yarn detail before looking across the room.
vec3 carpet(vec2 p) {
	vec2 cell = p / .47;
	float tone = mod(floor(cell.x) + floor(cell.y), 2.);
	float grain = texture(flecks, p * 1.7).r;
	float nap = texture(flecks, mix(p.xy,p.yx,tone) * vec2(.21,2.8)).r;
	float lint = texture(flecks, p * .075).r;
	return vec3(.46+.34*grain+.29*nap+.16*lint+.13*tone);
}

void fragment() {
	vec3 floor_color = refinished ? texture(tiles, UV).rgb : carpet(world.xz);
	float edge = min(4.5 - abs(world.x), min(4.8 - world.z, world.z - rear));
	float shade = .53 + .27*smoothstep(.02,.18,edge) + .20*smoothstep(.0,.93,edge);
	ALBEDO = floor_color * COLOR.rgb * shade;
	ROUGHNESS = refinished ? .56 : .76;
	SPECULAR = .23;
	// A cheap blurred reflection of the grid of overhead fluorescent diffusers.
	// Reproject from the eye onto the ceiling so the glint moves with the player.
	if (glare && refinished) {
		vec3 sight = world - CAMERA_POSITION_WORLD;
		vec2 ceiling = world.xz + sight.xz * (3.408 / max(-sight.y, .1));
		vec2 offset = abs(mod(ceiling + vec2(1.5,2.0),3.0) - 1.5);
		float d = length(max(offset - vec2(.29,.15),vec2(0.)));
		float glow = 1.0 - smoothstep(.03,.75,d);
		glow += .28*(1.0-smoothstep(.04,.21,d));
		float fade = 1.0 - smoothstep(3.5,4.8,abs(ceiling.x));
		fade *= smoothstep(rear-.24,rear+.24,ceiling.y) * (1.0 - smoothstep(4.5,5.1,ceiling.y));
		EMISSION = vec3(.36,.34,.305) * glow * fade * (refinished ? 1.0 : .58) * (.4 + .6 * floor_color.r);
	}
}
