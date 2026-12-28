shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.30, 0.31, 0.29, 1.0);
uniform float texture_scale = 180.0;
uniform float normal_strength = 0.85;
uniform float grain_amount = 0.075;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV * texture_scale;
	float broad = value_noise(uv * 0.08);
	float medium = value_noise(uv * 0.75);
	float grain = value_noise(uv * 13.0);
	float height_field = broad * 0.54 + medium * 0.34 + grain * 0.12;
	float variation = (broad - 0.5) * 0.20 + (medium - 0.5) * 0.13 + (grain - 0.5) * grain_amount;
	COLOR = vec4(base_color.rgb + variation, base_color.a);
	vec2 gradient = vec2(dFdx(height_field), dFdy(height_field)) * normal_strength;
	NORMAL = normalize(vec3(-gradient, 1.0));
}
