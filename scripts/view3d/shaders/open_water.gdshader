shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Água aberta: ribeiro, lago, mar e canal. COLOR.r = profundidade / 3 m, g = água larga (bl_region.py).
// Sem leitura do fundo da cena: a transparência vem da profundidade gravada na malha.
#include "common.gdshaderinc"

varying vec3 world_pos;
varying float depth;
varying float wide;
varying vec4 fog_v;
varying float cloud_v;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth = COLOR.r * 3.0;
	wide = COLOR.g;
	cloud_v = cloud_sun(world_pos);
	fog_v = aerial(world_pos, CAMERA_POSITION_WORLD);
}

// Ondas curtas em quatro direções; devolve a inclinação (xz).
vec2 ripple(vec2 p, float t, float amp) {
	vec2 s = vec2(0.0);
	s += vec2(0.86, 0.50) * cos(dot(p, vec2(0.86, 0.50)) * 2.1 + t * 1.5);
	s += vec2(-0.35, 0.94) * cos(dot(p, vec2(-0.35, 0.94)) * 3.4 - t * 1.9 + sin(p.x * 0.7) * 1.4);
	s += vec2(0.62, -0.78) * cos(dot(p, vec2(0.62, -0.78)) * 6.3 + t * 2.6 + sin(p.y * 1.1) * 1.7) * 0.8;
	s += vec2(0.97, 0.26) * cos(dot(p, vec2(0.97, 0.26)) * 11.0 - t * 3.7 + sin(p.y * 2.3 + p.x) * 1.2) * 0.6;
	return s * amp;
}

void fragment() {
	vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
	float dist = length(to_cam);
	vec3 view = to_cam / dist;
	vec2 p = world_pos.xz;
	float open = smoothstep(0.1, 1.2, depth);
	float amp = (0.018 + 0.030 * open) * (0.7 + 1.6 * v3_wind.z) * exp(-dist * 0.018);
	// manchas de vento: trechos lisos e trechos crespos
	float gust = 0.55 + 0.45 * sin(p.x * 0.11 + sin(p.y * 0.07 + TIME * 0.05) * 2.0 + TIME * 0.12);
	vec2 s = ripple(p, TIME, amp * mix(0.6, 1.25, gust));
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(view, n), 0.0, 1.0), 5.0);
	vec3 light = hemi_ambient(n) + v3_sun.rgb * cloud_v * max(v3_sun_dir.y, 0.0) * 0.55;
	vec3 body = mix(vec3(0.070, 0.088, 0.060), vec3(0.012, 0.050, 0.060), smoothstep(0.0, 1.5, depth)) * light;
	vec3 r = reflect(-view, n);
	r.y = abs(r.y);
	float toward = max(dot(r, v3_sun_dir.xyz), 0.0);
	vec3 low = mix(v3_fog.rgb, v3_haze.rgb, toward * toward * toward);
	vec3 sky = mix(low, v3_amb_sky.rgb * 1.35, smoothstep(0.0, 0.55, r.y));
	vec3 lit = mix(body, sky, clamp(fres + 0.02 + (1.0 - wide) * 0.16, 0.0, 1.0));
	lit += v3_sun.rgb * cloud_v * (pow(toward, 260.0) * 4.0 + pow(toward, 28.0) * 0.05);
	// a marola que lambe a margem: só onde há água aberta por perto (COLOR.g)
	float wash = depth + 0.05 * sin(p.x * 1.9 + TIME * 0.6) + 0.05 * sin(TIME * 0.9 + p.x * 0.45 + p.y * 0.4);
	float foam = smoothstep(0.10, 0.02, abs(wash - 0.11)) * (0.5 + 0.5 * sin(p.x * 7.0 + p.y * 9.0 + sin(p.x * 2.3) * 3.0)) * wide;
	lit += foam * light * 0.42;
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += fire_light(world_pos, n) * 0.10;
	}
	ALBEDO = finish(lit, fog_v);
	ALPHA = clamp(smoothstep(-0.02, 0.10, depth) * mix(mix(0.62, 0.30, wide), 0.97, smoothstep(0.05, 1.3, depth)) + fres * 0.5 * smoothstep(0.0, 0.1, depth) + foam * 0.35, 0.0, 1.0);
}
