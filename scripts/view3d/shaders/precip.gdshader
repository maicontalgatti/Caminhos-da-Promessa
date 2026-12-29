shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled;
// Chuva, areia e folhas soltas num volume que anda com a câmera. As posições saem
// de uma função do tempo no vértice: uma chamada de desenho, nada no processador.
#include "common.gdshaderinc"

uniform vec3 velocity = vec3(-1.4, -9.0, 0.4);
uniform vec3 volume = vec3(18.0, 11.0, 18.0);
uniform vec2 size = vec2(0.012, 0.46);
uniform vec4 color : source_color = vec4(0.80, 0.86, 0.94, 0.30);
uniform float leaf = 0.0;
uniform float level = 1.0;

varying float alpha;
varying vec3 tint;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float v = INSTANCE_CUSTOM.w;
	vec3 vel = velocity * (0.8 + 0.4 * v);
	vec3 p = seed * volume + vel * TIME;
	if (leaf > 0.5) {
		p += vec3(sin(TIME * 1.7 + v * 40.0), sin(TIME * 2.9 + v * 17.0) * 0.6, cos(TIME * 1.3 + v * 23.0)) * 0.5;
	}
	vec3 c = CAMERA_POSITION_WORLD + CAMERA_DIRECTION_WORLD * volume.x * 0.32;
	p = c + (fract((p - c) / volume + 0.5) - 0.5) * volume;
	vec3 along = normalize(leaf > 0.5 ? vec3(sin(TIME * 5.0 + v * 30.0), cos(TIME * 4.0 + v * 9.0), sin(TIME * 3.0 + v * 12.0)) : vel);
	vec3 side = normalize(cross(along, normalize(p - CAMERA_POSITION_WORLD)));
	vec3 w = p + side * VERTEX.x * size.x + along * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	float d = -VERTEX.z;
	alpha = smoothstep(0.35, 1.6, d) * (1.0 - smoothstep(volume.x * 0.45, volume.x * 0.72, d)) * step(v, level);
	tint = leaf > 0.5 ? mix(vec3(0.32, 0.27, 0.12), vec3(0.20, 0.24, 0.10), step(0.5, fract(v * 7.0))) : color.rgb;
}

void fragment() {
	float edge = leaf > 0.5 ? step(length((UV - 0.5) * vec2(2.4, 2.0)), 1.0) : smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALBEDO = tone(tint * (v3_amb_sky.rgb * 1.1 + 0.12));
	ALPHA = edge * alpha * (leaf > 0.5 ? 0.95 : color.a);
}
