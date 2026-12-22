shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://phosphor/palette.gdshaderinc"

// Only the substrate moves. The line of fire and the edge are in world space.
uniform float clock;
uniform vec2 rhythm_phase; // Progress through the current kick and bar.
uniform float kick;
uniform float intensity;
uniform vec2 pilot;
uniform vec2 world_size;
uniform bool open_stage;
uniform vec3 core;
uniform int genre;
uniform vec3 accent;
uniform float density;
uniform int count;
uniform vec4 paths[36];
uniform vec4 radiance[36];
uniform int impacts;
uniform vec4 pops[6];
uniform vec3 tints[6];
uniform int ripple_count;
uniform vec4 ripples[8]; // Centre, normalised age, relative size.
uniform vec3 floor_ink; // Each track weaves its own grid in its own colours.
uniform vec3 floor_rim;
uniform vec2 drift; // Camera position, for the sky behind the grid.

float falloff(float x) { return 1. / (1. + x*x); }
float wire(float x, float half_width) {
	return 1.-smoothstep(half_width-.36,half_width+.36,abs(x));
}
float repeat_dist(float v, float period) {
	return abs(fract(v/period+.5)-.5)*period;
}
float stroke(float d, float half_width, float aa) {
	return 1.-smoothstep(half_width-aa*.5,half_width+aa*.5,d);
}
float hash(vec2 v) { return fract(sin(dot(v,vec2(127.1,311.7)))*43758.5453); }

