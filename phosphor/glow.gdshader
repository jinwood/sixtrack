shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float gain = .82;
uniform bool linear_canvas = false;
uniform float highlight_limit = 1.;

void fragment(){
	vec3 ink=textureLod(screen_tex,SCREEN_UV,0.).rgb;
	vec3 near_glow=textureLod(screen_tex,SCREEN_UV,2.).rgb;
	vec3 far_glow=textureLod(screen_tex,SCREEN_UV,4.).rgb;
	// Avoid fog on the small type outside the arena.
	float edge=smoothstep(.08,.115,min(SCREEN_UV.y,1.-SCREEN_UV.y));
	float strength=gain*mix(.15,1.,edge);
	if (linear_canvas) {
		// Keep the glow radius stable across displays. Only the brightest
		// lines and impact cores use the extra range, after the bloom pass.
		vec3 light=max(near_glow-.05,vec3(0.))*.32+max(far_glow-.025,vec3(0.))*.37;
		vec3 base=ink+min(light,vec3(.65))*strength;
		float peak=max(base.r,max(base.g,base.b));
		float limit=mix(1.,highlight_limit,smoothstep(.098,.14,min(SCREEN_UV.y,1.-SCREEN_UV.y)));
		float boost=smoothstep(.60,1.15,peak)*.52*(limit-1.);
		COLOR=vec4(base*min(1.+boost,limit/max(peak,.001)),1.);
	} else {
		vec3 light=max(near_glow-.14,vec3(0.))*.48+max(far_glow-.09,vec3(0.))*.67;
		COLOR=vec4(ink+(1.-ink)*light*strength,1.);
	}
}
