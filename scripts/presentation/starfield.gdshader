shader_type canvas_item;
render_mode unshaded;

uniform int era = 0;
uniform int detail = 2;
uniform float flight_time = 0.0;

// Work on the arena's logical pixel grid. The playfield rotates this whole sky.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2d(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f * (3.0 - 2.0*f);
	return mix(mix(hash(cell), hash(cell + vec2(1,0)), f.x),
		mix(hash(cell + vec2(0,1)), hash(cell + vec2(1,1)), f.x), f.y);
}

float clouds(vec2 p) {
	return noise2d(p)*0.55 + noise2d(p*2.1 + 23.0)*0.30 + noise2d(p*5.4)*0.15;
}

// One point per cell on independent depth planes. Scroll the cell grid itself,
// so no stars suddenly jump when crossing a boundary.
vec3 stars(vec2 p, float spacing, float speed, float layer) {
	vec2 v = p - vec2(0.0, floor(flight_time * speed));
	vec2 cell = floor(v/spacing) + 47.0*layer;
	float k = hash(cell);
	vec2 star = floor(vec2(k, hash(cell+15.0)) * (spacing-4.0)) + 2.0;
	vec2 d = abs(mod(v, spacing) - star);
	float distance_px = max(d.x, d.y);
	if (distance_px > 2.0) { return vec3(0.0); }
	float intensity = 0.22 + 0.42 * hash(cell + 83.0);
	if (era == 0) { return vec3(distance_px < 0.5 ? intensity : 0.0); }
	float shimmer = 0.71 + 0.29 * sin(flight_time * (0.55 + k*1.3) + k*62.8);
	vec3 tint = era == 1 ? vec3(0.46,0.90,0.83) : mix(vec3(0.49,0.62,1.0),vec3(0.85,0.93,1.0),k);
	if (k > 0.90) { tint = vec3(1.0,0.72,0.51); }
	float shape = float(distance_px < 0.5);
	if (layer > 1.5 && k > 0.68 && min(d.x,d.y) < 0.5 && distance_px > 0.5) {
		shape = (distance_px < 1.5 ? 0.44 : 0.17) * shimmer;
	}
	return tint * intensity * shimmer * shape * (0.59 + layer*0.20);
}

vec3 nebula(vec2 p) {
	vec2 uv = p / 115.0 + vec2(float(era)*4.0, -flight_time * 0.009);
	float drift = clouds(uv + vec2(0.015*flight_time,0));
	float dust = clouds(uv * 1.8 + drift*1.5);
	float lane = p.y + p.x*0.51 - 267.0 + (drift - 0.5)*165.0;
	if (era == 5) { lane = p.y - p.x*0.41 - 88.0 + (drift-0.5)*186.0; }
	float veil = 1.0 - smoothstep(0.0,125.0,abs(lane));
	float filaments = smoothstep(0.28, 0.86, dust) * veil;
	vec3 shade = vec3(0.12,0.05,0.21);
	vec3 light = vec3(0.13,0.18,0.36);
	if (era == 4) { shade = vec3(0.035,0.09,0.25); light = vec3(0.08,0.34,0.42); }
	if (era == 5) { shade = vec3(0.03,0.17,0.20); light = vec3(0.05,0.45,0.32); }
	if (era == 6) { shade = vec3(0.17,0.045,0.27); light = vec3(0.41,0.095,0.38); }
	float wisp = 1.0 - smoothstep(0.0,18.0,abs(lane + 23.0 * (dust-0.5)));
	vec3 haze = shade*filaments + light*(wisp*filaments*0.57);
	if (era >= 4) {
		float grain = noise2d(uv*23.0 + dust*4.0);
		float strand = lane + 112.0*(dust-0.48) + 14.0*(grain-0.5);
		float rim = 1.0-smoothstep(0.0,9.0,abs(strand+12.0));
		haze *= 0.55+0.50*smoothstep(0.0,14.0,abs(strand));
		haze += (light+shade)*filaments*(0.24*rim+0.35*max(grain-0.52,0.0));
	}
	return haze;
}

vec2 tilt(vec2 p, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(c*p.x - s*p.y,s*p.x + c*p.y);
}

