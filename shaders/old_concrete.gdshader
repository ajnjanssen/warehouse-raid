shader_type spatial;
render_mode diffuse_burley;
varying vec3 wp;
uniform bool wall=false;
float hash(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.1030,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	vec2 p=wp.xz+wp.y*.25;
	float grit=noise(p*53.);
	float mottled=noise(p*1.6)*.53+noise(p*6.7)*.29+grit*.11;
	float dust=noise(p*.34)*.76+mottled*.24;
	bool tiles=p.x<21. && p.y> -16.;
	vec2 tileid=p/(tiles?.86:3.55);
	vec2 seam=abs(fract(tileid)-.5);
	float ridge=smoothstep(.48,.498,max(seam.x,seam.y)+.012*(grit-.5));
	float fracture=abs(noise(p*.58+mottled*.14)+.13*noise(p*4.)-.54);
	float crack=(1.-smoothstep(.0,.015,fracture))*smoothstep(.39,.66,noise(p*.67));
	vec3 base=tiles?vec3(.319,.309,.256):vec3(.243,.228,.201);
	if(p.x>34.)base=vec3(.239,.222,.187);
	if(p.y< -35.)base=vec3(.196,.208,.203);
	if(wall)base=vec3(.175,.176,.149);
	base*=.58+.29*hash(floor(tileid))+.68*mottled;
	float stripe=1.-smoothstep(.034,.059,abs(abs(mod(p.x+5.,10.)-5.)-1.6));
	if(!tiles && !wall)base=mix(base,vec3(.53,.32,.073),stripe*smoothstep(.37,.65,mottled)*.78);
	base=mix(base,vec3(.115,.065,.037),smoothstep(.56,.81,dust)*.72);
	float oil=1.-smoothstep(.175,.28,dust);
	base*=1.-.56*oil;
	base*=1.-ridge*(.28+mottled*.28);
	base*=1.-crack*.82;
	base*=.875+grit*.21;
	ALBEDO=base;
	ROUGHNESS=.88-oil*.58;
}
