shader_type sky;
// Céu fotográfico (Poly Haven, CC0): só o hemisfério de cima, com o sol no centro
// da imagem, já em cor de tela; gira para o azimute da fase. Duas fases misturadas na transição.
#include "common.gdshaderinc"
uniform sampler2D sky_a : filter_linear, repeat_enable;
uniform sampler2D sky_b : filter_linear, repeat_enable;
uniform float blend = 0.0;
uniform float yaw_a = 0.0;
uniform float yaw_b = 0.0;
uniform vec4 veil = vec4(0.6, 0.6, 0.6, 0.0);
uniform vec3 grade = vec3(1.0);

vec3 pano(sampler2D s, vec3 d, float yaw) {
	float u = atan(d.x, -d.z) / TAU + yaw / TAU + 0.5;
	float v = 1.0 - asin(clamp(d.y, 0.0, 1.0)) / (PI * 0.5);
	return textureLod(s, vec2(u, clamp(v, 0.002, 0.998)), 0.0).rgb;
}

vec3 photo(vec3 d) {
	vec3 c = pano(sky_a, d, yaw_a);
	if (blend > 0.001) {
		c = mix(c, pano(sky_b, d, yaw_b), blend);
	}
	return c;
}

// O sol está pintado na foto, então ela não pode girar. As nuvens deslizam com o vento em
// duas amostras alternadas: cada uma volta ao começo quando está invisível.
vec3 drifting(vec3 d) {
	float k = v3_clouds.y * smoothstep(0.06, 0.40, d.y) * (1.0 - smoothstep(0.80, 0.95, dot(d, v3_sun_dir.xyz)));
	if (k < 0.004) {
		return photo(d);
	}
	vec3 along = vec3(v3_wind.x, 0.0, v3_wind.y) * d.y * k * 0.16;
	float a = fract(TIME / 48.0);
	float b = fract(a + 0.5);
	return mix(photo(normalize(d - along * (a - 0.5))), photo(normalize(d - along * (b - 0.5))), abs(a * 2.0 - 1.0));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 c = drifting(d);
	c = mix(c * grade, veil.rgb, veil.a);
	// a bruma do horizonte emenda com a neblina das serras, dourada para o lado do sol
	float s = max(dot(d, v3_sun_dir.xyz), 0.0);
	vec3 low = tone(mix(v3_fog.rgb, v3_haze.rgb, s * s * s));
	c = mix(low, c, smoothstep(-0.02, 0.24, d.y) * 0.75 + smoothstep(0.0, 0.07, d.y) * 0.25);
	COLOR = c;
}
