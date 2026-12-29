// Chão. Dentro do mapa: controle (terra, calçamento, secura, oclusão) escolhe os
// materiais e ground_tex traz a cor de cada ponto (sulcos, pisoteio, umidade) e o
// cascalho. Fora dele: cor das colinas assada por make_hills.py com grão de perto.
// As sombras do sol de cada fase vêm assadas nos dois casos.
#include "common.gdshaderinc"

uniform sampler2DArray albedo_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D control_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D sun_mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D hills_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D hills_n : filter_linear_mipmap, repeat_disable;
uniform sampler2D hills_sun : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec4 control_rect = vec4(-10.0, -10.0, 80.0, 60.0);
uniform vec3 hills_rect = vec3(-270.0, -280.0, 600.0);
uniform bool use_normal = true;

varying vec3 world_pos;
varying vec3 world_n;
varying vec4 fog_v;
varying float ridge;
varying float baked;
#ifndef FAST
varying vec3 l_base;
varying vec3 l_color;
#endif

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = NORMAL;
	ridge = COLOR.b;
	fog_v = aerial(world_pos, CAMERA_POSITION_WORLD);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

vec3 layer(float l, vec2 p, float k, vec2 dx, vec2 dy) {
	return dec(textureGrad(albedo_tex, vec3(p * k, l), dx * k, dy * k).rgb);
}

