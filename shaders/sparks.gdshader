shader_type canvas_item;
render_mode unshaded, blend_add;
// A slot in a circular GPU buffer holds the birth position and initial velocity.
// Age is measured against the presentation clock, which stops in pause.
uniform float clock;
uniform float intensity;
varying float fade;
varying float seed;
void vertex(){
	float age=clock-INSTANCE_CUSTOM.x;
	float life=INSTANCE_CUSTOM.y;
	float h=clamp(age/max(.001,life),0.,1.);
	vec2 v=INSTANCE_CUSTOM.zw;
	seed=fract(34.57*v.y+v.x*.218);
	float damp=exp(-4.1*age);
	vec2 offset=v*(1.-damp)/4.1;
	// Parabolic flight above the deck with two progressively smaller bounces.
	float rise=max(0.,sin(h*5.3))*(1.-h)*(12.+30.*seed);
	rise+=max(0.,-sin(h*10.6))*smoothstep(.58,.61,h)*4.;
	offset.y-=rise;
	vec2 dir=normalize(v+vec2(.001,-143.*cos(h*5.3)*(1.-h)));
	float size=mix(.55,1.45,seed);
	vec2 stretch=vec2(size+length(v)*damp*.020,size)*vec2(1.,1.-h*.65);
	VERTEX=offset+mat2(dir,vec2(-dir.y,dir.x))*(VERTEX*stretch);
	fade=(1.-h*h)*intensity;
	vec2 world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy*.5-vec2(20.,50.);
	if(world.x<0.||world.y<0.||world.x>800.||world.y>425.) fade=0.;
	if(age<0.||age>=life||life<=0.) VERTEX=vec2(0.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float q=max(0.,1.-dot(p,p));
	COLOR=vec4(mix(COLOR.rgb,vec3(1.),.41*q*q*fade),COLOR.a*fade*q*q);
}