// Fine lines, heavy lines, intersections and lit cells. Continuous in m, so
// every weave bends with the same waves.
vec4 weave(vec2 m, float aa, float t) {
	if(genre==2){
		// Trance: triangles, the facets of a prism.
		vec3 axes=vec3(m.y,dot(m,vec2(.8660254,.5)),dot(m,vec2(.8660254,-.5)));
		vec3 fine=vec3(repeat_dist(axes.x,26.),repeat_dist(axes.y,26.),repeat_dist(axes.z,26.));
		vec3 wide=vec3(repeat_dist(axes.x,104.),repeat_dist(axes.y,104.),repeat_dist(axes.z,104.));
		vec3 id=floor(axes/26.);
		float cell=step(.86,hash(id.xy+id.z*3.7+floor(t*.5)))*sin(fract(t*.5)*PI)*.5;
		return vec4(stroke(min(fine.x,min(fine.y,fine.z)),.35,aa),stroke(min(wide.x,min(wide.y,wide.z)),.6,aa),
				stroke(length(vec2(fine.x,fine.y)),1.3,aa),cell);
	}
	if(genre==3){
		// Dark Breakbeat: bricks laid off the beat, stepping like a sequencer.
		float row=floor(m.y/22.);
		float x=m.x+22.*mod(row,2.);
		float down=repeat_dist(m.y,22.);
		float across=repeat_dist(x,44.);
		float column=floor(x/44.);
		float cell=step(.8,hash(vec2(column,row)))*exp(-3.*fract(t*2.-hash(vec2(row,column))));
		return vec4(stroke(min(down,across),.35,aa),stroke(repeat_dist(m.y,88.),.6,aa),
				stroke(length(vec2(down,across)),1.3,aa),cell);
	}
	if(genre==4){
		// Dub Techno: a honeycomb with echoes stepping outwards from cell to cell.
		const vec2 span=vec2(36.,62.3538);
		vec2 a=mod(m,span)-span*.5;
		vec2 b=mod(m-span*.5,span)-span*.5;
		vec2 v=dot(a,a)<dot(b,b) ? a : b;
		vec2 u=abs(v);
		float side=18.-max(u.x,dot(u,vec2(.5,.8660254)));
		float far=length(m-v);
		float echo=pow(.5+.5*cos(far*.045-t*PI),8.);
		return vec4(stroke(side,.5,aa),.35*stroke(side,.5,aa),stroke(length(v),1.1,aa),echo*(.25+.75*smoothstep(15.,3.,length(v))));
	}
	if(genre==5){
		// Dubstep: rings and spokes, the cone of a subwoofer.
		float r=length(m);
		float ring=repeat_dist(r,25.);
		float spokes=r<100. ? 12. : (r<250. ? 24. : (r<550. ? 48. : 96.));
		float turn=atan(m.y,m.x+.0001)/TAU;
		float spoke=repeat_dist(turn,1./spokes)*TAU*r;
		return vec4(stroke(min(ring,spoke),.38,aa),stroke(repeat_dist(r,100.),.75,aa),
				stroke(length(vec2(ring,spoke)),1.3,aa),stroke(abs(mod(r-t*50.,200.)-12.5),12.5,2.)*.55);
	}
	if(genre==6){
		// Orchestra: tiers of overlapping fans, like seats around a stage.
		for(int i=2;i>=0;i--){
			float row=ceil(m.y/15.)+float(i);
			vec2 c=vec2((floor(m.x/60.-.5*mod(row,2.)+.5)+.5*mod(row,2.))*60.,row*15.);
			float r=length(m-c);
			if(r<30.) return vec4(stroke(min(abs(r-20.),abs(r-10.)),.3,aa),stroke(30.-r,.75,aa)*.8,
					stroke(r,1.5,aa),0.);
		}
		return vec4(0.);
	}
	// Synth: the classic square grid, with a heavier line every five.
	vec2 fine=vec2(repeat_dist(m.x,20.),repeat_dist(m.y,20.));
	vec2 wide=vec2(repeat_dist(m.x,100.),repeat_dist(m.y,100.));
	return vec4(stroke(min(fine.x,fine.y),.35,aa),stroke(min(wide.x,wide.y),.65,aa),
			stroke(length(fine),1.1,aa),0.);
}
void fragment(){
	vec2 p=UV*world_size;
	vec2 q=p-world_size*.5;
	vec2 sides=world_size*.5-abs(q);
	float edge=min(sides.x,sides.y);
	float r=length(q);
	vec2 delta=p-pilot;
	float d=length(delta);
	float beat=rhythm_phase.x;
	float shift=float(genre-1)*.33;
	vec3 hue=mix(floor_ink,floor_rim,.5+.48*sin(q.x*.005+q.y*.007+shift*4.));
	// Preserve the player's palette. Only the instrumentation takes track colour.
	vec3 track=mix(hue,accent,genre==1 ? .08 : .3);
	// A dim haze and two layers of stars sit behind the grid and slide more
	// slowly than the camera. Keep both far below the brightness of a bullet.
	vec2 sky=p-drift*.55;
	float haze=sin(sky.x*.0061+clock*.05+shift*7.)*sin(sky.y*.0093-shift*3.)+.5*sin((sky.x+sky.y)*.0127-clock*.04);
	vec3 color=mix(ink_night,hue*.16,.22)*.62+hue*.05*smoothstep(-.1,1.3,haze);
	for(int i=0;i<2;i++){
		vec2 far=p-drift*(.72-.3*float(i));
		vec2 cell=floor(far/46.);
		float seed=hash(cell+float(i)*19.);
		vec2 at=(cell+.15+.7*vec2(seed,hash(cell.yx+3.1)))*46.;
		color+=mix(hue,vec3(1.),.45)*step(.55,seed)*(.1+.2*fract(seed*37.))*stroke(length(far-at),.55+.25*float(i),.8);
	}
	vec2 mesh=q;
	// A rolling beat, a gentle depression at the ship and a travelling impact.
	float wave=falloff((r-420.*beat)*.045)*(1.-beat);
	// The grid is almost still at rest, so any movement means something happened.
	mesh+=intensity*(q*.035*wave+delta*.5*falloff(d*.028)
			+vec2(sin(.018*q.y+clock),cos(.015*q.x+clock))*1.1);
	// A boss is heavy enough to drag the floor towards it.
	vec2 well=p-core.xy;
	float weight=step(.01,core.z)*falloff(length(well)*.0125);
	mesh+=intensity*well*weight*(.42+.12*kick);
	// Signed waves superpose before shading. A crest meeting a trough
	// cancels out, while two crests light a brighter row of intersections.
	vec2 bend=vec2(0.);
	float pressure=0.;
	float energy=0.;
	for(int i=0;i<ripple_count;i++){
		vec2 v=p-ripples[i].xy;
		float age=ripples[i].z;
		float mass=ripples[i].w;
		float dist=length(v);
		float span=mass>2. ? 520. : 188.+56.*mass;
		float front=dist-(9.+span*age);
		float amplitude=(1.-age)*(1.-.56*age)*min(1.55,mass);
		float crest=falloff(front*.069);
		float trough=falloff((front+29.)*.077);
		float echo=falloff((front+54.)*.086);
		float pulse=(crest-.78*trough+.32*echo)*amplitude;
		bend+=v/max(dist,6.)*pulse;
		pressure+=pulse;
		energy+=amplitude*(crest+.46*trough+.16*echo);
	}
	// Each strike shoves the grid aside. Gather its light in the same pass.
	vec3 beams=vec3(0.);
	vec3 live=vec3(0.);
	for (int i=0;i<count;i++){
		vec2 v=paths[i].zw-paths[i].xy;
		vec2 u=p-paths[i].xy;
		vec2 off=u-v*clamp(dot(v,u)/max(dot(v,v),.001),0.,1.);
		float square=dot(off,off);
		float power=radiance[i].a;
		beams+=radiance[i].rgb*(.03+.3*power)/(1.+square*.0196);
		if(power>.004){
			float near=power/(1.+square*.0035);
			live+=radiance[i].rgb*.62*near;
			bend+=off/max(sqrt(square),5.)*.42*near;
		}
	}
	mesh-=bend*(24./sqrt(1.+dot(bend,bend)*.88));
	float ripple=min(energy,1.25);
	float aa=clamp((fwidth(mesh.x)+fwidth(mesh.y))*.5,.45,2.2);
	vec4 net=weave(mesh,aa,clock*step(.5,intensity));
	// Heavy lines carry the pattern and fine lines stay in the background.
	float shade=.8+.2*cos(r*.012+shift)+wave*.7;
	color+=hue*(.20*net.x+.24*net.y+.24*net.z)*shade;
	color+=hue*net.w*.075*intensity;
	// Compressed lines glow, as if the energy gathers where the grid bunches up.
	float wires=min(1.,.62*net.x+.5*net.y+.7*net.z);
	vec3 crest_ink=mix(hue,ink_beam,smoothstep(-.28,.55,pressure));
	color+=crest_ink*ripple*(.05+.8*wires);
	color+=vec3(.92,.86,1.)*smoothstep(.7,1.62,abs(pressure))*.6*wires;
	color+=hue*weight*intensity*.34*wires;
	color+=beams+live*wires;
	// Six grooves and the rotating index marks of a record.
	float radius=length(mesh);
	float turns=atan(mesh.y,mesh.x+.0001)/TAU;
	// Six instruments: vinyl, a faceted prism, a stepped sequencer,
	// a toothed wheel, a subwoofer and overlapping orchestral lobes.
	float music=clock*intensity;
	if(genre==2) radius*=cos(repeat_dist(turns+music*.027,1./6.)*TAU);
	if(genre==3) radius=max(abs(mesh.x),abs(mesh.y));
	if(genre==4) radius+=abs(fract(turns*14.-music*.32)-.5)*46.;
	if(genre==5) radius+=sin(radius*.045-clock*TAU)*10.*intensity;
	if(genre==6) radius+=cos(turns*TAU*8.+music*.7)*19.;
	float groove=repeat_dist(radius-82.,12.);
	float arc=step(79.,radius)*step(radius,145.);
	float sweep=pow(.5+.5*cos(2.*TAU*turns-clock*1.57),3.);
	color+=track*(wire(groove,.45)*arc*(.02+.13*sweep+.02*density)
		+wire(radius-151.,2.)*step(.31,fract(turns*128.+.5))*(.05+.22*sweep)
		+wire(radius-156.,.42)*.16+.03*falloff((radius-134.)*.023));
	if(genre==3){
		float cell=floor((mesh.x+160.)/10.);
		float h=8.+4.*floor(3.+2.8*sin(cell*.78+floor(music*8.)*.54));
		color+=track*.12*step(abs(mesh.y),h)*step(abs(mesh.x),160.)*step(2.,mod(mesh.x,10.))*step(1.,mod(mesh.y,4.));
	}
	if(genre==5) color+=track*wire(radius-44.-kick*19.,1.)*(.17+.12*kick);
	if(genre==6) color+=track*wire(length(mesh)-125.+cos(turns*TAU*8.+music*.7)*-24.,.6)*.19;
	color+=hue*.06*falloff(d*.031);
	color+=hue*.12*falloff(length(well)*.019)*step(.01,core.z);
	for(int i=0;i<impacts;i++){
		vec2 v=p-pops[i].xy;
		vec3 tint=tints[i];
		color+=tint*pops[i].z*.26/(1.+dot(v,v)*pops[i].w*3.);
	}
	// Fixed landmarks remain legible while the grid flexes underneath.
	if(open_stage){
		vec2 hub=mod(p,world_size*.5)-world_size*.25;
		if(max(abs(hub.x),abs(hub.y))<90.){
			float dial=length(hub);
			float index=atan(hub.y,hub.x+.001)/TAU;
			float tick=step(.68,fract(index*32.))*step(abs(dial-72.),4.);
			float rim=wire(dial-78.,.65);
			float face=0.;
			if(q.x<0. && q.y<0.){
				// Northwest vinyl and spindle.
				face=wire(repeat_dist(dial,7.),.5)*step(abs(dial-42.),21.);
				face+=wire(dial-14.,1.4)+wire(dial-4.,1.);
			}else if(q.y<0.){
				// Northeast bank of segmented meters.
				float column=floor(hub.x/10.+.5);
				float height=32.+14.*cos(column*1.7)+kick*6.;
				face=step(abs(column),4.)*step(abs(hub.y),height);
				face*=step(repeat_dist(hub.x,10.),3.)*step(repeat_dist(hub.y,6.),1.5);
			}else if(q.x<0.){
				// Southwest scope with three traces.
				float trace=sin(hub.x*.113)*cos(hub.x*.024)*40.;
				face=(wire(hub.y-trace,.95)+.56*wire(abs(hub.y-trace)-9.,.65))*step(abs(hub.x),59.);
				face+=.6*wire(hub.y,.55)*step(abs(hub.x),62.);
			}else{
				// Southeast paired speaker cones.
				float bass=length(hub-vec2(0.,20.));
				float treble=length(hub+vec2(0.,39.));
				face=wire(bass-38.,1.)+wire(bass-32.,1.)+wire(bass-15.-kick*3.,1.7);
				face+=wire(treble-16.,1.)+wire(treble-8.,1.6);
			}
			color+=mix(track,ink_beam,.22)*(.19*tick+.16*rim+(.2+.055*kick)*face);
		}
	}
	// Sixteen-step edge sequencer. It stays straight even at maximum kick.
	float x=sides.x<sides.y ? p.y : p.x;
	float meter=x/(sides.x<sides.y ? world_size.y : world_size.x);
	float active=falloff(45.*(meter-rhythm_phase.y));
	vec3 rail=mix(ink_beam,floor_rim,.5+.49*sin(5.*UV.x-3.*UV.y+shift));
	rail=mix(rail,accent,genre==1 ? 0. : .5);
	float teeth=repeat_dist(meter,1./64.)*800.;
	float major=step(repeat_dist(meter,1./16.),.003);
	float scale_mark=wire(teeth,.62+major)*step(edge,4.+4.*major);
	color+=rail*(.57+.2*kick+.6*active)*(.19*falloff(edge*.15)+wire(edge-1.,.64)+scale_mark*.8);
	color+=vec3(.74,.97,1.)*wire(edge-1.,.75)*max(active,1.-step(14.,max(sides.x,sides.y)));
	COLOR=vec4(canvas_ink(color),1.);
}
