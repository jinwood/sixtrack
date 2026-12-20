shader_type canvas_item;
render_mode unshaded;
#include "res://phosphor/palette.gdshaderinc"
uniform float clock;
uniform float volley_phase;
uniform int genre;
uniform vec3 accent;
uniform float strength;
uniform float rage;
uniform float flash;
uniform vec2 look;
varying float opacity;
void vertex() { opacity=COLOR.a; }
float fold(float angle,float n){return abs(fract(angle*n+.5)-.5)*TAU/n;}
float wire(float d,float w){return 1.-smoothstep(w-.42,w+.42,abs(d));}
float glow(float v){return 1./(1.+v*v);}
void fragment(){
	vec2 p=(UV-.5)*158.;
	float d=length(p);
	float a=atan(p.y,p.x+.001)/TAU;
	float charge=smoothstep(.6,.99,volley_phase);
	float kick=exp(-volley_phase*21.)*strength;
	float hit=opacity<1. ? 0. : flash*strength;
	vec3 hot=mix(mix(ink_enemy,accent,genre==1 ? 0. : .66),vec3(1.,.07,.19),.6*rage);
	vec3 cool=mix(ink_tank,hot,.22);
	float n=12.+4.*rage;
	float angle=a-.039788736*(clock+(1.-volley_phase)*2.*charge);
	if(genre==2){n=6.;angle=a-clock*.13;}
	if(genre==3){n=21.;angle=a+.25;}
	if(genre==4){n=10.;angle=a-clock*.19;}
	if(genre==5){n=4.;angle=a+.125;}
	if(genre==6){n=8.;angle=a;}
	float theta=fold(angle,n);
	vec2 facet=d*vec2(cos(theta),sin(theta));
	float x=facet.x+kick*3.;
	float thorn=abs(x-34.)+.91*facet.y-9.;
	if(genre==2) thorn=max(x+facet.y*1.75-54.,30.-x+.48*facet.y);
	if(genre==3) thorn=max(abs(x-35.)-6.,facet.y-3.8);
	if(genre==4) thorn=max(28.-x,x-49.+fract(angle*n)*19.);
	if(genre==5) thorn=max(abs(x-35.)-5.,facet.y-24.);
	if(genre==6) thorn=max(x+.84*facet.y-52.,33.-x+.38*facet.y);
	float cage=wire(thorn,1.)+.27*glow(thorn*.43);
	float spoke=wire(facet.y,.6)*step(thorn,0.);
	float phase=fold(a+.11*clock,6.);
	float inner=d*cos(phase);
	if(genre==2) inner=d*cos(fold(angle,3.));
	if(genre==3) inner=max(abs(p.x),abs(p.y));
	if(genre==4) inner=d+3.*sin(angle*TAU*10.);
	if(genre==5) inner=d+3.8*kick;
	if(genre==6) inner=d+cos(a*TAU*8.-clock)*4.;
	vec3 col=ink_night;
	col+=hot*(cage+spoke*(.42+charge)+.18*step(thorn,0.)+wire(d-25.,.75));
	col+=cool*(wire(inner-18.,1.)+wire(inner-15.,.55)+.21*glow((inner-17.)*.22));
	col+=hot*wire(d-45.-3.*kick,.4)*step(.24,fract(angle*n*2.))*(.45+.55*charge);
	// A second set of ports appears as the core enrages.
	col+=hot*rage*wire(d-49.-kick*4.,.66)*step(.62,fract((a-clock*.056)*32.));
	if(genre==3){
		float row=mod(floor(angle*21.+.5),7.);
		col+=accent*step(27.,d)*step(d,39.)*step(.6,row)*step(.6,abs(row-3.))*wire(facet.y,1.7)*.72;
	}
	if(genre==5) col+=accent*wire(length(abs(p)-vec2(26.))-4.,.98);
	if(genre==6) col+=accent*wire(d-32.+11.*cos(TAU*a*8.+clock),.7);
	vec2 eye=p-look*3.;
	float pupil=length(eye);
	if(genre==2){
		pupil*=cos(fold(atan(eye.y,eye.x+.001)/TAU+.25,3.));
		if(opacity>=1.) col+=vec3(1.,.76,.14)*wire(pupil,3.);
	} else if(genre==3){
		pupil=max(abs(eye.x),abs(eye.y));
		col+=accent*wire(mod(eye.x+2.,4.)-2.,.84)*wire(eye.x,5.)*wire(eye.y,3.+2.*sin(floor(eye.x/4.)+clock*7.));
	} else if(genre==4){
		col+=vec3(1.,.74,.65)*wire(abs(eye.x-.35*eye.y)-2.4,.86)*wire(eye.y,4.);
	} else if(genre==5){
		col+=accent*(wire(pupil-4.,.74)+.8*glow(pupil*.54));
	} else if(genre==6){
		col+=vec3(1.,.92,.65)*wire(abs(eye.x)+abs(eye.y)-4.,1.);
	} else {
		col+=vec3(1.,.84,.97)*wire(eye.x,1.6)*wire(eye.y,4.);
	}
	col+=hot*(wire(pupil-8.-2.*kick,1.3)+.46*glow((pupil-8.)*.3));
	col+=vec3(1.,.79,.35)*hit*glow((d-48.*(1.-hit))*.21);
	col+=vec3(.9,.92,1.)*charge*wire(thorn,1.3)*step(37.,x);
	float alpha=max(1.-smoothstep(39.,63.,d),step(thorn,1.));
	COLOR=vec4(canvas_ink(col),opacity*alpha);
}
