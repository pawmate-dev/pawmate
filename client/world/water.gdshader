shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec4 deep : source_color = vec4(0.12,0.48,0.66,1.);
uniform vec4 shallow : source_color = vec4(0.37,0.81,0.75,1.);
uniform vec4 foam : source_color = vec4(0.93,1.,0.96,1.);
uniform float swell = 1.;
varying vec2 world_xz;
varying float height;

void vertex() {
	vec2 p = VERTEX.xz;
	world_xz = p;
	// Three travelling swells with different bearings. Keep crests below
	// the pier deck even at spring high water.
	vec3 phase = vec3(dot(p,vec2(1.3,1.7)),dot(p,vec2(-2.7,1.0)),dot(p,vec2(.5,4.3)))
		- TIME * vec3(1.7,2.2,2.8);
	vec3 amplitude = vec3(.053,.029,.018)*swell;
	VERTEX.y += dot(amplitude,sin(phase));
	height = VERTEX.y + MODEL_MATRIX[3].y;
	vec3 slope = amplitude*cos(phase);
	NORMAL = normalize(vec3(-dot(slope,vec3(1.3,-2.7,.5)),1.,-dot(slope,vec3(1.7,1.,4.3))));
}

void fragment() {
	// UV.x is the beach elevation at this point. Moving the actual water
	// mesh moves the breaking waves and wet edge with it.
	float depth = height - UV.x;
	vec2 p = world_xz;
	float streak = sin(2.8*p.x + sin(3.2*p.y + TIME)) + sin(p.x*1.9-p.y*5.3-TIME*1.9);
	float ripples = sin(12.*p.y+1.6*sin(1.9*p.x+TIME*.6)+TIME*2.5);
	float glitter = (1.-smoothstep(.04,.36,length(fwidth(p))))*smoothstep(1.36,1.83,streak)*smoothstep(.72,.98,ripples);
	float breaker = sin(19.*depth+TIME*2.8+streak);
	float edge = 1.-smoothstep(.035,.095,depth+.014*streak);
	float lace = smoothstep(.78,.98,breaker)*smoothstep(-.1,1.6,streak)*(1.-smoothstep(.1,.54,depth));
	vec3 ocean = mix(shallow.rgb,deep.rgb,smoothstep(.1,3.6,depth));
	ALBEDO = mix(ocean,foam.rgb,clamp(edge+.72*lace+.49*glitter,0.,1.));
	ROUGHNESS = .78;
}
