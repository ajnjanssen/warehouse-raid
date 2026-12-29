shader_type canvas_item;
uniform vec4 obstacles[80];
uniform int count;
uniform vec2 eye;
uniform vec2 center;
uniform vec2 span;
uniform float pain;
uniform float stress;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 facing;
uniform bool torch;
uniform sampler2D memory_map : filter_linear,repeat_disable;
uniform float trauma;
float luma(vec3 c){return dot(c,vec3(.299,.587,.114));}
void fragment(){
	vec2 dest = center + (UV-0.5)*span;
	vec2 ray = dest-eye;
	vec2 inv = 1.0/(ray+vec2(.00001));
	float darkness = smoothstep(13.,18.,length(ray));
	for(int i=0;i<count;i++){
		vec2 a=(obstacles[i].xy-eye)*inv;
		vec2 b=(obstacles[i].zw-eye)*inv;
		vec2 low=min(a,b);
		vec2 high=max(a,b);
		float enter=max(low.x,low.y);
		float leave=min(high.x,high.y);
		if(leave>=max(0.,enter) && enter<1. && leave<1. && leave>0.){
			darkness=1.;
			break;
		}
	}
	float edge=smoothstep(.22,.71,length(UV-.5));
	vec2 px=SCREEN_PIXEL_SIZE*1.1;
	vec3 color=texture(screen,SCREEN_UV).rgb;
	vec3 blurred=(texture(screen,SCREEN_UV+px*3.).rgb+texture(screen,SCREEN_UV-px*3.).rgb)*.5;
	color=mix(color,blurred,trauma*(.21+edge*.65));
	float gx=luma(texture(screen,SCREEN_UV+vec2(px.x,0.)).rgb)-luma(texture(screen,SCREEN_UV-vec2(px.x,0.)).rgb);
	float gy=luma(texture(screen,SCREEN_UV+vec2(0.,px.y)).rgb)-luma(texture(screen,SCREEN_UV-vec2(0.,px.y)).rgb);
	float ink=smoothstep(.165,.52,length(vec2(gx,gy)));
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))))-.5;
	float d=length(ray);
	float cone=smoothstep(.928,.98,dot(facing,ray/max(.001,d)))*smoothstep(.15,.65,d)*(1.-smoothstep(4.,13.,d));
	color=mix(vec3(luma(color)),color,.79)*vec3(1.015,1.,.976);
	color=pow(max(color,vec3(.0)),vec3(1.065))*(1.11-.49*edge);
	if(torch){color+=vec3(.17,.145,.105)*cone;}
	color*=1.-.37*ink;
	color+=grain*.017;
	color=mix(color,vec3(luma(color)*.65),stress*(.16+edge*.72));
	color=mix(color,vec3(.34,.025,.01),pain*edge*.78);
	float recall=texture(memory_map,(dest+vec2(22.,56.))/vec2(98.,83.)).r;
	vec3 fog=mix(vec3(.048,.052,.054)+color*.065,vec3(.065,.071,.074)+vec3(luma(color))*.32,recall);
	COLOR=vec4(mix(color*(1.-trauma*edge*.68),fog,darkness),1.);
}
