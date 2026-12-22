shader_type canvas_item;
render_mode unshaded;
#include "res://phosphor/palette.gdshaderinc"
uniform float clock;
uniform float volley_phase;
uniform float phrase; // Progress through two bars, for the Conductor's baton.
uniform float health;
uniform int genre;
uniform vec3 accent;
uniform vec3 hue; // The boss's own colour, held through every phase.
uniform vec3 cast[6]; // All six colours. The Maestro wears the whole set.
uniform float strength;
uniform float rage;
uniform float flash;
uniform vec2 look;
varying float opacity;
void vertex() { opacity=COLOR.a; }
float fold(float angle,float n){return abs(fract(angle*n+.5)-.5)*TAU/n;}
float wire(float d,float w){return 1.-smoothstep(w-.42,w+.42,abs(d));}
float solid(float d){return 1.-smoothstep(-.42,.42,d);}
float glow(float v){return 1./(1.+v*v);}
void fragment(){
	vec2 p=(UV-.5)*158.;
	float d=length(p);
	float a=atan(p.y,p.x+.001)/TAU;
	float charge=smoothstep(.6,.99,volley_phase);
	float kick=exp(-volley_phase*21.)*strength;
	bool copy=opacity<1.;
	float hit=copy ? 0. : flash*strength;
	vec3 white=vec3(1.,.97,.94);
	vec3 hot=hue;
	vec3 cool=mix(hue,white,.5);
	float n=16.;
	float angle=a-.039788736*(clock+(1.-volley_phase)*2.*charge);
	if(genre==2){n=6.;angle=a-clock*.13;}
	if(genre==3){n=21.;angle=a+.25;}
	if(genre==4){n=10.;angle=a-clock*(.19+.16*rage);}
	if(genre==5){n=4.;angle=a+.125;}
	if(genre==6){n=8.;angle=a+clock*.02;}
	float theta=fold(angle,n);
	vec2 facet=d*vec2(cos(theta),sin(theta));
	float x=facet.x-kick*2.5;
	// The outer armour. Six silhouettes: a sunburst, loose crystals, piano
	// keys, a sawblade, four speaker cabinets and a crown.
	float thorn=max(x+facet.y*2.1-51.,30.-x);
	if(genre==2) thorn=max(x+facet.y*1.75-54.,30.-x+.48*facet.y);
	if(genre==3) thorn=max(abs(x-37.)-8.,facet.y-4.1);
	if(genre==4) thorn=max(27.-x,x-52.+fract(angle*n)*21.);
	if(genre==5) thorn=max(abs(x-36.)-8.,facet.y-23.);
	if(genre==6) thorn=max(x+.84*facet.y-53.,31.-x+.38*facet.y);

	// Lit plates burn down clockwise from the top as the boss loses health.
	float around=fract(a+.25);
	float alive=health>.999 ? 1. : 1.-smoothstep(health-.012,health+.012,around);
	float inside=solid(thorn);
	vec3 col=ink_night*.7;
	col+=hot*inside*mix(.10,.46,alive);
	vec3 edge=mix(hot,white,.25*alive+.35*rage);
	col=mix(col,edge,wire(thorn,1.35));
	col+=hot*.25*glow(max(thorn,0.)*.4);

	if(genre==1){
		// The baton sweeps half a turn in two bars. It lies flat as the band strikes.
		float beat=phrase*PI;
		vec2 hand=vec2(cos(beat),sin(beat));
		float along=abs(dot(p,hand));
		float across=abs(dot(p,vec2(-hand.y,hand.x)));
		col=mix(col,hot,wire(d-27.,1.));
		col=mix(col,white,solid(across-1.5)*step(9.,along)*step(along,27.));
		col+=hot*wire(d-22.,2.5)*step(.5,fract(a*32.))*.4;
	}
	if(genre==2){
		// Light splits into a spectrum across the real crystals. Copies stay plain.
		vec3 spectrum=.5+.5*cos(TAU*(angle*1.+vec3(0.,.33,.67)));
		if(!copy) col=mix(col,mix(spectrum,white,.15),inside*.55*alive);
		col=mix(col,edge,wire(facet.y,.6)*inside);
		float tri=d*cos(fold(angle,3.));
		col=mix(col,cool,wire(tri-17.,1.2));
		col+=hot*.5*wire(tri-13.,.5);
	}
	if(genre==3){
		// Black keys sit in twos and threes. A run of notes chases round the ring.
		float key=mod(floor(angle*21.+.5),21.);
		float row=mod(key,7.);
		float black=step(.6,row)*step(.6,abs(row-3.));
		float run=glow((fract(key/21.-clock*.5)-.5)*14.);
		col=mix(col,mix(hot*.35,white,.75*alive+.1),inside*(1.-black)*(.55+.45*alive));
		col=mix(col,ink_night,solid(max(thorn+1.8,30.-x))*black);
		col=mix(col,accent,inside*run*.85);
		col=mix(col,hot,wire(d-26.,1.2));
		float inner=max(abs(p.x),abs(p.y));
		col+=hot*(wire(inner-17.,.9)+.5*wire(inner-13.5,.5));
	}
	if(genre==4){
		// Bright steel on the cutting edges, with bolts in the hub.
		col=mix(col,white,wire(thorn,1.5)*smoothstep(37.,45.,x));
		col=mix(col,hot,wire(d-27.,1.2));
		vec2 bolt=d*vec2(cos(fold(angle,5.)),sin(fold(angle,5.)));
		col=mix(col,cool,wire(length(bolt-vec2(19.,0.))-2.6,.8));
		col+=hot*.5*wire(d-13.,.6);
	}
	if(genre==5){
		// Cones pump in the four cabinets while the sub in the middle throws rings.
		vec2 cone=abs(p)-vec2(25.5);
		float size=length(cone);
		col=mix(col,white,wire(size-6.-2.*kick,1.)*(.35+.65*alive));
		col+=hot*solid(size-2.5-kick)*1.2;
		float throb=22.-3.*kick;
		col=mix(col,hot,wire(d-throb,1.6));
		col+=hot*.7*wire(d-mix(9.,throb,fract(clock*2.)),.8)*(1.-fract(clock*2.));
	}
	if(genre==6){
		// A lace of petals, then the six bosses' colours in orbit.
		col=mix(col,hot,wire(d-25.-3.*cos(TAU*a*8.-clock),.9));
		col+=hot*.45*wire(d-36.+9.*cos(TAU*a*8.+clock),.6)*inside;
		float seat=fract(a-clock*.05)*6.;
		float place=(fract(seat)-.5)*TAU/6.;
		vec2 bead=d*vec2(cos(place),sin(place))-vec2(18.5,0.);
		vec3 voice=cast[int(clamp(floor(seat),0.,5.))];
		col=mix(col,voice,solid(length(bead)-2.9));
		col+=voice*.35*glow(length(bead)*.35);
	}
	// Below half health a broken outer halo spins up around the same boss.
	float halo=d-55.-kick*3.;
	float dash=step(.5,fract((a+clock*.09)*12.));
	col=mix(col,mix(hot,white,.35),rage*wire(halo,1.1)*dash);

	// The eye follows the player. Prism's real core is the one with a solid eye.
	vec2 eye=p-look*3.;
	float pupil=length(eye);
	float lamp=solid(pupil-9.);
	col=mix(col,ink_night*.6,solid(pupil-10.5));
	col=mix(col,hot,wire(pupil-9.-1.5*kick,1.2));
	if(genre==2){
		float tri=pupil*cos(fold(atan(eye.y,eye.x+.001)/TAU+.25,3.));
		col=mix(col,copy ? hot*.7 : vec3(1.,.8,.2),copy ? wire(tri-3.4,.6) : solid(tri-4.));
	} else if(genre==3){
		float bar=3.+2.*sin(floor(eye.x/4.)+clock*7.);
		col=mix(col,accent,wire(mod(eye.x+2.,4.)-2.,1.)*wire(eye.x,5.)*wire(eye.y,bar));
	} else if(genre==4){
		col=mix(col,white,wire(abs(eye.x-.35*eye.y)-2.4,1.)*wire(eye.y,4.5));
	} else if(genre==5){
		col=mix(col,white,solid(pupil-3.-1.5*kick));
	} else if(genre==6){
		col=mix(col,white,solid(abs(eye.x)+abs(eye.y)-5.));
	} else {
		col=mix(col,white,solid(max(abs(eye.x)-1.6,abs(eye.y)-5.)));
	}
	col+=hot*.25*lamp*charge;
	// Edges turn white in the half beat before a volley and when a shot lands.
	col=mix(col,white,charge*.85*wire(thorn,1.5)*step(36.,x));
	col+=vec3(1.,.79,.35)*hit*glow((d-50.*(1.-hit))*.21);
	col=mix(col,white,hit*.55*inside);
	float body=max(solid(d-28.),solid(thorn-2.5));
	float alpha=max(body,max(.55*glow(max(thorn,0.)*.22)*(1.-smoothstep(50.,68.,d)),rage*wire(halo,1.1)*dash));
	if(genre==6) alpha=max(alpha,solid(d-34.));
	COLOR=vec4(canvas_ink(col),opacity*alpha);
}
