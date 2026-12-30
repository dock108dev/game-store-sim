shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float rear;

// The glass faces into the shop. Reproject the light grid into it, so even
// the compact renderer can show a moving reflection without a second camera.
void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
	vec3 ray = world - CAMERA_POSITION_WORLD;
	vec2 hit = world.xz + vec2(ray.x,-ray.z) * ((3.408 - world.y) / max(ray.y,.01));
	vec2 lamp = abs(mod(hit + vec2(1.5,2.0),3.0) - 1.5);
	float reflection = 1.0 - smoothstep(.0,.17,length(max(lamp - vec2(.38,.23), vec2(0.))));
	reflection *= (1.0 - smoothstep(3.4,4.6,abs(hit.x))) * smoothstep(rear-.2,rear+.2,hit.y);
	reflection *= smoothstep(.0,.1,ray.y);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float stripe = smoothstep(.32,.4, UV.x - UV.y*.48) - smoothstep(.4,.56, UV.x - UV.y*.48);
	// Laminated green edges and a second, softer streak of light at
	// grazing angles keep the open entrance distinct from closed panes.
	vec2 edge = min(UV,1.0-UV);
	float seal = 1.0 - smoothstep(.0,.033,min(edge.x,edge.y));
	float spill = smoothstep(.12,.85,1.0-UV.y);
	vec3 tint = mix(vec3(.10,.38,.43),vec3(.53,.78,.8),spill);
	tint = mix(tint,vec3(.02,.21,.24),seal);
	ALBEDO = mix(tint, vec3(.99,.96,.86), min(1.0,reflection + stripe*.6));
	ALPHA = min(.82,.12 + spill*.07 + rim*rim*.5 + stripe*.17 + reflection*.37 + seal*.28);
}
