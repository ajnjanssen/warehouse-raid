shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color;
uniform float seed_value;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7)) + seed_value) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - vec2(.5)) * 2.;
	float angle = atan(p.y, p.x);
	float edge = .31 + .051*sin(5.*angle+seed_value) + .038*sin(9.*angle) + .027*cos(17.*angle);
	float radius = length(p*vec2(.91,1.22));
	float grain = hash(floor(p*49.));
	float wet = 1.-smoothstep(edge-.025,edge+.042,radius+.035*grain);
	vec2 cells = p*vec2(6.,8.);
	vec2 id = floor(cells);
	vec2 local = fract(cells)-.22-.56*vec2(hash(id),hash(id+3.1));
	float drop = 1.-smoothstep(.05,.21,length(local)+.095*hash(id+7.));
	drop *= step(.58,hash(id+5.))*(1.-smoothstep(.52,.98,radius));
	float streak = (1.-smoothstep(.0,.075,abs(sin(14.*angle+seed_value)))) * (1.-smoothstep(.32,.68,radius));
	float coverage=max(max(drop,wet),streak);
	if (coverage<.04) discard;
	ALBEDO=tint.rgb*(.64+.35*grain);
	ROUGHNESS=.72;
	ALPHA=.88*coverage;
}
