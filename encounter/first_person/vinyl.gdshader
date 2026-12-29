shader_type spatial;
render_mode diffuse_lambert;

uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic;
uniform bool refinished = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 vinyl = texture(tiles, UV).rgb;
	if (!refinished) {
		float grain = dot(vinyl, vec3(.299, .587, .114));
		vinyl = mix(vinyl, vec3(grain), .68);
	}
	ALBEDO = vinyl * COLOR.rgb;
	ROUGHNESS = refinished ? .59 : .84;
	SPECULAR = .23;
	// A cheap blurred reflection of the grid of overhead fluorescent diffusers.
	// Reproject from the eye onto the ceiling so the glint moves with the player.
	vec3 sight = world - CAMERA_POSITION_WORLD;
	vec2 ceiling = world.xz + sight.xz * (3.408 / max(-sight.y, .1));
	vec2 offset = abs(mod(ceiling + vec2(1.5,2.0),3.0) - 1.5);
	float glow = 1.0 - smoothstep(.03,.62,length(max(offset - vec2(.29,.15),vec2(0.))));
	float fade = 1.0 - smoothstep(3.5,4.8,abs(ceiling.x));
	EMISSION = vec3(.28,.29,.34) * glow * fade * (refinished ? 1.0 : .38) * (.4 + .6 * vinyl.r);
}