void fragment() {
	vec2 p = world_pos.xz;
	float dist = -VERTEX.z;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec2 cuv = (p - control_rect.xy) / control_rect.zw;
	vec2 rim = min(p - control_rect.xy, control_rect.xy + control_rect.zw - p);
	// a passagem do mapa para as colinas leva 6 m e segue as manchas do chão
	float inside = smoothstep(1.0, 7.0, min(rim.x, rim.y));
	vec3 n = normalize(world_n);
	vec3 col = vec3(0.0);
	float ao = 1.0;
	float rough = 0.94;
	float puddle = 0.0;
	baked = 0.0;
	vec2 bump = vec2(0.0);
	float wet = v3_wind.w;
	if (inside < 0.999) {
		// além do quadrado das colinas (serras do fundo) a imagem continua espelhada
		vec2 q = (p - hills_rect.xy) / hills_rect.z;
		vec2 h = abs(mod(q + 1.0, 2.0) - 1.0);
		vec4 t = textureGrad(hills_tex, h, dx / hills_rect.z, dy / hills_rect.z);
		col = dec(t.rgb);
		ao = mix(t.a, 1.0, ridge * 0.6);
		baked = mix(dot(textureLod(hills_sun, h, 0.0), v3_phase), 1.0, ridge);
		if (use_normal && ridge < 0.5) {
			vec2 e = textureLod(hills_n, h, max(log2(dist / 90.0), 0.0)).rg * 2.0 - 1.0;
			n = normalize(vec3(e.x, 0.75, e.y) + n * vec3(0.35, 0.25, 0.35));
		}
		// grão de perto: pedregal e capim seco reais, só até onde dá para ver
		float grain = 1.0 - smoothstep(18.0, 70.0, dist);
		if (grain > 0.0) {
			float dryk = smoothstep(0.02, 0.09, col.g - col.b);
			vec3 g = layer(dryk > 0.5 ? 8.0 : 23.0, p, 0.31, dx, dy);
			float gl = dot(g, vec3(0.34));
			float mean = dryk > 0.5 ? 0.165 : 0.135;
			col *= mix(1.0, clamp(gl / mean, 0.45, 1.9), grain * 0.8);
		}
		// à distância o mesmo pedregal, em escala de encosta, segura o desenho das colinas
		float mid = smoothstep(22.0, 60.0, dist) * (1.0 - smoothstep(210.0, 330.0, dist));
		if (mid > 0.0) {
			float m = dot(layer(21.0, p.yx, 0.034, dx.yx, dy.yx), vec3(0.34));
			col *= mix(1.0, clamp(m / 0.20, 0.55, 1.6), mid * 0.65);
		}
	}
	if (inside > 0.001) {
		vec4 c = texture(control_tex, cuv);
		vec4 g = texture(ground_tex, cuv);
		float stony = g.a;
		// duas escalas do mesmo material: o desenho do ladrilho não se repete à vista
		float far = smoothstep(9.0, 30.0, dist);
		vec3 dirt = vec3(0.2);
		float kd = 0.0;
		vec3 wear = texture(wear_tex, p * 0.071).bga;
		float lump = (wear.x - 0.5) * 0.55 + (wear.z - 0.5) * 0.45;
		if (c.r > 0.06) {
			// cascalho e terra: as pedras maiores furam a camada de pó
			vec3 soil = layer(6.0, p, mix(0.483, 0.19, step(0.5, far)), dx, dy);
			float ks = 0.0;
			dirt = soil;
			if (stony > 0.12) {
				vec3 peb = layer(20.0, p.yx, 0.42, dx.yx, dy.yx);
				ks = smoothstep(0.38, 0.62, stony + (dot(peb, vec3(0.34)) - 0.17) * 1.9 + lump * 0.4);
				dirt = mix(soil, peb, ks);
			}
			kd = smoothstep(0.30, 0.66, c.r + ((dot(dirt, vec3(0.34)) - 0.15) * 1.6 + lump * 0.75) * smoothstep(0.0, 0.3, c.r) * smoothstep(1.0, 0.7, c.r));
		}
		vec3 pave = vec3(0.2);
		float kp = 0.0;
		if (c.g > 0.02) {
			pave = layer(5.0, p, 0.5, dx, dy);
			kp = smoothstep(0.38, 0.62, c.g + (dot(pave, vec3(0.34)) - 0.21) * 1.8 * smoothstep(0.02, 0.3, c.g) + lump * 0.25);
		}
		vec3 field = vec3(0.0);
		if (max(kd, kp) < 0.99) {
			// campo mediterrâneo: solo com capim ralo por baixo, verde só onde há umidade
			float d = c.b + lump * 0.55;
			float kg = 1.0 - smoothstep(0.30, 0.52, d);
			float ky = smoothstep(0.58, 0.78, d);
			if (kg + ky < 0.99) {
				field = layer(23.0, p, mix(0.385, 0.17, step(0.5, far)), dx, dy) * vec3(0.96, 0.95, 0.92);
			}
			if (kg > 0.01) {
				field = mix(field, layer(7.0, p, 0.41, dx, dy) * vec3(0.94, 0.86, 0.88), kg * 0.86);
			}
			if (ky > 0.01) {
				field = mix(field, layer(8.0, p.yx, 0.36, dx.yx, dy.yx) * vec3(0.88, 0.86, 0.90), ky * 0.92);
			}
		}
		vec3 inner = mix(field, dirt, kd);
		inner = mix(inner, pave * vec3(0.98, 0.96, 0.93), kp);
		inner *= g.rgb * 2.0;
		if (use_normal && dist < 40.0) {
			vec2 r = texture(relief_tex, cuv).rg * 2.0 - 1.0;
			float l = kp > 0.5 ? 5.0 : (kd > 0.5 ? (stony > 0.45 ? 20.0 : 6.0) : 23.0);
			float ns = kp > 0.5 ? 0.5 : (kd > 0.5 ? (stony > 0.45 ? 0.42 : 0.483) : 0.385);
#ifdef FAST
			// sem mapa de normais: só o relevo assado dos sulcos e pegadas
			vec3 t = vec3(0.5, 0.5, 0.9);
#else
			vec3 t = textureGrad(normal_tex, vec3(p * ns, l), dx * ns, dy * ns).rgb;
#endif
			float fade = 1.0 - smoothstep(16.0, 40.0, dist);
			bump = ((t.rg - 0.5) * vec2(1.7, -1.7) + r * 1.5) * fade;
			rough = t.b;
		}
		vec4 sm = texture(sun_mask, cuv);
		float k = inside;
		col = mix(col, inner, k);
		n = normalize(mix(n, normalize(world_n + vec3(bump.x, 0.0, bump.y)), k));
		// copas escurecem o chão sem virar mancha preta
		ao = mix(ao, c.a * c.a * 0.45 + c.a * 0.55, k);
		baked = mix(baked, dot(sm, v3_phase), k);
		puddle = wet * smoothstep(0.54, 0.70, wear.x + c.r * 0.16) * (1.0 - kp * 0.5) * k;
	}
	baked *= cloud_sun(world_pos);
	col *= 1.0 - wet * 0.36 - puddle * 0.24;
	rough = mix(mix(rough, 0.55, wet * 0.6), 0.10, puddle);
	vec3 lit = col * hemi_ambient(n) * bounce(ao, col);
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += col * fire_light(world_pos, n);
	}
	lit += v3_amb_sky.rgb * puddle * 0.10;
#ifdef FAST
	lit += col * v3_sun.rgb * (baked * max(dot(n, v3_sun_dir.xyz), 0.0));
	ALBEDO = finish(lit, fog_v);
#else
	ALBEDO = vec3(1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = finish(lit, fog_v);
	l_base = lit;
	l_color = col;
#endif
}

#ifndef FAST
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float s = min(ATTENUATION, baked);
		float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		vec3 lit = l_base + l_color * v3_sun.rgb * (s * nl);
		if (ROUGHNESS < 0.80) {
			float e = 2.0 / max(ROUGHNESS * ROUGHNESS * ROUGHNESS * ROUGHNESS, 0.002) - 2.0;
			lit += v3_sun.rgb * s * nl * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), e) * (e + 2.0) * 0.004;
		}
		DIFFUSE_LIGHT += sun_pass(lit, l_base, fog_v);
	}
}
#endif
