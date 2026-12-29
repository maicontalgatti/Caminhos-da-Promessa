// Tufos de capim e flores fotografados: três cartas por tufo, abertas para fora.
// INSTANCE_CUSTOM.xyz = célula do atlas de cada carta, w = variação. O pé tem a cor
// do chão onde nasceu, então o tufo sai do terreno em vez de ficar pousado nele.
#include "common.gdshaderinc"

#ifdef FAST
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
#else
uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform sampler2D control_tex : filter_linear, repeat_disable;
uniform sampler2D ground_tex : filter_linear, repeat_disable;
uniform sampler2D sun_mask : filter_linear, repeat_disable, hint_default_white;
uniform vec4 control_rect = vec4(-10.0, -10.0, 80.0, 60.0);
uniform float fade_end = 26.0;

varying vec3 tint;
varying float shade;
varying float height_v;
varying float sun_v;
varying vec3 root;
varying vec3 world_pos;
varying vec4 fog_v;
#ifndef FAST
varying vec3 l_base;
varying vec3 l_color;
#endif

void vertex() {
	int card = int(UV2.x + 0.5);
	float cell = card == 0 ? INSTANCE_CUSTOM.x : (card == 1 ? INSTANCE_CUSTOM.y : INSTANCE_CUSTOM.z);
	float v = INSTANCE_CUSTOM.w;
	float top = 1.0 - UV.y;
	vec2 corner = vec2(mod(cell, 4.0) * 0.25, 0.75 + floor(cell / 4.0 + 0.01) * 0.125);
	UV = corner + mix(vec2(0.012, 0.004), vec2(0.988, 0.992), UV) * vec2(0.25, 0.125);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 base = MODEL_MATRIX[3].xyz;
	float d = distance(base.xz, CAMERA_POSITION_WORLD.xz);
	float keep = 1.0 - smoothstep(fade_end * (0.50 + 0.38 * v), fade_end * (0.68 + 0.32 * v), d);
	// carta vista de lado seria um risco no chão: encolhe
	float ca = float(card) * 2.094395 + 0.2;
	vec3 cn = normalize((MODEL_MATRIX * vec4(-sin(ca), 0.0, cos(ca), 0.0)).xyz);
	// flores abrem mais para os lados: vistas de cima mostram a corola, não um fio
	if (INSTANCE_CUSTOM.x > 3.5 && INSTANCE_CUSTOM.x < 6.5) {
		w += (cn * 0.30 - vec3(0.0, 0.10, 0.0)) * top * length(MODEL_MATRIX[1].xyz);
	}
	keep *= smoothstep(0.08, 0.38, abs(dot(cn, normalize(CAMERA_POSITION_WORLD - base))));
	float t = TIME * (0.9 + v3_wind.z);
	float gust = sin(t * 1.4 + w.x * 0.45 + w.z * 0.30) * 0.6 + sin(t * 4.3 + w.x * 1.9 + v * 6.0) * 0.4;
	vec3 off = vec3(v3_wind.x, 0.0, v3_wind.y) * (gust + v3_wind.z) * (0.03 + 0.10 * v3_wind.z) * top;
	// o capim se deita em volta de quem passa
	vec2 away = w.xz - v3_player.xz;
	float push = (1.0 - smoothstep(0.15, 0.75, length(away))) * top;
	off.xz += normalize(away + 0.001) * push * 0.28;
	off.y -= push * 0.22;
	w = mix(base, w + off, keep);
	world_pos = w;
	height_v = top;
	vec2 q = (base.xz - control_rect.xy) / control_rect.zw;
	vec4 c = textureLod(control_tex, q, 1.0);
	vec3 g = textureLod(ground_tex, q, 3.0).rgb * 2.0;
	root = mix(mix(vec3(0.150, 0.125, 0.070), vec3(0.085, 0.088, 0.034), 1.0 - smoothstep(0.30, 0.54, c.b)), vec3(0.205, 0.150, 0.095), c.r) * g;
	tint = mix(vec3(0.80, 0.86, 0.80), vec3(1.12, 1.06, 0.94), v) * mix(1.0, 0.86, step(0.5, fract(v * 13.0)));
	shade = mix(0.62, 1.0, top) * mix(0.45, 1.0, c.a);
	sun_v = dot(textureLod(sun_mask, q, 1.0), v3_phase) * mix(0.55, 1.0, top) * cloud_sun(base);
	fog_v = aerial(w, CAMERA_POSITION_WORLD);
	POSITION = keep < 0.02 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(atlas, UV, -0.8);
	vec2 px = fwidth(UV) * 2048.0;
	float a = t.a * (1.0 + max(0.0, log2(max(px.x, px.y))) * 0.42);
	if (a < 0.36) {
		discard;
	}
	vec3 c = mix(root, dec(t.rgb) * tint, smoothstep(0.0, 0.42, height_v) * 0.86 + 0.06);
	vec3 lit = c * v3_amb_sky.rgb * shade;
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += c * fire_light(world_pos, vec3(0.0, 1.0, 0.0));
	}
#ifdef FAST
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - world_pos);
	float through = pow(clamp(dot(view_w, -v3_sun_dir.xyz) * 0.5 + 0.5, 0.0, 1.0), 4.0) * 0.5;
	lit += c * v3_sun.rgb * sun_v * (max(v3_sun_dir.y, 0.0) * 0.85 + 0.10 + through);
	ALBEDO = finish(lit, fog_v);
#else
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	EMISSION = finish(lit, fog_v);
	l_base = lit;
	l_color = c;
#endif
}

#ifndef FAST
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float through = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 4.0) * 0.5;
		vec3 lit = l_base + l_color * v3_sun.rgb * min(ATTENUATION, sun_v) * (max(v3_sun_dir.y, 0.0) * 0.85 + 0.10 + through);
		DIFFUSE_LIGHT += sun_pass(lit, l_base, fog_v);
	}
}
#endif
