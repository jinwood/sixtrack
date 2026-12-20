shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://phosphor/palette.gdshaderinc"
uniform float clock;
uniform float strength;
uniform vec2 pan;
uniform vec2 screen_size;

float glow(float d) {return 1./(1.+d*d);}
float line(float d,float w){return 1.-smoothstep(w-.39,w+.39,abs(d));}
float cell(float d,float n){return abs(fract(d*n+.5)-.5);}
void fragment(){
	vec2 q=(UV-.5)*screen_size-vec2(204.,-7.5)-pan*10.;
	float r=length(q);
	float a=atan(q.y,q.x+.001);
	float u=a/TAU;
	float t=clock*strength;
	float beat=strength*exp(-mod(clock,.5)*8.);
	vec3 col=ink_night*.76;
	vec3 light=mix(ink_beam,ink_enemy,.5+.5*cos(a-.24*t));
	vec2 grid=abs(fract(q/18.+.5)-.5)*18.;
	col+=ink_grid*(.022*line(min(grid.x,grid.y),.25)+.092*line(length(grid),.63));
	col+=light*(.09*glow((r-158.)*.014)+.09*glow((r-53.)*.048));
	// Lead-in, strobe dots and outer timing scale.
	col+=light*(.44*line(r-212.,.42)+.24*line(r-218.,.42)
			+.38*line(r-207.,2.+step(cell(u,16.),.015)*5.)*step(cell(u,128.),.084)
			+.26*line(r-74.,.45)+.53*line(r-67.,1.)*step(cell(u+t*.018,64.),.17));
	col+=light*.18*line(r-125.,65.)*line(cell(r,1./4.)*4.,.29);
	// Six phase-shifted traces weave in and out of the vinyl.
	for(int i=0;i<6;i++){
		float j=float(i)/5.;
		float phase=a*3.-t*.77+j*3.;
		float z=135.+38.*sin(phase)+18.*cos(a*5.+.85*t+3.*j)+9.*sin(8.*a-2.*t-4.*j);
		float dist=r-z-beat*5.;
		vec3 hue=mix(ink_beam,ink_rim,min(1.,j*2.));
		hue=mix(hue,ink_enemy,smoothstep(.42,.88,j));
		hue=mix(hue,ink_tank,smoothstep(.8,1.,j));
		float flare=glow(cell(u-.08*t-j,.999)*37.);
		col+=hue*(.077*glow(dist*.068)+.38*glow(dist*.39)+.85*line(dist,.95));
		col+=vec3(.72,.88,1.)*(.31*line(dist,.38)+.75*flare*glow(dist*.2));
	}
	col+=light*(.25*line(r-54.,.5)+.69*line(r-47.,.65)*step(cell(u+t*.05,6.),.425));
	col+=vec3(.65,.8,1.)*line(r-222.,1.)*step(cell(u-.008*t,6.),.014);
	// The six voices form the inner label.
	q.x+=.24*q.y;
	float n=round(q.x/8.);
	float bar=9.+(13.+beat*4.)*(.5+.5*cos(n*1.63+t*3.));
	if(n>=-3. && n<=2.){
		col+=mix(ink_beam,ink_enemy,(n+3.)/5.)*line(q.x-8.*n,2.3)*line(q.y,bar);
	}
	COLOR=vec4(canvas_ink(col),1.);
}
