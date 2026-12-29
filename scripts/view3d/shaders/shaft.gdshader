shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Feixe de luz entre as copas e pela janela: uma carta comprida que gira em torno do próprio
// eixo para encarar a câmera. O eixo é a coluna Y da instância.
// INSTANCE_CUSTOM = (largura, comprimento, força, semente).
#include "common.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// 1 = janela de um interior, onde não há sol: usa a luz do cômodo
uniform float indoor = 0.0;

varying float power;
varying float seed;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 along = normalize(MODEL_MATRIX[1].xyz);
	vec3 mid = base + along * INSTANCE_CUSTOM.y * 0.5;
	vec3 to = mid - CAMERA_POSITION_WORLD;
	float d = length(to);
	vec3 side = normalize(cross(along, to / d) + vec3(0.0001, 0.0, 0.0));
	vec3 w = base + side * VERTEX.x * INSTANCE_CUSTOM.x + along * (VERTEX.y + 0.5) * INSTANCE_CUSTOM.y;
	// aparece mais contra o sol; some colado à câmera (senão enche a tela) e ao longe
	float against = 0.22 + 0.78 * smoothstep(-0.2, 0.9, dot(to / d, along));
	power = INSTANCE_CUSTOM.z * mix(against * smoothstep(2.5, 8.0, d) * (1.0 - smoothstep(22.0, 32.0, d)) * cloud_sun(mid), 1.0, indoor);
	// carta vista de topo vira uma mancha: some
	power *= smoothstep(0.02, 0.25, 1.0 - abs(dot(to / d, along)));
	seed = INSTANCE_CUSTOM.w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float ray = texture(noise, vec2(UV.x * 0.55 + seed + TIME * 0.004, seed * 3.7 + UV.y * 0.02)).r;
	float a = (1.0 - x * x) * (1.0 - x) * smoothstep(0.30, 0.70, ray);
	a *= smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.35, UV.y);
	vec3 light = mix(v3_sun.rgb, vec3(1.0, 0.86, 0.62) * v3_amb_sky.rgb * 1.3, indoor);
	// a soma acontece já na cor da tela: a luz passa antes pela curva, senão vira laranja puro
	ALBEDO = tone(light * 0.7) * a * power;
	ALPHA = 1.0;
}
