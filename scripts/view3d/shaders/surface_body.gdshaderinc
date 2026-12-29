// Superfície única do cenário e dos objetos: um array de materiais, duas camadas
// por vértice (UV2) misturadas pelo desgaste (COLOR.g), sujeira (a) e luz indireta (r).
// CUSTOM0 = sol assado por vértice, uma fase por componente (só no cenário fixo).
#include "common.gdshaderinc"

uniform sampler2DArray albedo_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_tex : filter_linear_mipmap, repeat_enable;
// R trincas, G água escorrida, B manchas, A pó fino
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D sun_mask : filter_linear, repeat_disable, hint_default_white;
uniform vec4 control_rect = vec4(-10.0, -10.0, 80.0, 60.0);
// já em luz linear: o motor não converte arrays de cor
uniform vec4 palette[16];
uniform float normal_amount = 1.0;
uniform bool baked_sun = false;
// tronco e galhos: recolhem quando a árvore tapa o viajante
uniform bool plant = false;

varying flat vec2 layers;
varying flat vec2 inv_size;
varying flat int pal;
varying vec3 world_pos;
varying vec3 world_n;
varying float sun_v;
varying vec4 fog_v;
varying float depth_v;
varying float cloud_v;
#ifndef FAST
varying vec3 l_base;
varying vec3 l_color;
#endif

