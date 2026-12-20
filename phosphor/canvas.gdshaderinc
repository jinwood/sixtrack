// Phosphor's procedural palettes are authored in sRGB. Godot converts standard
// drawing colours automatically, but procedural fragments supply their own RGB.
uniform bool linear_canvas = false;

vec3 canvas_ink(vec3 rgb) {
	if (!linear_canvas) return rgb;
	// Roll off overbright traces before conversion so intersections stay white.
	vec3 excess = max(rgb - 1., vec3(0.));
	vec3 c = clamp(rgb, vec3(0.), vec3(1.)) + .42 * excess / (1. + excess);
	return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c));
}
