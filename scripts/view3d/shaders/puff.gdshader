shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Fumaça (mode 0), chama (1), vaga-lume (2), pegada (3), pó do chão (4), fagulha (5),
// anel (6) e respingo (7) de chuva, vapor (8), bruma do vale (9),
// clarão (10; fase = 0 branco a 1 fogo) e coluna de nuvem (11; fase = brasa por dentro), todos em cartas.
// INSTANCE_CUSTOM = (fase, força, tamanho, semente).
#include "common.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int mode = 0;

varying vec4 inst;

void vertex() {
	inst = INSTANCE_CUSTOM;
	vec3 base = MODEL_MATRIX[3].xyz;
	if (mode == 3 || mode == 6) {
		// POSITION é escrito no outro ramo; sem escrever aqui também, a carta deitada some
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	} else {
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = mode == 1 || mode == 7 || mode == 9 ? vec3(0.0, 1.0, 0.0) : INV_VIEW_MATRIX[1].xyz;
		float s = inst.z;
		vec3 w = base + (right * VERTEX.x + up * VERTEX.y) * s;
		// vapor e bruma somem perto da câmera, para não encher a tela
		float d = distance(base, CAMERA_POSITION_WORLD);
		if (mode == 8) {
			inst.y *= smoothstep(0.5, 1.6, d);
		} else if (mode == 9) {
			inst.y *= smoothstep(5.0, 14.0, d) * (1.0 - smoothstep(60.0, 85.0, d));
		}
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	}
}

void fragment() {
	vec2 q = UV - 0.5;
	float n = texture(noise, UV * 0.35 + vec2(inst.w, inst.w * 3.1 - TIME * 0.05)).r;
	if (mode == 0) {
		float a = smoothstep(0.5, 0.05, length(q) + (n - 0.5) * 0.35);
		ALBEDO = tone(vec3(0.72, 0.69, 0.65) * (v3_amb_sky.rgb * 1.6 + 0.05));
		ALPHA = a * inst.y;
	} else if (mode == 4) {
		float a = smoothstep(0.5, 0.05, length(q) + (n - 0.5) * 0.45) * smoothstep(0.5, 0.32, length(q));
		ALBEDO = tone(vec3(0.60, 0.44, 0.27) * (v3_amb_sky.rgb * 0.9 + v3_sun.rgb * 0.42 + 0.02));
		ALPHA = a * inst.y;
	} else if (mode == 1) {
		float h = 1.0 - UV.y;
		float n2 = texture(noise, vec2(UV.x * 0.30 + inst.w, UV.y * 0.22 + TIME * 0.55 + inst.w * 5.0)).g;
		float w = mix(0.40, 0.04, pow(h, 0.8)) * (0.55 + n2 * 0.9);
		float body = 1.0 - smoothstep(w * 0.45, w, abs(q.x + (n2 - 0.5) * 0.30 * h));
		float a = body * smoothstep(0.98, 0.55, h + (1.0 - n2) * 0.45);
		vec3 hot = mix(vec3(1.0, 0.30, 0.05), vec3(1.0, 0.78, 0.34), clamp(a * 1.4 - h * 0.7, 0.0, 1.0));
		ALBEDO = tone(hot * 1.7);
		ALPHA = clamp(a * 1.6, 0.0, 1.0) * inst.y;
	} else if (mode == 5) {
		float a = pow(clamp(1.0 - length(q) * 2.0, 0.0, 1.0), 1.6);
		ALBEDO = tone(mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.42, 0.08), a * (1.0 - inst.x)) * 1.5);
		ALPHA = a * inst.y;
	} else if (mode == 6) {
		// o anel abre do centro para a borda e afina
		float e = abs(length(q) * 2.0 - (0.15 + 0.75 * inst.x));
		ALBEDO = tone(vec3(0.86, 0.91, 0.96) * (v3_amb_sky.rgb * 1.9 + 0.08));
		ALPHA = smoothstep(0.20, 0.04, e) * inst.y;
	} else if (mode == 7) {
		// coroa: três gotas que sobem e abrem
		float fan = 0.12 + 0.30 * inst.x;
		float a = 0.0;
		for (int i = -1; i <= 1; i++) {
			vec2 c = vec2(float(i) * fan, 0.5 - (i == 0 ? 0.85 : 0.60) * sin(inst.x * PI));
			a = max(a, smoothstep(0.075, 0.02, length((q - c) * vec2(1.0, 0.42))));
		}
		ALBEDO = tone(vec3(0.90, 0.94, 0.98) * (v3_amb_sky.rgb * 2.0 + 0.08));
		ALPHA = a * inst.y;
	} else if (mode == 8) {
		float a = smoothstep(0.5, 0.0, length(q) + (n - 0.5) * 0.30);
		ALBEDO = tone(vec3(0.92, 0.93, 0.95) * (v3_amb_sky.rgb * 1.5 + v3_sun.rgb * 0.14 + 0.03));
		ALPHA = a * inst.y;
	} else if (mode == 9) {
		float n3 = texture(noise, vec2(UV.x * 0.55 + inst.w + TIME * 0.006, UV.y * 0.16 + inst.w * 2.3)).r;
		float a = smoothstep(0.5, 0.0, abs(q.x)) * smoothstep(1.0, 0.55, UV.y) * smoothstep(0.05, 0.60, UV.y);
		ALBEDO = tone(mix(v3_fog.rgb, v3_haze.rgb, 0.45) * 1.15);
		ALPHA = a * smoothstep(0.20, 0.75, n3) * inst.y;
	} else if (mode == 10) {
		float d = clamp(1.0 - length(q) * 2.0, 0.0, 1.0);
		vec3 c = mix(vec3(1.0, 0.95, 0.82), vec3(1.0, 0.52, 0.16), inst.x);
		ALBEDO = tone(c * (0.7 + 1.6 * d * d));
		ALPHA = d * d * (3.0 - 2.0 * d) * inst.y;
	} else if (mode == 12) {
		// risco horizontal da lente sobre uma luz forte
		float along = clamp(1.0 - abs(q.x) * 2.0, 0.0, 1.0);
		float thin = clamp(1.0 - abs(q.y) * 2.0, 0.0, 1.0);
		vec3 c = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.66, 0.36), inst.x);
		ALBEDO = tone(c * 1.1);
		ALPHA = along * along * along * thin * thin * thin * inst.y;
	} else if (mode == 11) {
		float a = smoothstep(0.5, 0.14, length(q) + (n - 0.5) * 0.75) * smoothstep(0.5, 0.36, length(q));
		vec3 c = vec3(0.86, 0.85, 0.82) * (hemi_ambient(vec3(q.x, -q.y, 0.3)) * 1.1 + v3_sun.rgb * 0.35 + 0.02);
		c = mix(c, c * 0.35, inst.x) + vec3(1.0, 0.33, 0.055) * inst.x * (0.12 + 0.75 * smoothstep(0.45, 0.0, length(q))) * (0.3 + 1.5 * n * n);
		ALBEDO = tone(c);
		ALPHA = a * inst.y;
	} else if (mode == 2) {
		float d = length(q) * 2.0;
		ALBEDO = tone(vec3(0.86, 1.0, 0.42) * 1.6);
		ALPHA = pow(clamp(1.0 - d, 0.0, 1.0), 2.5) * inst.y;
	} else {
		float d = length(q * vec2(2.6, 2.0));
		ALBEDO = vec3(0.10, 0.065, 0.04);
		ALPHA = smoothstep(1.0, 0.55, d) * inst.y * 0.34;
	}
}
