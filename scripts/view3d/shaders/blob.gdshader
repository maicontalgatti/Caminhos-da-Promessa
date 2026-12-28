shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;
// Sombra de contato sob personagens, quando a sombra dinâmica está desligada.
uniform float strength = 0.55;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.03, 0.022, 0.016);
	ALPHA = (1.0 - smoothstep(0.10, 1.0, d)) * strength;
}