// Color Arcade has a terraced gas giant. Neon Overdrive adds storm bands,
// illuminated rings with gaps, and a luminous atmosphere.
vec3 giant(vec3 sky, vec2 p, bool neon) {
	float radius = neon ? 53.0 : 38.0;
	vec2 q = tilt(p, neon ? -0.39 : 0.36);
	float r = length(q);
	vec3 result = sky;
	if (neon) {
		result += vec3(0.0,0.14,0.15)*exp(-abs(r-radius)*0.065);
		float phase = flight_time*0.14 + 0.65;
		vec2 satellite = q - vec2(114.0*cos(phase),42.0*sin(phase));
		float d = length(satellite);
		if (d < 8.0 && (r > radius || sin(phase)>0.0)) {
			float crescent = smoothstep(-2.0,6.0,-satellite.x-satellite.y*0.65);
			return mix(vec3(0.06,0.065,0.14),vec3(0.33,0.22,0.41),crescent);
		}
	}
	if (r < radius) {
		vec2 uv = q/radius;
		float z = sqrt(max(0.0,1.0-dot(uv,uv)));
		float bands = uv.y + 0.11*z;
		float light = clamp(dot(vec3(uv,z), vec3(-0.66,-0.70,0.23)),0.0,1.0);
		if (neon) {
			float storm = clouds(vec2(uv.x*2.6+flight_time*0.08,bands*9.0));
			float stripe = sin(37.0*bands + 5.0*storm);
			vec3 ocean = mix(vec3(0.035,0.17,0.24),vec3(0.10,0.50,0.44),0.5+0.5*stripe);
			result = vec3(0.02,0.055,0.12) + ocean*(0.10+light*0.76);
			result += pow(1.0-z,4.0)*vec3(0.16,0.30,0.27);
		} else {
			float stripe = step(0.48, fract(bands*3.5));
			vec3 rock = mix(vec3(0.26,0.13,0.32),vec3(0.40,0.19,0.29),stripe);
			result = vec3(0.10,0.075,0.19) + rock*floor(light*4.0)/4.0;
		}
	}
	float ring = length(q*vec2(1.0,4.9))/radius;
	if ((q.y > 0.0 || r > radius) && ring > 1.26 && ring < 1.96) {
		if (neon) {
			float band = 0.43 + 0.13*sin(23.0*ring) + 0.11*sin(14.0*ring);
			if (ring > 1.6 && ring < 1.72) { band = 0.0; }
			if (abs(ring-1.85)<0.05 || abs(ring-1.29)<0.045) { band = 0.83; }
			result = mix(result, mix(vec3(0.41,0.19,0.56),vec3(0.12,0.56,0.55),ring-1.1),band);
		} else if (ring < 1.52 || abs(ring-1.7) < 0.045) {
			result = vec3(0.42,0.28,0.29);
		}
	}
	return result;
}

// Cratered moon with a cool, sunlit limb.
vec3 moon(vec3 sky, vec2 p, float radius) {
	vec2 uv = p/radius;
	float r = length(uv);
	if (r > 1.0) { return sky; }
	float z = sqrt(max(0.0,1.0-r*r));
	vec2 surface = uv + vec2(0.02*flight_time, 0.0);
	float light = max(0.0,dot(vec3(uv,z),vec3(0.76,-0.57,0.18)));
	float stone = 0.62 + noise2d(surface*7.0)*0.38;
	for (int i = 0; i < 8; i++) {
		vec2 center = vec2(hash(vec2(float(i),8)),hash(vec2(float(i),3)))*1.6 - 0.8;
		float crater = length(uv - center)/(0.09+0.055*float(i%3));
		if (crater < 1.0) { stone *= 0.51; }
		else if (crater < 1.21) { stone *= 1.48; }
	}
	return vec3(0.074,0.06,0.155) + vec3(0.31,0.24,0.40)*floor(5.0*light*stone)/5.0;
}

