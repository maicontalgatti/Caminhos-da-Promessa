shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_always, cull_disabled, shadows_disabled;
// Parede de água do corredor aberto no mar (Seawall3D). UV.x = metros ao longo, UV.y = 0 no pé e 1 no alto;
// COLOR.r = quanto a água é funda ali (0 na margem). A malha nasce no lugar; aqui ela abre e escorre.
#include "common.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float level = 0.0;
uniform float lift = 0.0;
uniform float half_gap = 0.0;
uniform vec2 side_dir = vec2(1.0, 0.0);

varying vec3 world_pos;
varying vec3 world_n;
varying vec2 at;
varying float deep;

void vertex() {
	at = UV;
	deep = COLOR.r;
	float s = sign(COLOR.g - 0.5);
	// abaulada, com a crista virando para fora
	float bulge = sin(UV.y * PI) * 0.22 * sin(UV.x * 0.9 + v3_sea.y * 0.7) + UV.y * UV.y * 0.55;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.xz += side_dir * s * (half_gap + bulge);
	float top = level + lift * deep + 0.10 * deep * sin(UV.x * 1.7 + v3_sea.y * 1.9);
	w.y = mix(level - 3.6, top, UV.y);
	world_pos = w;
	world_n = normalize(vec3(-side_dir.x * s, 0.25, -side_dir.y * s));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	float t = v3_sea.y;
	float a = texture(noise, vec2(at.x * 0.07 + t * 0.012, at.y * 0.75 + t * 0.05)).r;
	float b = texture(noise, vec2(at.x * 0.13 + 0.4 - t * 0.02, at.y * 1.30 + t * 0.09)).g;
	vec3 n = normalize(world_n + vec3((a - 0.5) * 0.7, (b - 0.5) * 0.5, (b - a) * 0.8));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fres = 0.04 + 0.60 * pow(1.0 - clamp(dot(view, n), 0.0, 1.0), 4.0);
	vec3 light = hemi_ambient(n) + v3_sun.rgb * max(dot(n, v3_sun_dir.xyz) * 0.6 + 0.25, 0.0);
	vec3 body = mix(vec3(0.010, 0.040, 0.048), vec3(0.036, 0.110, 0.115), at.y * at.y) * (0.45 + 1.1 * a);
	float foam = smoothstep(0.86, 1.0, at.y + (b - 0.5) * 0.16) + smoothstep(0.62, 0.85, a * 0.6 + b * 0.5) * 0.35;
	vec3 lit = mix(body * light * 1.5, v3_amb_sky.rgb * 0.55, fres) + foam * light * 0.55;
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += fire_light(world_pos, n) * 0.22;
	}
	ALBEDO = finish(lit, aerial(world_pos, CAMERA_POSITION_WORLD));
	ALPHA = smoothstep(0.02, 0.15, deep) * 0.96;
}
