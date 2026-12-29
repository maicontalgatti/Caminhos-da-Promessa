shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
// Vegetação distante: fotos das árvores originais num retângulo virado para a câmera,
// com a curvatura da copa e a luz calculadas aqui (nunca recebe sombra dinâmica).
// INSTANCE_CUSTOM = (coluna do atlas, variação, linha, -).
#include "common.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D hills_sun : filter_linear, repeat_disable, hint_default_white;
uniform vec3 hills_rect = vec3(-270.0, -280.0, 600.0);

varying vec3 right_w;
varying vec2 local;
varying vec3 tint;
varying float sun_v;
varying vec4 fog_v;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 d = CAMERA_POSITION_WORLD - o;
	vec3 r = normalize(vec3(d.z, 0.0, -d.x));
	right_w = r;
	float v = INSTANCE_CUSTOM.y;
	float flip = v > 0.5 ? -1.0 : 1.0;
	local = UV;
	UV = (vec2(INSTANCE_CUSTOM.x + 0.5 + (UV.x - 0.5) * flip * 0.97, INSTANCE_CUSTOM.z + mix(0.015, 0.985, UV.y))) * 0.25;
	tint = mix(vec3(0.80, 0.84, 0.84), vec3(1.18, 1.10, 0.96), fract(v * 7.3)) * mix(0.88, 1.12, fract(v * 23.1));
	sun_v = dot(textureLod(hills_sun, (o.xz - hills_rect.xy) / hills_rect.z, 0.0), v3_phase) * cloud_sun(o);
	// larguras e alturas diferentes: a mesma foto não se reconhece duas vezes
	vec3 w = o + (r * VERTEX.x * mix(0.86, 1.18, fract(v * 11.7)) + vec3(0.0, VERTEX.y * mix(0.86, 1.14, fract(v * 5.9)), 0.0)) * s;
	fog_v = aerial(w, CAMERA_POSITION_WORLD);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(atlas, UV, -0.4);
	vec2 px = fwidth(UV) * 1024.0;
	if (t.a * (1.0 + max(0.0, log2(max(px.x, px.y))) * 0.30) < 0.44) {
		discard;
	}
	vec2 q = vec2(local.x - 0.5, 0.42 - local.y) * 2.2;
	vec3 back = cross(right_w, vec3(0.0, 1.0, 0.0));
	vec3 n = normalize(right_w * q.x + vec3(0.0, q.y + 0.35, 0.0) + back * 0.7);
	vec3 c = dec(t.rgb) * tint;
	float ao = mix(0.70, 1.0, smoothstep(0.95, 0.35, local.y));
	vec3 lit = c * hemi_ambient(n) * ao;
	lit += c * v3_sun.rgb * sun_v * clamp(dot(n, v3_sun_dir.xyz) * 0.72 + 0.36, 0.0, 1.15) * ao;
	ALBEDO = finish(lit, fog_v);
}
