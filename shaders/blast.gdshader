shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float phase;
float hash(vec2 p){return fract(sin(dot(p,vec2(34.56,87.61)))*43758.55);}
float n(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float haze=n(p*3.+phase)*.55+n(p*8.-phase*1.6)*.24+n(p*19.)*.16+n(p*44.)*.05;
	float d=length(p)+.49*(haze-.45);
	float fire=(1.-smoothstep(.2,.82,d))*(1.-smoothstep(.0,.48,phase));
	float heat=fire*(1.-smoothstep(.14,.54,haze));
	vec3 soot=mix(vec3(.045,.037,.027),vec3(.32,.276,.23),haze);
	ALBEDO=soot+vec3(3.75,1.22,.19)*heat+vec3(1.34,.32,.018)*fire;
	ALPHA=(1.-smoothstep(.28,.92,d))*(1.-smoothstep(.1,1.,phase))*.94;
}