vec3 ocean_world(vec3 sky, vec2 p) {
	float radius = 70.0;
	vec2 uv = p/radius;
	float r = length(uv);
	if (r > 1.0) { return sky + vec3(0.025,0.15,0.33)*exp(-13.0*(r-1.0)); }
	float z = sqrt(max(0.0,1.0-r*r));
	float light = smoothstep(-0.12,0.84,dot(vec3(uv,z),vec3(-0.86,-0.42,0.20)));
	vec2 globe = vec2(atan(uv.x,max(z,0.001)),asin(uv.y)) * 2.2;
	float land = clouds(globe + vec2(0.053*flight_time,0));
	float weather = clouds(globe*vec2(2.0,3.0) + vec2(0.085*flight_time, 13.0));
	vec3 terrain = mix(vec3(0.03,0.18,0.40),vec3(0.095,0.37,0.33),smoothstep(0.49,0.53,land));
	terrain = mix(terrain,vec3(0.45,0.60,0.72),smoothstep(0.51,0.72,weather));
	return vec3(0.017,0.04,0.10) + terrain*light*0.63 + vec3(0.06,0.22,0.35)*pow(1.0-z,3.0);
}

// The far side of the accretion disk arcs above and below the shadow.
// Spiral lanes closer to the center turn faster.
vec3 singularity(vec3 sky, vec2 p) {
	vec2 q = tilt(p,0.31);
	float r = length(q);
	float angle = atan(q.y,q.x+0.0001);
	float disk = length(q*vec2(1.0,5.7));
	float orbit = atan(q.y*5.7,q.x+0.0001);
	float phase = orbit*3.0 + disk*0.084 - flight_time*180.0/max(disk,40.0);
	float streams = 0.54 + 0.23*sin(phase) + 0.13*sin(disk*0.30 + phase);
	float band = (1.0-smoothstep(44.0,130.0,disk))*smoothstep(22.0,44.0,disk);
	vec3 hot = vec3(0.68,0.42,0.18);
	vec3 cool = vec3(0.36,0.11,0.65);
	vec3 result = sky + cool*0.23*exp(-abs(r-34.0)*0.03);
	float arc = length(q*vec2(1.0,q.y < 0.0 ? 1.34 : 1.85));
	float plume = exp(-abs(arc-48.0)*0.16)*(0.65+0.2*sin(arc*1.05+angle*3.0-flight_time*2.0));
	result += mix(cool, hot, 0.65)*plume*0.72;
	result += vec3(0.24,0.17,0.12)*exp(-abs(arc-45.0)*0.65);
	if (r < 25.0) { result = vec3(0.015,0.01,0.047); }
	result += mix(cool,hot,0.74)*exp(-abs(r-25.0)*0.78);
	if (q.y >= 0.0 || r > 25.0) {
		result += mix(hot,cool,smoothstep(40.0,105.0,disk))*streams*band;
	}
	return result;
}

void fragment() {
	vec2 p = floor(UV * 384.0);
	vec3 base = COLOR.rgb;
	vec3 sky = base;
	if (detail > 0) {
		bool full = detail == 2;
		if (full && era >= 3) { sky += nebula(p); }
		float spacing = floor(48.0 - float(era)*3.5);
		sky += stars(p, full ? spacing : 71.0, era == 0 ? 0.0 : 1.0, 0.0);
		if (era > 0) { sky += stars(p, full ? spacing+2.0 : 62.0, 2.5+float(era), 1.0); }
		if (full) {
			if (era >= 2) { sky += stars(p,44.0+floor(spacing*0.4),9.0+float(era)*2.0,2.0); }
			float sway = 6.0*sin(flight_time*0.1);
			if (era == 2) { sky = giant(sky,p-vec2(308,93.0+sway),false); }
			if (era == 3) { sky = moon(sky,p-vec2(51,103.0+sway),53.0); }
			if (era == 4) { sky = ocean_world(sky,p-vec2(345,119.0+sway)); }
			if (era == 5) { sky = giant(sky,p-vec2(73,108.0+sway),true); }
			if (era == 6) { sky = singularity(sky,p-vec2(276,108.0+sway)); }
		}
		// Fade scenery at the rail and cap the brightest channel below weapon fire.
		sky *= min(1.0, (era == 0 ? 0.66 : 0.49) / max(0.01,max(max(sky.r,sky.g),sky.b)));
		sky = mix(sky,base,smoothstep(287.0,360.0,p.y));
	}
	COLOR = vec4(sky,1.0);
}
