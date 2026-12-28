shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D mask_tex : hint_default_black, filter_linear;

void fragment() {
	vec3 scene = texture(screen_tex, SCREEN_UV).rgb;
	vec3 mask = texture(mask_tex, SCREEN_UV).rgb;
	COLOR = vec4(scene * mask, 1.0);
}
