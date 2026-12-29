shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Água do bebedouro (mode 0) e o fio que cai do cântaro (mode 1).
#include "common.gdshaderinc"

uniform int mode = 0;
// 0 = fundo seco, 1 = cheio
uniform float level = 0.0;
// agitação da superfície e ponto (xz local) onde a água cai
uniform float stir = 0.0;
uniform vec2 drop = vec2(0.0);
uniform vec2 stretch = vec2(1.0);
// fio de água: começo e fim (mundo), quanto já caiu e quanto já acabou (0..1)
uniform vec3 from = vec3(0.0);
uniform vec3 to = vec3(0.0);
uniform float head = 0.0;
uniform float tail = 0.0;

uniform sampler2D sky_a : filter_linear, repeat_enable;
uniform sampler2D sky_b : filter_linear, repeat_enable;
uniform float blend = 0.0;
uniform float yaw_a = 0.0;
uniform float yaw_b = 0.0;
uniform vec4 veil = vec4(0.6, 0.6, 0.6, 0.0);
uniform vec3 grade = vec3(1.0);

// O céu que a água reflete: a mesma foto do fundo, com o véu do tempo e a bruma do horizonte.
vec3 mirrored(vec3 r, float toward) {
	vec3 c = pano(sky_a, r, yaw_a);
	if (blend > 0.001) {
		c = mix(c, pano(sky_b, r, yaw_b), blend);
	}
	c = untone(mix(c * grade, veil.rgb, veil.a));
	// água não é espelho limpo: perde parte do azul do alto do céu
	c = mix(c, vec3(dot(c, vec3(0.30, 0.55, 0.15))) * vec3(0.94, 1.0, 1.04), 0.48);
	return mix(mix(v3_fog.rgb, v3_haze.rgb, toward * toward * toward), c, smoothstep(0.0, 0.22, r.y));
}

varying vec3 world_pos;
varying vec3 local_pos;
varying float along;
varying float cloud_v;

void vertex() {
	local_pos = VERTEX;
	along = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mode == 1) {
		float t = mix(tail, head, UV.y);
		vec3 c = vec3(mix(from.xz, to.xz, t), 0.0).xzy;
		c.y = mix(from.y, to.y, t * t);
		// afina ao acelerar e treme um pouco
		float r = mix(1.0, 0.55, t) * (1.0 + 0.18 * sin(t * 26.0 - TIME * 31.0));
		w = c + vec3(VERTEX.x, 0.0, VERTEX.z) * r;
		along = t;
	}
	world_pos = w;
	cloud_v = cloud_sun(w);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float foam = 0.0;
	if (mode == 0) {
		vec2 p = local_pos.xz * stretch;
		vec2 q = p - drop;
		float d = length(q);
		float ring = cos(d * 58.0 - TIME * 15.0) * exp(-d * 3.2) * stir;
		vec2 calm = vec2(sin(p.x * 21.0 + p.y * 13.0 + TIME * 1.7), cos(p.y * 24.0 - p.x * 9.0 + TIME * 1.3)) * (0.012 + 0.03 * v3_wind.z);
		n = normalize(vec3(calm.x + q.x / max(d, 0.01) * ring * 0.42, 1.0, calm.y + q.y / max(d, 0.01) * ring * 0.42));
		foam = smoothstep(0.11, 0.0, d + 0.02 * sin(TIME * 23.0 + p.x * 90.0)) * stir;
	} else {
		n = normalize(vec3(world_pos.x - mix(from.x, to.x, along), 0.35, world_pos.z - mix(from.z, to.z, along)) + 0.001);
		foam = 0.25 + 0.35 * along;
	}
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(view, n), 0.0, 1.0), 5.0);
	vec3 light = hemi_ambient(n) + v3_sun.rgb * cloud_v * max(dot(n, v3_sun_dir.xyz), 0.0) * 0.6;
	vec3 body = mix(vec3(0.060, 0.075, 0.062), vec3(0.018, 0.040, 0.042), level) * light;
	vec3 r = reflect(-view, n);
	r.y = abs(r.y);
	float toward = max(dot(r, v3_sun_dir.xyz), 0.0);
	vec3 sky = mirrored(r, toward);
	float glint = pow(toward, 220.0);
	vec3 lit = mix(body, sky, clamp(fres + 0.10, 0.0, 1.0)) + v3_sun.rgb * cloud_v * glint * 3.0 + foam * light * 0.55;
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += fire_light(world_pos, n) * 0.10;
	}
	ALBEDO = finish(lit, aerial(world_pos, CAMERA_POSITION_WORLD));
	ALPHA = mode == 1 ? 0.62 : clamp(mix(0.58, 0.88, level) + fres * 0.4 + foam * 0.3, 0.0, 1.0);
}
