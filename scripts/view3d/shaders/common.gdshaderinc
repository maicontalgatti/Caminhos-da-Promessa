// Luz comum da versão 3D, toda calculada aqui, em espaço linear.
//
// O renderizador Compatibility do Godot 4.7 entrega as texturas sem converter e soma
// as luzes em espaço gama (medido em docs/3d/ARCHITECTURE_3D.md), o que lava a imagem.
// Por isso: dec() abre as texturas para luz linear, os materiais somam ambiente, sol e
// fogueiras, e finish() aplica neblina, curva filmic e volta para a tela. Assim também
// não é preciso o quadro intermediário do motor, ~2 ms em 1080p numa Intel UHD.
//
// - completo: o motor só diz onde há sombra dinâmica (ATTENUATION);
// - FAST (níveis Mínimo e Baixo): sol e sombras assados, uma passada só.
//
// A luz ambiente é um hemisfério (céu em cima, rebote quente do chão embaixo)
// multiplicado pela luz indireta assada.
global uniform vec4 v3_amb_sky;
global uniform vec4 v3_amb_ground;
// xy = direção do vento, z = força, w = umidade do chão (0 seco, 1 encharcado)
global uniform vec4 v3_wind;
global uniform vec3 v3_player;
// cor do sol (linear, com a energia) e direção até ele
global uniform vec4 v3_sun;
global uniform vec4 v3_sun_dir;
// peso de cada fase do dia nas luzes assadas (manhã, dia, tarde, noite)
global uniform vec4 v3_phase;
// neblina: cor e densidade; cor na direção do sol e quanto ela rareia com a altura
global uniform vec4 v3_fog;
global uniform vec4 v3_haze;
// nuvens: x = quanto a sombra delas tira do sol, y = quanto o desenho do céu se move,
// z = meia largura (m) sem copas entre a câmera e a ação, nas cenas dirigidas
global uniform vec4 v3_clouds;
// água larga: x = altura das ondas (m), y = relógio delas (s), z = tempestade (0..1)
global uniform vec4 v3_sea;
// fogueiras acesas: posição e força
global uniform vec4 v3_fire0;
global uniform vec4 v3_fire1;
// cor da segunda fogueira e alcance dela ao quadrado: numa cena, ela vira o clarão
global uniform vec4 v3_glow;

const float LAYER_SIZE[28] = float[](2.6, 2.0, 1.5, 1.8, 0.5, 2.0, 2.07, 2.0, 2.0, 4.0, 0.27, 0.27, 2.5, 0.5, 0.4, 1.0, 1.7, 0.33, 0.3, 0.3, 2.4, 3.2, 2.2, 2.6, 1.0, 1.0, 1.0, 1.6);
const vec3 FIRE = vec3(1.0, 0.42, 0.12);

vec3 hemi_ambient(vec3 world_n) {
	float k = clamp(world_n.y * 0.5 + 0.5, 0.0, 1.0);
	return mix(v3_amb_ground.rgb, v3_amb_sky.rgb, k * k * (3.0 - 2.0 * k));
}

// Rebote entre superfícies: em cantos fechados a luz que sobra ganha a cor do material.
vec3 bounce(float ao, vec3 albedo) {
	vec3 a = 2.0404 * albedo - 0.3324;
	vec3 b = -4.7951 * albedo + 0.6417;
	vec3 c = 2.7552 * albedo + 0.6903;
	return max(vec3(ao), ((ao * a + b) * ao + c) * ao);
}

float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// Perspectiva aérea: rala no alto, densa no vale, dourada para o lado do sol.
vec4 aerial(vec3 w, vec3 cam) {
	vec3 d = w - cam;
	float len = length(d);
	float thin = exp(-max(w.y * 0.5 + cam.y * 0.5, 0.0) * v3_haze.w);
	float f = 1.0 - exp(-max(len - 6.0, 0.0) * v3_fog.w * thin);
	float s = max(dot(d / max(len, 0.01), v3_sun_dir.xyz), 0.0);
	return vec4(mix(v3_fog.rgb, v3_haze.rgb, s * s * s), f);
}