void vertex() {
	layers = floor(vec2(UV2.x, UV2.y) + 0.5);
	inv_size = vec2(1.0 / LAYER_SIZE[int(layers.x)], 1.0 / LAYER_SIZE[int(layers.y)]);
	pal = int(COLOR.b * 255.0 + 0.5);
	if (plant && PROJECTION_MATRIX[3][3] == 0.0) {
		float k = mix(1.0, tree_open(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD), smoothstep(0.55, 1.0, VERTEX.y));
		VERTEX = vec3(VERTEX.x * k, mix(min(VERTEX.y, 0.9), VERTEX.y, k), VERTEX.z * k);
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (baked_sun) {
		sun_v = dot(CUSTOM0, v3_phase);
	} else {
		vec2 q = (world_pos.xz - control_rect.xy) / control_rect.zw;
		float seen = clamp(dot(textureLod(sun_mask, q, 2.0), v3_phase) * 1.2, 0.35, 1.0);
		sun_v = clamp(dot(world_n, v3_sun_dir.xyz), 0.0, 1.0) * seen;
	}
	cloud_v = cloud_sun(world_pos);
	sun_v *= cloud_v;
	fog_v = aerial(world_pos, CAMERA_POSITION_WORLD);
	depth_v = distance(world_pos, CAMERA_POSITION_WORLD);
}

void fragment() {
	int la = int(layers.x);
	vec4 wear = texture(wear_tex, abs(world_n.y) > 0.8 ? world_pos.xz * 0.31 : UV * 0.333);
	vec3 a = dec(texture(albedo_tex, vec3(UV * inv_size.x, layers.x)).rgb);
	// a camada de baixo aparece com borda nítida e irregular, como reboco que caiu
	float lum = dot(a, vec3(0.34));
	bool two = abs(layers.x - layers.y) > 0.5;
	float m = two ? COLOR.g + (wear.b - 0.5) * 0.75 + (0.5 - lum) * 0.22 + wear.r * 0.10 : 0.0;
	float w = smoothstep(0.50, 0.56, m);
	float lip = smoothstep(0.38, 0.50, m) * (1.0 - w);
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec3 c = a;
	if (w > 0.0) {
		c = mix(a, dec(textureGrad(albedo_tex, vec3(UV * inv_size.y, layers.y), dx * inv_size.y, dy * inv_size.y).rgb), w);
	}
	c *= 1.0 - lip * 0.18;
	c *= 1.0 - (1.0 - smoothstep(0.56, 0.68, m)) * w * 0.42;
	// manchas largas: nenhum material fica de uma cor só
	c *= mix(vec3(0.80, 0.80, 0.81), vec3(1.16, 1.14, 1.10), wear.b) * mix(0.93, 1.07, wear.a);
	float wall = 1.0 - smoothstep(0.35, 0.75, abs(world_n.y));
	if (la == 0) {
		// reboco: trincas, água escorrida do beiral e barro respingado
		c *= 1.0 - wear.r * 0.50 * wall * (1.0 - w);
		c = mix(c, c * vec3(0.70, 0.66, 0.60), wear.g * wall * (1.0 - w) * clamp(COLOR.a * 1.1 + 0.16, 0.0, 0.8));
	}
	vec3 n = vec3(0.5, 0.5, 0.9);
	float dist = depth_v;
	if (normal_amount > 0.0 && dist < 45.0) {
		float ns = w > 0.5 ? inv_size.y : inv_size.x;
		n = textureGrad(normal_tex, vec3(UV * ns, w > 0.5 ? layers.y : layers.x), dx * ns, dy * ns).rgb;
	}
	float rough = n.b;
	float spec = 0.30;
	bool water = pal == 15;
	if (pal > 0) {
		vec4 t = palette[pal];
		// tecido tingido em casa: a cor varia de um ponto a outro e desbota onde o sol bate
		vec3 dyed = t.rgb * (0.40 + 1.05 * sqrt(dot(a, vec3(0.33)))) * mix(0.80, 1.18, wear.b);
		c = mix(c, dyed, t.a);
		if (water) {
			float r = sin(world_pos.x * 23.0 + TIME * 1.3) * sin(world_pos.z * 19.0 - TIME * 1.1);
			n.rg = vec2(0.5) + r * 0.05;
			rough = 0.08;
			spec = 0.7;
		}
	}
	if (!two && !water) {
		// desbotado do sol: perde cor e clareia um pouco, sem virar branco
		float grey = dot(c, vec3(0.30, 0.55, 0.15));
		c = mix(c, mix(c, vec3(grey) * vec3(1.10, 1.03, 0.93), 0.45) * 1.22 + 0.006, COLOR.g * (0.35 + 0.85 * wear.b) * 0.8);
	}
	// sujeira: terra subindo da base e fuligem, quebrada pelo ruído
	float dirt = clamp(COLOR.a * (0.40 + wear.b * 0.75 + wear.a * 0.45), 0.0, 1.0);
	c = mix(c, c * vec3(0.60, 0.52, 0.43) + vec3(0.022, 0.017, 0.012), dirt);
	// pó pousado no que está virado para cima
	if (!water) {
		float dust = smoothstep(0.55, 0.96, world_n.y) * smoothstep(0.30, 0.75, wear.b * 0.6 + wear.a * 0.4) * (la == 10 || la == 11 ? 0.12 : 0.34);
		c = mix(c, vec3(0.262, 0.205, 0.145), dust);
	}
	float wet = v3_wind.w * clamp(world_n.y * 1.4 - 0.1, 0.0, 1.0);
	c *= 1.0 - wet * 0.38;
	rough = mix(rough, 0.34, wet * 0.8);
	float ao = COLOR.r;
	vec3 lit = c * hemi_ambient(world_n) * bounce(ao, c);
	// pano fino contra o sol acende por baixo
	if (la == 10 || la == 11) {
		lit += c * v3_sun.rgb * cloud_v * max(-world_n.y, 0.0) * (la == 10 ? 0.22 : 0.16) * max(v3_sun_dir.y, 0.0);
	}
	if (v3_fire0.w + v3_fire1.w > 0.0) {
		lit += c * fire_light(world_pos, world_n);
	}
#ifdef FAST
	lit += c * v3_sun.rgb * sun_v;
	if (rough < 0.5) {
		vec3 view_w = normalize(CAMERA_POSITION_WORLD - world_pos);
		lit += v3_sun.rgb * sun_v * pow(max(dot(world_n, normalize(view_w + v3_sun_dir.xyz)), 0.0), 60.0) * spec;
		lit += v3_amb_sky.rgb * 0.10 * spec;
	}
	ALBEDO = finish(lit, fog_v);
#else
	bool woven = la == 10 || la == 11 || la == 17;
	ALBEDO = vec3(1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = normal_amount * (woven ? 0.35 * (1.0 - smoothstep(3.0, 12.0, dist)) : 1.0);
	EMISSION = finish(lit, fog_v);
	l_base = lit;
	l_color = c;
#endif
}

#ifndef FAST
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// perto, sombra dinâmica nítida; além dela, o sol assado por vértice
		float far = smoothstep(16.0, 28.0, depth_v);
		float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		float s = min(ATTENUATION, 1.0) * cloud_v;
		vec3 lit = l_base + l_color * v3_sun.rgb * mix(s * nl, sun_v, far);
		if (ROUGHNESS < 0.80) {
			float a = max(ROUGHNESS * ROUGHNESS, 0.03);
			float e = 2.0 / (a * a) - 2.0;
			lit += v3_sun.rgb * s * nl * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), e) * (e + 2.0) * 0.004;
		}
		DIFFUSE_LIGHT += sun_pass(lit, l_base, fog_v);
	}
}
#endif
