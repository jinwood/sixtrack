shader_type canvas_item;
render_mode unshaded, blend_disabled;

// XY encodes the machined normal, B ambient occlusion and steel reflectance,
// A chipped enamel. All distances in simulation units.
uniform sampler2D flow_tex : repeat_enable, filter_linear;
uniform float clock;
uniform float kick;
uniform int genre;
uniform float density;
uniform float intensity;
uniform vec3 lamp;
uniform vec3 side;
uniform vec2 pilot;
uniform vec2 facing;
uniform vec3 core;
uniform int count;
uniform vec4 paths[36];
uniform vec4 radiance[36];
uniform int impacts;
uniform vec4 pops[6];
uniform vec3 tints[6];
uniform float danger;
uniform vec3 shock;

float peak(float d) { return 1.0/(1.0+d*d); }
float spec(vec3 normal,vec2 towards,float height) {
	vec3 l=normalize(vec3(towards,height));
	float c=max(dot(normal,normalize(l+vec3(0.,0.,1.))),0.);
	c*=c;c*=c;c*=c;
	return c*c*c;
}
float cell(float x) { return abs(fract(x+.5)-.5); }
void fragment(){
	vec2 pos=UV*vec2(800.,425.);
	vec2 center=pos-vec2(400.,212.5);
	vec2 edge=vec2(400.,212.5)-abs(center);
	float r=length(center);
	float angle=atan(center.y,center.x+.0001)*.159154943;
	// Refract the deck in a narrow expanding wave. Actors and aim stay fixed.
	vec2 shift=vec2(0.);
	if(shock.z<.24){
		vec2 outward=pos-shock.xy;
		float dist=length(outward);
		float wave=peak((dist-410.*shock.z)*.15)*(1.-shock.z/.24);
		shift=outward/max(dist,1.)*wave*vec2(.005,.0094);
	}
	vec4 mat=texture(TEXTURE,UV-shift);
	vec2 n=mat.rg*2.-1.;
	vec3 normal=vec3(n,sqrt(max(0.,1.-dot(n,n))));
	float ao=mat.b;
	float paint=smoothstep(.12,.9,mat.a);
	vec2 drift=vec2(.014,-.008)*clock;
	vec3 wind=texture(flow_tex,pos*.0019+drift).rgb;
	vec3 haze=texture(flow_tex,pos*.0036-.63*drift+wind.rg*.11).rgb;
	vec3 wet=texture(flow_tex,pos*vec2(.0032,.0097)).rgb;
	float mist=smoothstep(.23,.98,haze.x*.36+wind.y*.49+.3*haze.z);
	float sheen=.18+.87*wet.r;
	vec3 metal=mix(vec3(.77,.87,1.),vec3(1.45,1.08,.55),paint);
	float pattern=dot(normal,vec3(-.42,-.7,.47));
	float ambience=.123+.142*pattern;
	vec3 light=vec3(.62,.78,.96)*ambience;
	vec3 air=vec3(.005,.010,.017);
	vec3 emit=vec3(0.);
	// Cooled banks of roof lamps, cut by louvres and moving smoke.
	vec2 to=vec2(mod(pos.x+50.,300.)-150.,edge.y-6.);
	vec2 axis=vec2(-to.x,sign(center.y)*to.y);
	float stripe=clamp(abs(to.x)-26.,0.,300.);
	float nearbank=peak(length(vec2(stripe,to.y))*.062);
	float cone=peak(to.y*.012)*(1.-smoothstep(12.,53.+edge.y*.39,abs(to.x+to.y*.15)));
	float shafts=.35+.65*smoothstep(-.18,.6,sin((to.x+to.y*.15)/(1.+edge.y*.009)*.52));
	float flux=.78+kick*.22;
	light+=lamp*(.13+.25*max(0.,dot(normal,normalize(vec3(axis,55.))))+.44*spec(normal,axis,43.)*sheen)*cone*flux;
	light+=lamp*.51*nearbank;
	air+=lamp*mist*(.04+shafts*.18)*cone;
	float strip=step(abs(to.x),24.)*step(abs(to.y),1.55);
	emit+=(lamp+.5)*(strip*.91+nearbank*.22)*flux;
	emit+=lamp*peak(to.y*.29)*peak(stripe*.04)*.56;
	// Warm side conduits and steam rising through the grated wells.
	vec2 vent=vec2(edge.x-6.,abs(center.y)-82.);
	float v=length(vec2(vent.x,max(0.,abs(vent.y)-20.)));
	float spill=peak(v*.022);
	float grate=(1.-smoothstep(15.,26.,abs(edge.x-47.)))*(1.-smoothstep(52.,67.,abs(vent.y)));
	light+=side*spill*(.57+.78*max(n.x*sign(center.x),0.));
	air+=side*(.24*mist+.13*haze.y)*grate;
	air+=side*spill*(.085+.25*mist);
	emit+=(side+.31)*(1.-smoothstep(.6,2.,v));
	emit+=side*peak(v*.14)*.53;
	emit+=side*grate*.24*(1.-smoothstep(.1,.24,ao));
	// Sixteen subdivisions around a rotating tone ring. The kick expands outward.
	float sector=fract(angle+.25);
	float cursor=cell(sector-clock*.5);
	float index=step(cell((sector+.5/144.)*144.),.32);
	float drum=(.28+.55*kick)*intensity;
	float bar=sin(floor(sector*144.)*7.1+clock*5.)*.5+.5;
	float width=2.+(1.6+bar*5.2)*drum;
	float dial=abs(r-161.);
	emit+=lamp*(.15+.63*peak(cursor*43.)+.24*drum)*index*step(dial,width*.5);
	emit+=lamp*(.02+.13*peak(cursor*40.)+.052*drum)*peak(dial*.18);
	emit+=lamp*.34*step(abs(r-46.),.57)*step(cell(sector*6.),.37);
	air+=lamp*.036*intensity*peak((r-35.-fract(clock*2.)*140.)*.14)*(1.-fract(clock*2.));
	// Inlays cut into the platter. Motion follows the same two-second bar
	// as the shot grid. Only the light spill expands with the arrangement.
	float groove=0.;
	float tick=fract(clock*2.);
	float energy=.36+intensity*(.26+.38*density);
	if(genre==2){
		// Three nested prisms lock on the offbeat.
		float th=cell((angle+.25+.125*clock)*3.)*2.094395;
		float tri=r*cos(th);
		float offbeat=exp(-fract(tick+.5)*5.)*intensity;
		groove=(peak((tri-66.)*1.4)+peak((tri-59.)*1.5)*.42+peak((tri-72.)*2.)*.65)*(.43+offbeat);
		air+=side*.072*peak((tri-64.)*.09);
	} else if(genre==3){
		// Piano keys around the turntable, in groups of seven.
		float key=sector*56.;
		float accidental=mod(floor(key+.5),7.);
		float black=step(.5,accidental)*step(.5,abs(accidental-3.))*step(cell(key),.26);
		float ivory=step(125.,r)*step(r,151.)*step(.036,cell(key));
		groove=ivory*(1.-black*step(134.,r))*(.32+peak(cursor*32.)*.72);
		groove+=step(abs(r-119.),.56)*.4;
	} else if(genre==4){
		// Saw teeth edged in hot iron.
		float tooth=r-128.-fract(sector*24.-clock*2.)*18.;
		groove=peak(tooth*.97)*(.6+kick)+peak((r-123.)*1.8)*.51;
		air+=lamp*peak(tooth*.13)*.054;
	} else if(genre==5){
		// Mirrored spectrum on both sides of the record.
		float bin=floor(abs(angle)*80.);
		float amp=.5+.5*sin(bin*.93+floor(clock*8.)*.87);
		float length_bar=6.+(amp*amp*30.+kick*13.)*energy;
		groove=step(cell(angle*80.+.5),.39)*step(abs(r-131.),length_bar*.5);
		groove*=step(cell(r*.24),.36)*(.47+amp*.5);
		air+=side*peak((r-131.)*.06)*.083;
	} else if(genre==6){
		// Engraved sunburst with long and short organ pipes.
		float pipe=cell(angle*96.);
		float ray=abs(cos(floor(angle*96.+.5)*.19635));
		groove=step(pipe,.12)*step(abs(r-115.),11.+ray*27.)*(.32+ray*.31);
		groove+=peak((r-69.)*1.7)*.65+peak((r-74.)*1.7)*.45;
		air+=lamp*mist*peak((r-102.)*.024)*.07;
	}
	emit+=lamp*groove*energy*.37;
	// Player light, including a forward throw from the barrel.
	vec2 from=pos-pilot;
	float d=length(from);
	float beam=pow(max(0.,dot(from/max(d,.01),facing)),12.);
	vec3 lime=vec3(.71,.99,.24);
	light+=lime*(.20*peak(d*.032)+.41*beam*peak(d*.013))*intensity;
	light+=lime*.38*beam*spec(normal,-from,30.)*sheen;
	if(core.z>0.){
		float dc=length(pos-core.xy);
		vec3 hot=mix(vec3(1.,.41,.1),vec3(1.,.035,.14),core.z);
		if(genre>1) hot=mix(lamp,hot,core.z*.64);
		light+=hot*peak(dc/85.)*(.8+drum);
		air+=hot*mist*.17*peak(dc*.007);
	}
	if(danger>=0.) air+=vec3(.47,.015,.045)*peak((pos.y-danger)*.034);
	// Every beam has its own finite light source, including all six branches per round.
	for(int i=0;i<36;i++){
		if(i>=count) break;
		vec2 ray=paths[i].zw-paths[i].xy;
		vec2 dif=pos-paths[i].xy;
		float t=clamp(dot(dif,ray)/max(.01,dot(ray,ray)),0.,1.);
		vec2 delta=ray*t-dif;
		float ds=dot(delta,delta);
		float f=radiance[i].w;
		float power=(.13+1.55*f)/(1.+ds/(300.+1800.*f));
		if(power<.005) continue;
		power*=smoothstep(.005,.012,power);
		vec3 col=radiance[i].rgb;
		float shine=spec(normal,delta,20.);
		light+=col*power*(.41+sheen*.88*shine);
		air+=col*power*(.04+.21*mist);
		emit+=col*(.10+f*.68)/(1.+ds*.081);
	}
	for(int i=0;i<6;i++){
		if(i>=impacts) break;
		vec2 diff=pops[i].xy-pos;
		float illum=pops[i].z/(1.+dot(diff,diff)*pops[i].w);
		light+=tints[i]*illum*(.65+1.4*spec(normal,diff,18.));
		air+=tints[i]*illum*(.12+mist*.23);
	}
	vec3 diffuse=vec3(ao);
	if(dot(shift,shift)>0.00000005){
		diffuse.r=textureLod(TEXTURE,UV-shift*1.45,0.).b;
		diffuse.b=textureLod(TEXTURE,UV-shift*.55,0.).b;
	}
	vec3 color=diffuse*light*metal+air+emit;
	color+=vec3(.037,.055,.083)*mist*(.4+nearbank);
	color*=.86+.2*wet.g;
	color*=1.-.27*smoothstep(320.,470.,r);
	COLOR=vec4(color,1.);
}
