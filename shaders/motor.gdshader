shader_type canvas_item;
render_mode unshaded;
// Conductor. The outer ports align with the next volley as the ring locks.
uniform float clock;
uniform float volley_phase;
uniform int genre;
uniform vec3 accent;
uniform float strength;
uniform float rage;
uniform float flash;
uniform vec2 look;
uniform sampler2D flow_tex : repeat_enable, filter_linear;
varying float opacity;

void vertex(){
	opacity=COLOR.a;
}

float band(float d,float w) { return 1.-smoothstep(w-.32,w+.32,abs(d)); }
float bloom(float v){return 1./(1.+v*v);}
float cell(float a,float n){return abs(fract(a*n+.5)-.5);}
vec3 alloy(float edge,vec2 dir,float surface){
	float spec=pow(abs(dot(dir,vec2(.65,-.76))),9.);
	vec3 steel=mix(vec3(.1,.145,.2),vec3(.63,.76,.8),spec);
	return surface*steel+vec3(.85,.87,.96)*bloom((edge+.7)*3.6)*(.4+.26*dir.x);
}
void fragment(){
	vec2 p=(UV-.5)*158.;
	float d=length(p);
	vec2 n=p/max(.01,d);
	float a=atan(p.y,p.x+.0001)/6.283185307;
	float tick=mod(clock,.5);
	float phase=volley_phase*2.;
	float kick=exp(-tick*12.)*strength;
	// Reflections share the clock and material, but never react to damage.
	float hit=opacity<1. ? 0. : flash;
	float lock=smoothstep(1.24,1.96,phase);
	float throb=.5+.5*sin(clock*8.);
	float recoil=exp(-phase*14.)*strength;
	float power=.65+.37*lock+.24*kick;
	vec3 amber=mix(vec3(1.,.51,.035),vec3(1.,.025,.09),rage);
	if(genre>1) amber=mix(accent,vec3(1.,.1,.06),rage*.53);
	vec3 iron=vec3(.043,.052,.081);
	vec3 glow=vec3(0.);
	vec3 base=iron;
	float alpha=1.-smoothstep(36.,36.6,d);
	float slots=12.+4.*rage;
	if(genre==2) slots=6.;
	if(genre==3) slots=21.;
	if(genre==4) slots=10.;
	if(genre==5) slots=4.;
	if(genre==6) slots=8.;
	float key=a-.039788736*(clock+(2.-phase)*lock);
	if(genre==2) key=a-clock*.130507;
	if(genre==3) key=a+.25;
	if(genre==4) key=a-clock*.19;
	if(genre==5) key=a+.125;
	if(genre==6) key=a;
	// Drum bearings and red-hot vent slots between the guns.
	float rails=cell(a+.05*clock,36.);
	if(d>26.) {
		base+=vec3(.35,.09,.055)*band(d-31.,3.8);
		base+=amber*band(d-34.,.55);
		glow+=amber*band(d-30.,3.)*smoothstep(.16,.3,rails)*power;
	}
	float width=cell(key,slots)*6.283185307*33./slots;
	float r=d+recoil*4.-lock*2.;
	float blade=max(max(abs(r-33.)-8.,width-4.8),abs(r-33.)+width-10.4);
	float front=band(r-37.7,1.65);
	if(blade<.45){
		base=alloy(blade,n,.62+.31*sin(r*.7));
		alpha=1.;
		glow*=0.;
		base+=amber*band(blade,.76)*(.5+.3*front);
		base+=amber*band(r-28.5,.86);
		if(width<2.9 && r>31.){
			base=iron*.5;
			glow+=amber*band(width,1.8)*(.26+.95*front+.86*lock+.47*recoil);
		}
	}
	glow+=amber*power*(.8*lock+recoil)*bloom((d-41.)*.23)*bloom(width*.37);
	// Counter-rotating inner fins break the outer ring's symmetry.
	float inner=a+.115*clock+.035*sin(clock*2.);
	float fin=cell(inner,6.);
	if(d<27.){
		base=alloy(d-26.,n,.52)*(.61+.23*sin(d*3.));
		base+=amber*band(d-25.,.65);
		base+=amber*band(d-20.,3.6)*smoothstep(.21,.26,fin)*.86;
		base+=vec3(.9,.84,.56)*band(d-22.5,.54)*step(fin,.17);
		glow=amber*band(d-17.3,.9)*power;
	}
	vec2 w=p-look*2.5;
	float eye=length(w);
	vec3 hot=mix(amber,vec3(1.,.95,.74),.22);
	if(d<16.) {
		vec2 uv=w*.053;
		vec2 gas=texture(flow_tex,uv*.55+vec2(clock*.23,-clock*.094)).rg;
		float plasma=texture(flow_tex,uv+gas*.21-clock*.12).b;
		base=vec3(.26,.016,.028)+amber*plasma*.35;
		glow=amber*power*(.6+plasma*1.3)*bloom((eye-10.+gas.x*2.)*.47);
		glow+=hot*band(eye-8.-1.7*kick,.91);
		if(eye<6.2){
			base=iron;
			glow=hot*band(w.x,1.35)*band(w.y,4.1);
		}
	}
	// Signature housings sit on the common steel rotor and tracking eye.
	if(genre==2){
		float prism=cell(key,6.)*1.0472;
		float x=d*cos(prism);
		float y=d*sin(prism);
		float tip=58.+5.*recoil-6.*hit*hit*strength;
		float edge=max(max(x-39.-(tip-39.)+y*1.87,31.-x+y*.62),y-10.);
		if(edge<.4){
			alpha=1.;
			base=alloy(edge,n,.42);
			glow=amber*(band(edge,.92)+.44*band(y,.55)+.23);
			glow+=vec3(.42,.08,.93)*step(y,6.)*step(x,48.);
		}
		if(eye<8.){
			float facet=eye*cos(cell((atan(w.y,w.x+.001)/6.28318+.25),3.)*2.0944);
			glow=amber*band(facet-3.4,.81);
			// Only the real crystal catches the light inside its triangular face.
			if(opacity>=1.){
				float glint=(.42+.16*kick)*(1.-smoothstep(1.6,3.6,facet));
				glow+=vec3(1.,.84,.63)*glint;
			}
		}
	} else if(genre==3){
		float note=mod(floor(key*21.+.5),7.);
		float black=step(.5,note)*step(.5,abs(note-3.))*step(cell(key,21.),.29);
		if(d>27. && d<41.){
			base=vec3(.92,.76,.44)*(.69+.29*n.y);
			base*=smoothstep(.014,.057,cell(key,21.));
			if(black>.5 && d>32.) base=iron;
			glow=amber*(.21+band(d-40.,.75)+band(d-27.,.75));
			alpha=1.;
		}
		// Three flared brass bells.
		float bell=cell((a-.25),3.)*2.0944;
		vec2 horn=d*vec2(cos(bell),sin(bell))-vec2(41.+2.*kick,0.);
		float mouth=length(horn*vec2(1.18,1.));
		if(mouth<13.){
			base=mix(iron,vec3(.93,.43,.045),pow(mouth/13.,2.));
			glow=amber*(band(mouth-11.5,1.1)+band(mouth-6.,.51)+.35*kick);
			glow+=vec3(1.,.93,.64)*band(mouth-12.,.44);
			alpha=1.;
		}
	} else if(genre==4){
		float tooth=fract(key*10.);
		float edge=max(d-55.+tooth*21.,(tooth-.84)*29.);
		if(d>30. && edge<.35){
			alpha=1.;
			base=alloy(edge,n,.48+.29*tooth);
			glow=amber*(band(edge,1.18)+.26*band(edge+4.,1.)+.19);
			if(d<36.) glow+=amber*band(d-32.,.83);
		}
		if(eye<8.) glow=amber*band(abs(w.x-.38*w.y)-3.,.94)*step(abs(w.y),4.8);
	} else if(genre==5){
		vec2 box=abs(p);
		float edge=max(max(box.x,box.y)-38.,(box.x+box.y-68.)*.707);
		if(edge<.35 && d>29.){
			alpha=1.;
			base=alloy(edge,n,.31);
			glow=amber*(band(edge,1.2)+.63*band(edge+3.,.7));
			glow+=amber*band(length(box-vec2(29.))-3.,1.);
		}
		if(d<34.){
			float cone=d*(1.-.13*recoil);
			base=iron*(1.4+.59*cos(.85*cone))+.24*alloy(d-33.,n,.42);
			glow=amber*(band(d-32.,1.5)+band(cone-24.,.73)+band(cone-14.,1.3));
			glow+=amber*(.28+recoil)*bloom(cone*.071);
			if(eye<10.) glow=hot*(.36+recoil+band(eye-8.,.95));
		}
	} else if(genre==6){
		// Mirrored organ pipes, from small flutes to a gilded crown.
		float pipe=floor((abs(p.x)+4.)/8.);
		float tube=abs(abs(p.x)-8.*pipe);
		float top=abs(p.y)+pipe*5.1-56.+5.*recoil;
		if(pipe<=6. && tube<3.9 && top<0. && d>32.){
			alpha=1.;
			base=vec3(.88,.47,.11)*(.75-.15*tube);
			glow=amber*(.34+band(tube-2.,.51)+band(top+3.,1.)+band(top+8.,.51));
		}
		if(d>26. && d<34.){
			base=iron;
			glow=amber*(.26+band(d-33.,.78)+band(d-27.,.97)+step(.26,cell(a,24.)));
			alpha=1.;
		}
		if(eye<8.) glow=hot*band(abs(w.x)+abs(w.y)-5.1,1.28);
	}
	vec3 tint=base+glow;
	float aura=bloom((d-36.)*.126)*(.51+lock*.39+recoil*.41)+bloom(d*.074);
	float flare=bloom(length(w*vec2(.029,.96)))*(.22+recoil*1.2+lock*.37)*strength;
	float outer=max(aura*.6,flare)*(1.-smoothstep(53.,77.,d));
	tint+=amber*aura*.27;
	tint=mix(amber,tint,alpha);
	tint+=hot*flare;
	float ember=band(d-46.-2.*kick,.62)*step(.21,cell(a-clock*.032,6.));
	if(genre>1) ember=0.;
	tint+=amber*(.42+lock)*ember;
	alpha=max(alpha,max(outer,ember*.76));
	if(genre==2 && hit>0.){
		// Sweep from the eye to the crystal tips, confined to the boss surface.
		float wave=1.-smoothstep(3.,18.,abs(d-74.*(1.-hit)));
		float heat=min(1.,.48*hit+.85*wave)*strength*alpha;
		tint=mix(tint,vec3(1.,.66,.24),heat);
		tint+=vec3(.4,.42,.48)*wave*heat;
	} else {
		tint=mix(tint,vec3(1.,.98,.8),hit*strength);
	}
	COLOR=vec4(tint,alpha*opacity);
}
