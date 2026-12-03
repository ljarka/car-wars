shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool is_turntable = true;
uniform float radius = 2.65;

varying vec3 v_local;
varying vec3 v_nrm;

void vertex() {
	v_local = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	vec2 p = v_local.xz;
	float r = length(p);
	float ang = atan(p.y, p.x);

	float n_fine = texture(noise_tex, p * 1.45).r;
	float n_med = texture(noise_tex, p * 0.42 + vec2(0.17, 0.31)).r;
	float n_oil = texture(noise_tex, p * 0.24 - vec2(0.4, 0.2)).r;

	if (!is_turntable) {
		// Gritty monolithic poured concrete garage floor with aggregate, oil stains & hairline cracks.
		float n_grain = texture(noise_tex, p * 3.4 + vec2(0.41, 0.19)).r;
		float n_speck = texture(noise_tex, p * 7.5 - vec2(0.13, 0.57)).r;
		float n_blotch = texture(noise_tex, p * 0.28 + vec2(0.62, 0.11)).r;
		float tex = n_med * 0.40 + n_fine * 0.28 + n_grain * 0.20 + n_speck * 0.12;
		vec3 conc = mix(vec3(0.065, 0.058, 0.054), vec3(0.185, 0.160, 0.142), tex);
		// Dusty grime patches & subtle darker workshop stains.
		float grime = smoothstep(0.42, 0.78, n_blotch * 0.65 + n_fine * 0.35);
		conc = mix(conc, vec3(0.055, 0.048, 0.043), grime * 0.52);
		// Glossy dark oil spills on the concrete floor (low roughness sheen).
		float oil_a = smoothstep(0.95, 0.20, length(p - vec2(-2.25, 2.35))) * smoothstep(0.32, 0.65, n_oil);
		float oil_b = smoothstep(0.80, 0.18, length(p - vec2(2.45, 1.95))) * smoothstep(0.30, 0.62, n_med);
		float oil_c = smoothstep(0.75, 0.15, length(p - vec2(-2.65, -1.85))) * smoothstep(0.35, 0.68, n_fine);
		float oil = clamp(oil_a + oil_b + oil_c, 0.0, 1.0);
		conc = mix(conc, vec3(0.025, 0.022, 0.020), oil * 0.80);
		// Fine hairline concrete cracks.
		float crack_v = abs(texture(noise_tex, p * 0.55 + vec2(n_fine * 0.08)).r - 0.5);
		float crack = (1.0 - smoothstep(0.004, 0.015, crack_v)) * smoothstep(0.45, 0.75, n_blotch);
		conc = mix(conc, vec3(0.022, 0.019, 0.017), crack * 0.70);
		// Flush circular cutout gap + machined steel bearing rim around the rotating turntable.
		float gap = smoothstep(radius - 0.01, radius + 0.008, r) * (1.0 - smoothstep(radius + 0.032, radius + 0.048, r));
		float rim = smoothstep(radius + 0.042, radius + 0.056, r) * (1.0 - smoothstep(radius + 0.135, radius + 0.155, r));
		conc = mix(conc, vec3(0.018, 0.016, 0.014), gap);
		conc = mix(conc, vec3(0.14, 0.125, 0.115) * (0.80 + 0.4 * n_fine), rim);
		// Grime & corner shadow where the concrete meets the 3D garage walls.
		float edge_d = max(abs(p.x), abs(p.y));
		float wall_ao = mix(1.0, 0.34, smoothstep(2.70, 3.50, edge_d));
		conc *= wall_ao;
		ALBEDO = conc;
		ROUGHNESS = clamp(mix(0.84, 0.97, n_speck) - oil * 0.52 - rim * 0.42, 0.28, 0.97);
		METALLIC = rim * 0.65 + oil * 0.12;
	} else {
		bool is_top = v_nrm.y > 0.5;
		vec2 dp = fract(p * 5.2) - 0.5;
		float tread = smoothstep(0.18, 0.06, abs(dp.x + dp.y)) * smoothstep(0.32, 0.14, abs(dp.x - dp.y));
		vec2 dp2 = fract(p * 5.2 + 0.5) - 0.5;
		tread = max(tread, smoothstep(0.18, 0.06, abs(dp2.x - dp2.y)) * smoothstep(0.32, 0.14, abs(dp2.x + dp2.y)));

		vec3 col = mix(vec3(0.13, 0.11, 0.10), vec3(0.24, 0.20, 0.17), n_med * 0.65 + n_fine * 0.35);
		col += vec3(0.045, 0.040, 0.036) * tread * smoothstep(radius - 0.2, radius - 0.4, r);
		float rough = mix(0.68, 0.88, n_fine);
		float metal = mix(0.28, 0.48, tread);

		if (is_top) {
			float spoke_ang = abs(fract((ang / (2.0 * PI)) * 8.0 + 0.5) - 0.5) * r;
			float radial_seam = 1.0 - smoothstep(0.014, 0.032, spoke_ang);
			float ring_seam = (1.0 - smoothstep(0.015, 0.035, abs(r - 1.25)))
				+ (1.0 - smoothstep(0.018, 0.038, abs(r - (radius - 0.28))));
			float seam = clamp(radial_seam * smoothstep(0.50, 0.70, r) + ring_seam, 0.0, 1.0);
			col = mix(col, vec3(0.05, 0.04, 0.035), seam * 0.78);
			rough = mix(rough, 0.92, seam);

			float track = smoothstep(0.45, 0.0, abs(r - 1.15)) * smoothstep(0.35, 0.75, n_oil);
			col = mix(col, vec3(0.08, 0.07, 0.065), track * 0.45);
			rough = mix(rough, 0.48, track * 0.5);

			// Very subtle, heavily weathered hazard rim remnants on the rotating circle edge.
			float hazard_mask = smoothstep(radius - 0.24, radius - 0.20, r) * (1.0 - smoothstep(radius - 0.06, radius - 0.02, r));
			float stripe = smoothstep(0.42, 0.58, fract(ang * 5.73 + r * 0.5));
			vec3 haz_col = mix(vec3(0.12, 0.10, 0.09), vec3(0.38, 0.27, 0.10), stripe);
			float wear = smoothstep(0.28, 0.72, n_med * 0.6 + n_fine * 0.4);
			col = mix(col, haz_col, hazard_mask * wear * 0.42);
			metal = mix(metal, 0.22, hazard_mask * wear * 0.4);
			rough = mix(rough, 0.76, hazard_mask * wear * 0.4);

			col *= mix(0.68, 1.0, smoothstep(0.35, 2.0, r));
		} else {
			col = mix(vec3(0.09, 0.075, 0.07), vec3(0.16, 0.13, 0.11), n_fine);
			metal = 0.55;
			rough = 0.52;
		}
		ALBEDO = col;
		ROUGHNESS = clamp(rough, 0.25, 0.95);
		METALLIC = clamp(metal, 0.0, 0.85);
	}
}
