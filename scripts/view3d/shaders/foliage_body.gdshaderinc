// Copas e arbustos: cartas com recorte, normal da copa (não da carta), luz que
// atravessa as folhas e vento. COLOR = (oclusão, variação, centro z, -) e UV2 =
// centro da carta: perto da câmera, ou entre ela e o viajante, a carta encolhe até
// sumir. Não há granulado na tela, e folhas que não se veem não custam pixels.
#include "common.gdshaderinc"

#ifdef FAST
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
#else
uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform float sway = 1.0;

varying vec3 world_n;
varying vec3 tint;
varying vec3 world_pos;
varying vec4 fog_v;
varying float shade;
varying float cloud_v;
#ifndef FAST
varying vec3 l_base;
varying vec3 l_color;
#endif

void vertex() {
	vec3 c = vec3(UV2.x, UV2.y, COLOR.b * 8.0 - 4.0);
	vec3 cw = (MODEL_MATRIX * vec4(c, 1.0)).xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 to = v3_player + vec3(0.0, 1.1, 0.0) - cam;
	float len2 = dot(to, to);
	// de fora, a câmera pode parar dentro de uma copa: a folga em volta dela é maior
	float out3 = smoothstep(2.0, 16.0, len2);
	float keep = smoothstep(mix(0.7, 1.9, out3), mix(1.9, 4.0, out3), distance(cw, cam));
	// em primeira pessoa a câmera está no viajante: não há cone a abrir
	if (len2 > 1.5) {
		float along = dot(cw - cam, to) / len2;
		if (along > 0.0 && along < 0.95) {
			keep = min(keep, smoothstep(1.3, 2.5, length(cw - cam - to * along) / max(along, 0.45)));
		}
	}
	// projeção sem perspectiva = passada da sombra: a árvore aberta continua fazendo sombra
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		keep = min(keep, tree_open(MODEL_MATRIX[3].xyz, cam));
	}
	w = mix(cw, w, keep);
	float t = TIME * (0.7 + v3_wind.z * 0.8);
	float a = sin(t * 1.3 + w.x * 0.55 + w.z * 0.35) * 0.6 + sin(t * 3.1 + w.x * 2.3 + w.y * 1.9 + COLOR.g * 6.0) * 0.4;
	float amp = (0.012 + v3_wind.z * 0.055) * sway * clamp(VERTEX.y * 0.5, 0.0, 1.6);
	w += vec3(v3_wind.x, 0.0, v3_wind.y) * (a + v3_wind.z * 0.6) * amp;
	w.y += sin(t * 4.1 + w.z * 3.0 + COLOR.g * 9.0) * amp * 0.35;
	world_pos = w;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// cada árvore tem idade e viço próprios
	float own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.73);
	float own2 = fract(own * 7.31);
	tint = mix(vec3(0.84, 0.87, 0.84), vec3(1.12, 1.07, 0.96), COLOR.g) * mix(vec3(0.86, 0.90, 0.92), vec3(1.16, 1.08, 0.92), own) * mix(0.90, 1.10, own2);
	shade = COLOR.r;
	cloud_v = cloud_sun(w);
	fog_v = aerial(w, cam);
	POSITION = keep < 0.02 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(world_n, 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(atlas, UV, -0.6);
	// os mips afinam o recorte: compensa para a copa não ralear ao longe
	vec2 px = fwidth(UV) * 2048.0;
	float a = t.a * (1.0 + max(0.0, log2(max(px.x, px.y))) * 0.26);
#ifndef FAST
	// carta vista de lado vira um risco: some antes disso
	vec3 flat_n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	a *= smoothstep(0.06, 0.34, abs(dot(flat_n, normalize(CAMERA_POSITION_WORLD - world_pos))));
#endif
	if (a < 0.42) {
		discard;
	}
	vec3 c = dec(t.rgb) * tint;
	vec3 n = normalize(world_n);
	vec3 lit = c * hemi_ambient(n) * bounce(shade, c);
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += c * fire_light(world_pos, n);
	}
	c *= smoothstep(0.10, 0.75, shade);
#ifdef FAST
	float nl = dot(n, v3_sun_dir.xyz);
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - world_pos);
	float through = pow(clamp(dot(view_w, -v3_sun_dir.xyz) * 0.5 + 0.5, 0.0, 1.0), 3.0) * 0.5;
	// sem a sombra das folhas umas nas outras, um pouco menos de sol equilibra a copa
	lit += c * v3_sun.rgb * cloud_v * (0.84 * clamp(nl * 0.80 + 0.20, 0.0, 1.0) + through * vec3(0.80, 0.85, 0.38));
	ALBEDO = finish(lit, fog_v);
#else
	NORMAL = normalize(NORMAL);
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
		float front = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
		float through = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0) * 0.5;
		vec3 lit = l_base + l_color * v3_sun.rgb * min(ATTENUATION, 1.0) * cloud_v * (front + through * vec3(0.95, 1.0, 0.45));
		DIFFUSE_LIGHT += sun_pass(lit, l_base, fog_v);
	}
}
#endif
