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

// Thirty-centimetre commercial vinyl under the new lease. Keep the joins
// readable up close, and average them out before they shimmer at grazing angles.
vec3 commercial_tile(vec2 p) {
	vec2 cell = p / .3;
	vec2 edge = .5 - abs(fract(cell) - .5);
	vec2 pixel = max(fwidth(cell), vec2(.001));
	vec2 join = 1.0 - smoothstep(vec2(.0), pixel + .008, edge);
	float seam = max(join.x / (1.0 + 70.0*pixel.x), join.y / (1.0 + 70.0*pixel.y));
	vec2 pair = fract(floor(cell) * vec2(.317, .523));
	float tone = fract((pair.x + .4) * (pair.y + .9) * 7.5);
	float speck = texture(flecks, p).r;
	float stain = texture(flecks, p * .068).r;
	// Mottled VCT with slightly yellowed traffic lanes. The tile value
	// stays close to its neighbours even when the player looks straight down.
	float wear = smoothstep(.06,.91,stain);
	vec3 vinyl = mix(vec3(.64,.61,.54),vec3(.77,.74,.68),tone);
	return vinyl * (.70 + speck*.38 + wear*.19 - seam*.31);
}

void fragment() {
	vec3 floor_color = refinished ? texture(tiles, UV).rgb : commercial_tile(world.xz);
	float edge = min(4.5 - abs(world.x), min(4.8 - world.z, world.z - rear));
	float shade = .53 + .27*smoothstep(.02,.18,edge) + .20*smoothstep(.0,.93,edge);
	ALBEDO = floor_color * COLOR.rgb * shade;
	ROUGHNESS = refinished ? .56 : .76;
	SPECULAR = .23;
	// A cheap blurred reflection of the grid of overhead fluorescent diffusers.
	// Reproject from the eye onto the ceiling so the glint moves with the player.
	if (glare) {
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
