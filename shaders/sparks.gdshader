shader_type canvas_item;
render_mode unshaded, blend_add;
// A slot in a circular GPU buffer holds the birth position and initial velocity.
// Age is measured against the presentation clock, which stops in pause.
uniform float clock;
uniform float intensity;
uniform bool reduced;
varying float fade;
varying flat float streak;
void vertex(){
	float age=clock-INSTANCE_CUSTOM.x;
	float life=abs(INSTANCE_CUSTOM.y);
	streak=INSTANCE_CUSTOM.y<0. ? 1. : 0.;
	float h=clamp(age/max(.001,life),0.,1.);
	vec2 v=INSTANCE_CUSTOM.zw;
	float seed=fract(34.57*v.y+v.x*.218);
	vec2 offset, dir, stretch;
	if(streak>0.){
		// Drag shortens the dashes. Bend their paths and align each with its tangent.
		float damp=exp(-3.4*age);
		float travel=(1.-damp)/3.4;
		vec2 bend=vec2(-v.y,v.x)*(seed-.5)*2.6*travel;
		offset=(v+bend)*travel;
		dir=normalize(v+2.*bend);
		float size=mix(.48,1.,fract(seed*17.));
		stretch=vec2(size+length(v)*damp*.0028,size*.48);
		fade=(1.-smoothstep(.30,1.,h))*intensity;
	}else{
		float damp=exp(-4.1*age);
		offset=v*(1.-damp)/4.1;
		// Parabolic flight above the deck with two progressively smaller bounces.
		float rise=max(0.,sin(h*5.3))*(1.-h)*(12.+30.*seed);
		rise+=max(0.,-sin(h*10.6))*smoothstep(.58,.61,h)*4.;
		offset.y-=rise;
		dir=normalize(v+vec2(.001,-143.*cos(h*5.3)*(1.-h)));
		float size=mix(.55,1.45,seed);
		stretch=vec2(size+length(v)*damp*.020,size)*vec2(1.,1.-h*.65);
		fade=(1.-h*h)*intensity;
	}
	VERTEX=offset+mat2(dir,vec2(-dir.y,dir.x))*(VERTEX*stretch);
	vec2 world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy*.5-vec2(20.,50.);
	if(world.x<0.||world.y<0.||world.x>800.||world.y>425.) fade=0.;
	if(age<0.||age>=life||(reduced && streak>0.)) VERTEX=vec2(0.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float q=max(0.,1.-dot(p,p));
	if(streak>0.){
		float tip=smoothstep(-.9,.5,p.x);
		float line=(1.-p.y*p.y)*(1.-smoothstep(.54,1.,abs(p.x)));
		COLOR=vec4(mix(COLOR.rgb,vec3(1.),.36*tip*q),COLOR.a*fade*line*(.55+.72*tip));
	}else{
		COLOR=vec4(mix(COLOR.rgb,vec3(1.),.41*q*q*fade),COLOR.a*fade*q*q);
	}
}
