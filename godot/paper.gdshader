shader_type canvas_item;
render_mode unshaded;

uniform sampler2D grain : repeat_enable, filter_linear;
uniform sampler2D coast_mask : filter_linear, repeat_disable;
uniform bool show_land = true;
uniform bool overlay_land = false;
uniform float land_opacity = 1.0;

// Sampling at several radii gives an ink outline and progressively lighter shallows.
float ring(sampler2D mask, vec2 uv, vec2 r) {
	vec2 d = r * 0.7071;
	return (texture(mask, uv + vec2(r.x, 0.)).r + texture(mask, uv - vec2(r.x, 0.)).r
		+ texture(mask, uv + vec2(0., r.y)).r + texture(mask, uv - vec2(0., r.y)).r
		+ texture(mask, uv + d).r + texture(mask, uv - d).r
		+ texture(mask, uv + vec2(d.x,-d.y)).r + texture(mask, uv - vec2(d.x,-d.y)).r) * 0.125;
}

void fragment() {
	vec2 unit = vec2(1.0/1400.0, 1.0/1050.0);
	vec2 p = UV / unit;
	float stain = texture(grain, p/760.).r - .5;
	float pulp = texture(grain, p/190.).r - .5;
	float speck = texture(grain, p/24.).r - .5;
	float paper = .13*stain + .08*pulp + .115*speck;
	float land = show_land ? texture(TEXTURE, UV).r : 0.;
	float edge = show_land ? ring(coast_mask, UV, unit*1.6) : 0.;
	float near_shore = show_land ? ring(coast_mask, UV, unit*6.) : 0.;
	float coast = show_land ? ring(coast_mask, UV, unit*16.) : 0.;
	float wet = show_land ? ring(coast_mask, UV, unit*32.) : 0.;
	vec3 sea = vec3(.383,.607,.668) + paper;
	sea += vec3(.27,.18,.12) * (near_shore + coast*.68 + wet*.5);
	sea += vec3(.12,.10,.07) * smoothstep(.025,.14,near_shore) + .055*smoothstep(.025,.12,coast);
	float grass = smoothstep(-.16,.29,stain+.24*pulp) * wet;
	vec3 ground = mix(vec3(.93,.844,.655),vec3(.65,.70,.441),grass) + paper;
	ground -= .16*(1.-coast);
	vec3 color = mix(sea,ground,land);
	float ink = smoothstep(.05,.3,abs(land-edge));
	float coverage = max(max(land,edge),max(near_shore,max(coast,wet)));
	float alpha = overlay_land ? (coverage > 0.0 ? land_opacity : 0.0) : 1.0;
	COLOR = vec4(mix(color, vec3(.29,.24,.16)+paper,ink),alpha);
}

