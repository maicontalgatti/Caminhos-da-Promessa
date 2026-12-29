// Personagens: mesma biblioteca de materiais do cenário, com cores por parte
// (pele, túnica, manto...) e pele com luz mais macia. COLOR = (oclusão, lábio, parte, -).
#include "common.gdshaderinc"

// STUDIO: luz fixa dos retratos, sempre a mesma, seja qual for a hora no jogo
#ifdef STUDIO
#define SUN_RGB vec3(1.50, 1.30, 1.06)
#define SUN_DIR vec3(0.51, 0.56, 0.65)
#define AMBIENT(n) mix(vec3(0.17, 0.14, 0.11), vec3(0.40, 0.45, 0.55), (n).y * 0.5 + 0.5)
#define MIST vec4(0.0)
#else
#define SUN_RGB v3_sun.rgb
#define SUN_DIR v3_sun_dir.xyz
#define AMBIENT(n) hemi_ambient(n)
#define MIST fog_v
#endif

uniform sampler2DArray albedo_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_enable;
// já em luz linear: o motor não converte arrays de cor
uniform vec4 part_color[12];
uniform float normal_amount = 1.0;
// quanto de sol chega aonde a pessoa está (sombra assada do chão, lida pelo jogo)
uniform float sun_here = 1.0;
uniform float fade = 1.0;
// altura do chão sob a pessoa
uniform float foot = 0.0;

varying flat vec2 layer;
varying flat int part;
varying vec3 world_n;
varying float skin;
varying vec3 world_pos;
varying vec4 fog_v;
// sol que chega à pessoa: sombra assada do chão e nuvem que passa
varying float sun_v;
#ifndef FAST
varying vec3 l_base;
varying vec3 l_color;
varying float l_spec;
#endif

void vertex() {
	layer = vec2(floor(UV2.x + 0.5), 0.0);
	layer.y = 1.0 / LAYER_SIZE[int(layer.x)];
	part = int(COLOR.b * 255.0 + 0.5);
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fog_v = aerial(world_pos, CAMERA_POSITION_WORLD);
#ifdef STUDIO
	sun_v = sun_here;
#else
	sun_v = sun_here * cloud_sun(world_pos);
#endif
}

void fragment() {
	if (fade < 0.99 && fade < ign(FRAGCOORD.xy)) {
		discard;
	}
	vec3 t = texture(albedo_tex, vec3(UV * layer.y, layer.x)).rgb;
	vec3 n = vec3(0.5, 0.5, 0.85);
	if (normal_amount > 0.0) {
		n = texture(normal_tex, vec3(UV * layer.y, layer.x)).rgb;
	}
	vec3 base = part_color[clamp(part, 0, 11)].rgb;
	float lum = dot(t, vec3(0.333));
	skin = part == 0 ? 1.0 : 0.0;
	vec3 c;
	float rough = n.b;
	float spec = 0.25;
	if (part == 0) {
		c = base * (0.92 + 0.36 * lum);
		c = mix(c, c * vec3(0.92, 0.55, 0.50), clamp(COLOR.g * 1.6, 0.0, 1.0));
		rough = 0.62;
		spec = 0.36;
	} else if (part == 8 || part == 9) {
		c = base;
		rough = 0.12;
		spec = 0.6;
	} else {
		// o pano nunca é liso: trama clara e escura e desbotado irregular
		vec4 worn = texture(wear_tex, UV * 0.62);
		// tintura natural: menos viva que a cor pura, e gasta pelo sol
		base = mix(base, vec3(dot(base, vec3(0.30, 0.55, 0.15))) * vec3(1.08, 1.0, 0.90), 0.38) * 0.76;
		c = base * (0.42 + 1.05 * lum) * mix(0.80, 1.16, worn.b) * mix(0.94, 1.06, worn.a);
		// poeira da estrada na barra da roupa e nos pés
		float hem = (1.0 - smoothstep(0.02, 0.55, world_pos.y - foot)) * (0.35 + 0.65 * worn.b);
		c = mix(c, vec3(0.225, 0.172, 0.118), hem * 0.42);
		spec = 0.16;
	}
	float ao = COLOR.r;
	vec3 lit = c * AMBIENT(world_n) * bounce(mix(ao, 1.0, 0.10), c);
	c *= mix(0.55, 1.0, smoothstep(0.1, 0.6, ao));
#ifndef STUDIO
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += c * fire_light(world_pos, normalize(world_n));
	}
#endif
#ifdef FAST
	vec3 wn = normalize(world_n);
	float nl = dot(wn, SUN_DIR);
	vec3 wrap = mix(vec3(clamp(nl, 0.0, 1.0)), clamp((vec3(nl) + vec3(0.28, 0.21, 0.18)) / vec3(1.28, 1.21, 1.18), 0.0, 1.0), skin);
	lit += c * SUN_RGB * sun_v * wrap;
	if (rough < 0.7) {
		vec3 view_w = normalize(CAMERA_POSITION_WORLD - world_pos);
		float h = max(dot(wn, normalize(view_w + SUN_DIR)), 0.0);
		lit += SUN_RGB * sun_v * spec * (rough < 0.2 ? pow(h, 120.0) * 0.8 : pow(h, 14.0) * 0.06) * max(nl, 0.0);
	}
	ALBEDO = finish(lit, MIST);
#else
	ALBEDO = vec3(1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = normal_amount * (part == 0 ? 0.35 : 0.45);
	EMISSION = finish(lit, fog_v);
	l_base = lit;
	l_color = c;
	l_spec = spec;
#endif
}

#ifndef FAST
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		float s = min(ATTENUATION, 1.0) * sun_v;
		// a pele espalha a luz: o limite da sombra é mais largo e avermelhado
		vec3 wrap = mix(vec3(clamp(nl, 0.0, 1.0)), clamp((vec3(nl) + vec3(0.28, 0.21, 0.18)) / vec3(1.28, 1.21, 1.18), 0.0, 1.0), skin);
		vec3 lit = l_base + l_color * v3_sun.rgb * s * wrap;
		float a = max(ROUGHNESS * ROUGHNESS, 0.02);
		float e = 2.0 / (a * a) - 2.0;
		lit += v3_sun.rgb * s * clamp(nl, 0.0, 1.0) * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), e) * (e + 2.0) * 0.012 * l_spec;
		DIFFUSE_LIGHT += sun_pass(lit, l_base, fog_v);
	}
}
#endif
