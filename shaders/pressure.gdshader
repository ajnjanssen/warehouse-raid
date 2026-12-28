shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float phase;
void fragment(){
	float r=length(UV-.5);
	float front=phase*.47-r;
	float bands=1.-smoothstep(.0,.009,abs(mod(front+.032,.064)-.032));
	ALBEDO=vec3(.88,.81,.65);
	ALPHA=.22*bands*smoothstep(-.012,.0,front)*(1.-smoothstep(.11,.16,front))*(1.-phase);
}
