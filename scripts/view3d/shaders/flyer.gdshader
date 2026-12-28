shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
// Aves e borboletas: malha pequena com as asas batendo no vértice.
// COLOR.r = quanto o vértice é ponta de asa; INSTANCE_CUSTOM = (cor, batida, abertura).
#include "common.gdshaderinc"

varying vec3 world_n;
varying vec3 tint;

void vertex() {
	float beat = sin(TIME * INSTANCE_CUSTOM.a) * COLOR.r;
	VERTEX.y += beat * 0.75 * abs(VERTEX.x);
	VERTEX.x *= 1.0 - COLOR.r * 0.25 * abs(sin(TIME * INSTANCE_CUSTOM.a));
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tint = INSTANCE_CUSTOM.rgb * mix(1.0, 0.62, COLOR.g);
}

void fragment() {
	vec3 n = normalize(world_n);
	ALBEDO = tone(tint * (hemi_ambient(n) * 0.9 + v3_sun.rgb * max(abs(dot(n, v3_sun_dir.xyz)) * 0.8, 0.1)));
}