vec3 fire_light(vec3 w, vec3 n) {
	vec3 a = v3_fire0.xyz - w;
	vec3 b = v3_fire1.xyz - w;
	float da = dot(a, a);
	float db = dot(b, b);
	float la = v3_fire0.w * clamp(dot(n, a) * inversesqrt(da) * 0.6 + 0.4, 0.0, 1.0) * max(1.0 - da / 49.0, 0.0) / (0.5 + da * 0.55);
	float r = db / v3_glow.w;
	float lb = v3_fire1.w * clamp(dot(n, b) * inversesqrt(db) * 0.6 + 0.4, 0.0, 1.0) * max(1.0 - r, 0.0) / (0.5 + r * 27.0);
	return FIRE * la + v3_glow.rgb * lb;
}

// Sombra das nuvens que passam: 1 = sol aberto. A mancha depende só do ponto e do tempo,
// então chão, casas, copas e gente escurecem juntos. A velocidade é fixa: se seguisse a
// força do vento, as manchas saltariam a cada mudança de tempo.
float cloud_sun(vec3 w) {
	if (v3_clouds.x <= 0.0) {
		return 1.0;
	}
	vec2 p = w.xz - v3_sun_dir.xz / max(v3_sun_dir.y, 0.2) * w.y - v3_wind.xy * TIME * 1.6;
	p *= 0.085;
	p += vec2(sin(p.y * 1.7 + 1.3), sin(p.x * 1.3 + 4.1)) * 0.55;
	float n = sin(p.x) * sin(p.y * 0.83 + 0.7) + 0.45 * sin(p.x * 2.3 + p.y * 1.1) * sin(p.y * 2.9 - p.x * 0.6);
	return 1.0 - v3_clouds.x * smoothstep(-0.10, 0.50, n);
}

// sRGB -> linear, para tudo o que vem de textura de cor.
vec3 dec(vec3 c) {
	return c * (c * (c * 0.305306 + 0.682171) + 0.012523);
}

// Curva filmic de Hejl e Burgess-Dawson, já com a conversão para a tela: sombras com
// detalhe e altas luzes que não estouram. O segundo termo compensa o escurecimento que
// o motor aplica aos tons quase pretos ao copiar o quadro.
vec3 tone(vec3 x) {
	vec3 c = (x * (6.2 * x + 0.5)) / (x * (6.2 * x + 1.7) + 0.06);
	vec3 k = max(vec3(1.0) - c * 4.0, vec3(0.0));
	return c + 0.0285 * k * k;
}

// O inverso de tone(): foto já em cor de tela (o céu) de volta para luz linear.
vec3 untone(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(0.97));
	vec3 a = 6.2 * (vec3(1.0) - c);
	vec3 b = vec3(0.5) - 1.7 * c;
	return (sqrt(b * b + a * 0.24 * c) - b) / (2.0 * a);
}

// Foto do céu (só o hemisfério de cima, sol no centro) vista na direção d.
vec3 pano(sampler2D s, vec3 d, float yaw) {
	float u = atan(d.x, -d.z) / 6.2831853 + yaw / 6.2831853 + 0.5;
	float v = 1.0 - asin(clamp(d.y, 0.0, 1.0)) / 1.5707963;
	return textureLod(s, vec2(u, clamp(v, 0.002, 0.998)), 0.0).rgb;
}

vec3 finish(vec3 lit, vec4 fog) {
	return tone(mix(lit, fog.rgb, fog.a));
}

// O que a passada do sol (com sombra dinâmica) precisa somar por cima da luz de base.
// O motor converte só essa passada para a tela; a potência aqui é a inversa exata.
vec3 sun_pass(vec3 lit, vec3 base, vec4 fog) {
	vec3 d = max(finish(lit, fog) - finish(base, fog), vec3(0.0));
	return pow((d + 0.055) / 1.055, vec3(2.4));
}


// Árvore entre a câmera (de fora) e o viajante abre inteira: 1 = árvore normal, 0 = só
// o tronco baixo. `root` = pé da árvore. Em primeira pessoa e na sombra não muda nada.
float tree_open(vec3 root, vec3 cam) {
	vec2 to = v3_player.xz - cam.xz;
	float len2 = dot(to, to);
	if (len2 < 1.5) {
		return 1.0;
	}
	float along = dot(root.xz - cam.xz, to) / len2;
	float off = length(root.xz - cam.xz - to * clamp(along, 0.0, 1.0));
	return max(smoothstep(1.3 + v3_clouds.z, 2.5 + v3_clouds.z, off), smoothstep(0.84, 0.98, along));
}
