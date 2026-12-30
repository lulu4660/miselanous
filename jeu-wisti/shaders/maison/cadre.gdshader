shader_type spatial;
// Le cadre autour du meuble choisi, tracé dans la pièce.
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;

void fragment() {
	ALBEDO = COLOR.rgb * 1.15;
	ALPHA = COLOR.a * (0.80 + 0.20 * sin(TIME * 4.0));
}
