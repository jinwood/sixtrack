shader_type canvas_item;
render_mode unshaded;
// Conductor. The outer ports align with the next volley as the ring locks.
uniform float clock;
uniform float strength;
uniform float rage;
uniform float flash;
uniform vec2 look;
uniform sampler2D flow_tex : repeat_enable, filter_linear;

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
	float phase=mod(clock,2.);
	float kick=exp(-tick*12.)*strength;
	float lock=smoothstep(1.24,1.96,phase);
	float throb=.5+.5*sin(clock*8.);
	float recoil=exp(-phase*14.)*strength;
	float power=.65+.37*lock+.24*kick;
	vec3 amber=mix(vec3(1.,.51,.035),vec3(1.,.025,.09),rage);
	vec3 iron=vec3(.043,.052,.081);
	vec3 glow=vec3(0.);
	vec3 base=iron;
	float alpha=1.-smoothstep(36.,36.6,d);
	float slots=12.+4.*rage;
	float key=a-.039788736*(clock+(2.-phase)*lock);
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
	vec3 tint=base+glow;
	float aura=bloom((d-36.)*.126)*(.51+lock*.39+recoil*.41)+bloom(d*.074);
	float flare=bloom(length(w*vec2(.029,.96)))*(.22+recoil*1.2+lock*.37)*strength;
	float outer=max(aura*.6,flare)*(1.-smoothstep(53.,77.,d));
	tint+=amber*aura*.27;
	tint=mix(amber,tint,alpha);
	tint+=hot*flare;
	float ember=band(d-46.-2.*kick,.62)*step(.21,cell(a-clock*.032,6.));
	tint+=amber*(.42+lock)*ember;
	alpha=max(alpha,max(outer,ember*.76));
	COLOR=vec4(mix(tint,vec3(1.,.98,.8),flash),alpha);
}
