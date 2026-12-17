shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Project the engraved face of the cylinder onto a tilted plane. Distances
// match the original disc artwork in a 706-unit square.
uniform float clock;
uniform float strength;
uniform vec2 pan;
uniform sampler2D flow_tex : repeat_enable, filter_linear;

float peak(float x) {return 1./(1.+x*x);}
float slot(float d,float w) {return 1.-smoothstep(w-.38,w+.38,abs(d));}
mat2 turn(float a){
	float c=cos(a),s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
float cell(float a,float n){return abs(fract(a*n+.5)-.5);}
vec2 project_plane(vec2 p){
	vec2 q=turn(.18)*p;
	q.x/=.84+pan.x*.04;
	q.y-=q.x*(pan.y*.048-.06);
	return q/(1.+q.x*.00046);
}
// Cool strip lights reflected in a dark brushed metal bevel.
vec3 edge(vec2 n, float d,float w,vec2 key){
	float line=slot(d,w);
	float glint=max(0.,dot(n,key));
	float wide=abs(dot(n,vec2(-.84,.543)));
	return line*(vec3(.15,.20,.26)+vec3(.91,1.,1.09)*(glint*glint+.78*pow(wide,14.)));
}
void fragment(){
	vec2 screen=UV*vec2(840.,525.);
	vec2 p=screen-vec2(667.,251.)-5.*pan;
	vec2 face=project_plane(p);
	float d=length(face);
	vec2 n=face/max(.01,d);
	float az=atan(n.y,n.x+.00001);
	vec2 key=normalize(vec2(-.63,-.78)+pan*.27+vec2(.16*sin(clock*.54),0.));
	vec3 lime=vec3(.82,1.,.13);
	vec3 blue=vec3(.22,.59,.97);
	vec3 smoke=texture(flow_tex,UV*.76+vec2(.014,-.017)*clock).rgb;
	smoke+=texture(flow_tex,UV*1.9-smoke.xy*.29-clock*.007).rgb*.52;
	vec3 bg=vec3(.018,.027,.04)+blue*peak(length((p+vec2(238.,135.))*.005))*(.08+.18*smoke.r);
	vec3 steel=vec3(.17,.22,.27);
	vec3 neon=vec3(0.);
	float phase=clock*2.;
	float kick=exp(-fract(phase)*8.)*strength;
	float spin=clock*.108-.36;
	float drum_angle=az-spin;
	float sector=floor(drum_angle*6./TAU+.5);
	float center=sector*TAU/6.+spin;
	vec2 offset=vec2(cos(center),sin(center))*160.;
	vec2 to=face-offset;
	float r=length(to);
	vec2 dir=to/max(.01,r);
	float sweep=.5+.5*cos((sector+phase)*TAU/6.);
	float activation=pow(sweep,10.);
	float lamp=.06+activation*(.53+.41*strength)+.045*kick;
	vec3 out_color=bg;
	// Fluted barrel behind the engraved rim. It projects left of the face.
	if(d>338.){
		vec2 back=project_plane(p+vec2(53.,-6.));
		float z=(d-338.)/max(.01,d-length(back));
		float flutes=atan(face.y,face.x+z*54.)/TAU*96.-clock*.5;
		float bright=.2+.8*max(0.,dot(n,key));
		vec3 wall=steel*(.24+.65*peak((fract(flutes)-.14)*13.))*bright;
		wall+=edge(n,z-.085,.018,key)*.22;
		wall+=blue*(.38+.12*kick)*slot(z-.83,.013)*step(.16,fract(flutes));
		wall*=.47+.52*(1.-clamp(z,0.,1.));
		out_color=mix(bg,wall,1.-smoothstep(337.,339.,length(back)));
	}
	if(d<340.){
		float a=d>264.?-.046*clock:spin;
		if(d<82.)a=.12*sin(clock*.54);
		vec2 local=turn(-a)*face;
		vec4 mat=textureLod(TEXTURE,local/706.+.5,.1);
		float print_mask=smoothstep(.07,.54,mat.g-mat.b);
		float brush=texture(flow_tex,local*.022).r;
		float lathe=.9+.1*sin(4.*d+brush*2.);
		float sweep_light=pow(abs(dot(n,key)),10.);
		float foil=.33+.94*max(0.,dot(n,key))+.75*sweep_light;
		float spec=peak(dot(face-vec2(80.,0.),vec2(.015,-.011))+.9*sin(clock*.51));
		vec3 base=vec3(.67,.86,1.)*mat.b*foil*lathe*(.7+.5*brush);
		base+=vec3(.33,.46,.6)*spec*(mat.b+.07);
		base+=edge(n,d-337.,1.15,key)+edge(-n,d-333.,.85,key);
		base+=edge(n,d-269.,1.,key)*.72+edge(-n,d-258.,1.,key);
		base+=edge(n,d-244.,1.45,key)*.9+edge(-n,d-81.5,1.1,key);
		base+=edge(n,d-75.5,1.,key)+edge(n,d-55.,.64,key);
		base+=blue*peak((d-268.)*.113)*sweep_light*.26;
		base+=lime*print_mask*(.73+.19*kick);
		base+=lime*peak((d-76.)*.14)*(.15+.06*kick);
		base+=lime*peak((d-262.)*.34)*.17;
		base+=blue*peak((d-335.)*.23)*.19;
		base+=vec3(.42,.58,.7)*slot(d-302.,.55)*step(.17,cell((az-a)/TAU,12.));
		// Recessed brass contacts, raised rims and lit glass chambers.
		if(r<81.){
			float gunmetal=.45+.55*pow(abs(dot(dir,key)),8.);
			float phi=atan(dir.y,dir.x+.00001)-center;
			float cuts=cell(phi/TAU,24.);
			float contact=cell(phi/TAU,6.);
			float well=1.-smoothstep(69.,80.,r);
			base*=1.-well*.83;
			base+=edge(dir,r-74.,1.1,key)+edge(-dir,r-71.,1.23,key)*.55;
			base+=vec3(.37,.46,.51)*slot(r-64.,4.)*gunmetal;
			base+=edge(dir,r-67.,.95,key)+edge(-dir,r-61.,.75,key)*.63;
			base+=vec3(.36,.44,.52)*slot(r-56.,2.35)*gunmetal*step(.14,cuts);
			base+=vec3(.91,.57,.23)*slot(r-51.,1.33)*gunmetal*step(.08,contact);
			base+=edge(dir,r-46.,.92,key)*.72;
			base+=edge(-dir,r-38.,1.05,key);
			base+=lime*slot(r-63.5,1.6)*step(contact,.065)*(.25+lamp*.87);
			if(r<46.) {
				vec2 depth=to-vec2(-6.,2.);
				float iris=length(depth);
				base+=vec3(.19,.25,.29)*slot(iris-33.,2.)*gunmetal;
				base+=edge(dir,iris-27.,.9,key);
				base+=vec3(.15,.19,.21)*slot(iris,24.)*(.55+.45*dot(dir,key));
				base+=lime*slot(iris-22.,1.)*(.4+lamp);
				base+=lime*slot(iris-17.,.82)*(.4+lamp);
				base+=vec3(1.,1.,.63)*slot(iris,12.)*lamp;
				base+=lime*(.25+.65*lamp)*peak((iris-30.)*.41);
				float shine=peak((dot(to,key)-19.)*.31)*peak((to.y+26.)*.05);
				base+=vec3(.58,.76,.97)*shine*.61;
			}
		}
		out_color=base;
	}
	neon+=lime*peak(r*.029)*lamp*.66;
	neon+=vec3(.87,1.,.52)*peak(length((to+vec2(5.,-2.))*vec2(.011,.47)))*lamp*.55;
	neon+=lime*peak((d-222.)*.11)*lamp*.14;
	neon+=blue*peak((d-337.)*.047)*max(.0,dot(key,n))*.14;
	neon+=lime*peak(d*.02)*.12;
	vec3 c=out_color+neon;
	c+=blue*smoke.g*smoke.g*.076*peak((p.y+150.)*.009);
	c*=.63+.37*peak(p.y*.0035);
	c=mix(vec3(.025,.036,.048),c,smoothstep(.18,.63,UV.x));
	COLOR=vec4(c,1.);
}
