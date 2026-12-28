shader_type canvas_item;

uniform float intensity = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.25, 1.2, length(p));
	COLOR = vec4(0.45, 0.0, 0.0, edge * intensity);
}
