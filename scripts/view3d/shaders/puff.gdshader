shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Fumaça (mode 0), chama (1), vaga-lume (2), pegada (3) e pó do chão (4), todos em cartas.
// INSTANCE_CUSTOM = (fase, força, tamanho, semente).
#include "common.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int mode = 0;

varying vec4 inst;

void vertex() {
	inst = INSTANCE_CUSTOM;
	vec3 base = MODEL_MATRIX[3].xyz;
	if (mode == 3) {
		VERTEX = VERTEX;
	} else {
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = mode == 1 ? vec3(0.0, 1.0, 0.0) : INV_VIEW_MATRIX[1].xyz;
		float s = inst.z;
		vec3 w = base + (right * VERTEX.x + up * VERTEX.y) * s;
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
		float a = smoothstep(0.5, 0.05, length(q) + (n - 0.5) * 0.45);
		ALBEDO = tone(vec3(0.36, 0.27, 0.18) * (v3_amb_sky.rgb * 1.2 + v3_sun.rgb * 0.45 + 0.02));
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
	} else if (mode == 2) {
		float d = length(q) * 2.0;
		ALBEDO = tone(vec3(0.86, 1.0, 0.42) * 1.6);
		ALPHA = pow(clamp(1.0 - d, 0.0, 1.0), 2.5) * inst.y;
	} else {
		float d = length(q * vec2(2.6, 2.0));
		ALBEDO = vec3(0.10, 0.065, 0.04);
		ALPHA = smoothstep(1.0, 0.55, d) * inst.y * 0.42;
	}
}
