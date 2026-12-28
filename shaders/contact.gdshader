shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 offset=UV*2.0-1.0;
	float fade=1.0-smoothstep(0.0,1.0,length(offset));
	ALBEDO=vec3(.012,.009,.006);
	ALPHA=.74*fade;
}