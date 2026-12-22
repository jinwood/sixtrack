shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://phosphor/canvas.gdshaderinc"

uniform vec2 lane_size;
uniform float charge;
uniform float impact;
uniform bool reduced;

float glow(float d) { return 1./(1.+d*d); }

void fragment() {
	// x runs along the lane, y across it. Mirror the emitters at either end.
	vec2 size = lane_size;
	vec2 p = UV * size;
	if (size.y > size.x) {
		size = size.yx;
		p = p.yx;
	}
	float x = min(p.x, size.x-p.x);
	float y = abs(p.y-size.y*.5);
	float edge = size.y*.5-y;
	float front = size.x*.5*charge-x;
	float lit = smoothstep(-1., 1., front);
	float beat = reduced ? 0. : exp(-fract(charge*2.)*6.);
	float hit = impact*(reduced ? .42 : 1.);
	vec3 red = vec3(1.,.055,.15);
	vec3 amber = vec3(1.,.55,.12);
	vec3 hot = vec3(1.,.96,.74);

	// Continuous outer rails show the full danger area even before charging.
	float rail = 1.-smoothstep(1.,1.6,edge);
	float led = step(2.5,edge)*step(edge,5.)*step(2.,mod(x,10.));
	float fill = .08+.08*charge+.05*lit+.26*glow(edge*.16);
	vec3 light = red*(fill+rail+.15*led);
	light += mix(amber,hot,charge*.6)*led*lit;
	light += amber*glow(front*.13)*glow(edge*.12)*1.5;

	// A bank of stepped equalizer bars feeds a thin carrier down the middle.
	float cell = floor(x/6.);
	float phase = reduced ? 0. : floor(charge*24.);
	float wave = .5+.26*sin(cell*.65-phase*.52)+.24*sin(cell*1.7-phase*.78);
	float height = floor(wave*(2.+2.*lit+2.*beat))*3.+3.;
	float bars = step(y,height)*step(1.,mod(x,6.))*step(.6,mod(y,3.));
	light += red*bars*(.21+.24*lit);
	light += mix(red,amber,lit)*(.3+.3*lit)*glow(y);
	float cap = step(x,6.)*step(y+x,22.);
	light += amber*cap+hot*step(x,3.)*step(y,11.);
	light += amber*glow(x*.09)*glow(y*.08)*(.5+charge);

	// The downbeat discharges across the whole strip, then the beam contracts.
	float beam = glow(y/(1.+3.*impact));
	light += hit*(red*.27 + amber*(.2+glow(y*.1)) + hot*(beam*1.5+.22*bars));
	float opacity = max(max(rail,cap), fill+.21+hit*.4);
	COLOR = vec4(canvas_ink(light), min(1.,opacity));
}
