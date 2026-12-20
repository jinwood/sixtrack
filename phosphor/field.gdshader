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

float falloff(float x) { return 1. / (1. + x*x); }
float wire(float x, float half_width) {
	return 1.-smoothstep(half_width-.36,half_width+.36,abs(x));
}
float repeat_dist(float v, float period) {
	return abs(fract(v/period+.5)-.5)*period;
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
	vec3 hue=mix(ink_grid,ink_rim,.5+.48*sin(q.x*.009+q.y*.012+shift*4.));
	// Preserve the player's palette. Only the instrumentation takes track colour.
	vec3 track=mix(hue,accent,genre==1 ? .08 : .52);
	vec3 color=ink_night*.72;
	vec2 mesh=q;
	// A rolling beat, a gentle depression at the ship and a travelling impact.
	float wave=falloff((r-420.*beat)*.045)*(1.-beat);
	mesh+=intensity*(q*(.02*sin(.036*r-clock*3.+shift)+.065*wave)
			+delta*.65*falloff(d*.022)+vec2(sin(.028*q.y+clock),cos(.021*q.x+clock))*4.);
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
	mesh-=bend*(24./sqrt(1.+dot(bend,bend)*.88));
	float ripple=min(energy,1.25);
	vec2 lattice=mesh;
	if(genre==2) lattice=vec2(mesh.x-mesh.y,mesh.x+mesh.y)*.7071;
	if(genre==4) lattice.x+=.38*mesh.y;
	if(genre==5) lattice*=.8;
	vec2 offset=lattice/20.;
	vec2 grid=abs(fract(offset+.5)-.5)*20.;
	float width=clamp(fwidth(lattice.x)+fwidth(lattice.y),1.,3.);
	float thin=wire(min(grid.x,grid.y),.32*width)/sqrt(width);
	float junc=wire(length(grid),.74);
	float shade=.62+.31*cos(r*.021+shift)+wave*.84;
	color+=mix(hue,track,.36)*(.018+.026*shade+(.17*thin+.21*junc)*shade);
	vec3 crest_ink=mix(ink_rim,ink_enemy,smoothstep(-.28,.55,pressure));
	float live_wire=.59*thin+.85*junc;
	color+=crest_ink*ripple*(.073+live_wire);
	color+=ink_beam*live_wire*smoothstep(.24,1.35,abs(pressure));
	color+=vec3(.92,.86,1.)*smoothstep(.78,1.62,abs(pressure))*(.4*thin+junc);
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
	color+=track*(wire(groove,.45)*arc*(.057+.152*sweep+.028*density)
		+wire(radius-151.,2.)*step(.31,fract(turns*128.+.5))*(.036+.18*sweep)
		+wire(radius-156.,.42)*.12+.03*falloff((radius-134.)*.023));
	if(genre==3){
		float cell=floor((mesh.x+160.)/10.);
		float h=8.+4.*floor(3.+2.8*sin(cell*.78+floor(music*8.)*.54));
		color+=track*.18*step(abs(mesh.y),h)*step(abs(mesh.x),160.)*step(2.,mod(mesh.x,10.))*step(1.,mod(mesh.y,4.));
	}
	if(genre==5) color+=track*wire(radius-44.-kick*19.,1.)*(.17+.12*kick);
	if(genre==6) color+=track*wire(length(mesh)-125.+cos(turns*TAU*8.+music*.7)*-24.,.6)*.19;
	color+=ink_grid*.085*falloff(d*.031);
	color+=ink_rim*.14*falloff(length(p-core.xy)*.019)*step(.01,core.z);
	for (int i=0;i<count;i++){
		vec2 v=paths[i].zw-paths[i].xy;
		vec2 u=p-paths[i].xy;
		float dist=length(u-v*clamp(dot(v,u)/max(dot(v,v),.001),0.,1.));
		vec3 tint=radiance[i].rgb;
		color+=tint*(.04+(.36+.42*thin)*radiance[i].a)*falloff(dist*.14);
	}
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
	vec3 rail=mix(ink_beam,ink_rim,.5+.49*sin(5.*UV.x-3.*UV.y+shift));
	rail=mix(rail,accent,genre==1 ? 0. : .36);
	float teeth=repeat_dist(meter,1./64.)*800.;
	float major=step(repeat_dist(meter,1./16.),.003);
	float scale_mark=wire(teeth,.62+major)*step(edge,4.+4.*major);
	color+=rail*(.57+.2*kick+.6*active)*(.19*falloff(edge*.15)+wire(edge-1.,.64)+scale_mark*.8);
	color+=vec3(.74,.97,1.)*wire(edge-1.,.75)*max(active,1.-step(14.,max(sides.x,sides.y)));
	COLOR=vec4(canvas_ink(color),1.);
}
