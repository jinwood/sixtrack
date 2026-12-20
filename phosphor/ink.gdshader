shader_type canvas_item;
render_mode unshaded;
#include "res://phosphor/canvas.gdshaderinc"

// Match the two shared drawing colours in the active canvas colour space.
uniform vec3 signal_ink;
uniform vec3 pilot_ink;
void vertex(){
	if (distance(COLOR.rgb, canvas_ink(vec3(88.,239.,255.)/255.)) < .007) COLOR.rgb=canvas_ink(signal_ink);
	else if (distance(COLOR.rgb, canvas_ink(vec3(220.,255.,67.)/255.)) < .007) COLOR.rgb=canvas_ink(pilot_ink);
}
