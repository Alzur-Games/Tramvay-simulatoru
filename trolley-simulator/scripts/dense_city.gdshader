shader_type spatial;
// Arxa plan binaları (MultiMesh qutuları), v1.2.0: 32 piksellik tekstura əvəzinə pəncərələr shader-də hesablanır:
// hər məsafədə kəskin, uzaqda orta rəngə keçir (titrəmə yoxdur). Damlarda pəncərə yoxdur. Gecə: bütöv yanan pəncərələr, məsafə ilə zəifləyir.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float emit_energy = 0.0;
uniform float lit_chance = 0.32;
uniform float fade_near = 60.0;
uniform float fade_far = 260.0;
uniform float far_factor = 0.18;
uniform vec3 glass : source_color = vec3(0.16, 0.20, 0.25);

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 inst_col;
varying flat vec3 seed;
varying vec3 lpos;        // qutunun öz koordinatı (m), küncdən
varying flat vec3 dims;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	inst_col = COLOR;
	seed = floor(MODEL_MATRIX[3].xyz);
	dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = (VERTEX + 0.5) * dims;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	bool roof = abs(wnrm.y) > 0.7;
	bool xs = abs(wnrm.x) > abs(wnrm.z);
	vec2 p = roof ? wpos.xz : vec2(xs ? wpos.z : wpos.x, wpos.y);
	float n1 = texture(noise, p / 31.0 + seed.xz * 0.07).r;
	float st = texture(noise, vec2(p.x / 9.0, p.y / 47.0) + seed.xz * 0.013).b;
	vec3 wall = inst_col.rgb * mix(0.80, 1.10, n1) * mix(0.82, 1.04, st);
	ROUGHNESS = 0.9;
	if (roof) {
		ALBEDO = wall * 0.55;
	} else {
		float kind = hash13(seed + 3.0);
		vec2 cell = kind < 0.4 ? vec2(3.0, 3.2) : (kind < 0.75 ? vec2(2.2, 3.3) : vec2(4.2, 3.4));
		vec2 hw = kind < 0.4 ? vec2(0.26, 0.31) : (kind < 0.75 ? vec2(0.30, 0.34) : vec2(0.42, 0.29));   // xananın payı (yarım)
		// xana binanın eninə tam sığır: küncdə yarımçıq pəncərə qalmır; damda 1.2 m parapet
		vec2 wh = vec2(xs ? dims.z : dims.x, dims.y - 1.2);
		cell = wh / max(floor(wh / cell), vec2(1.0));
		vec2 u = vec2(xs ? lpos.z : lpos.x, lpos.y) / cell;
		vec2 id = floor(u);
		vec2 f = fract(u) - vec2(0.5, 0.52);
		vec2 fw2 = fwidth(u);
		vec2 aa = max(fw2, vec2(0.004));
		vec2 m2 = clamp((min(f + aa * 0.5, hw) - max(f - aa * 0.5, -hw)) / aa, 0.0, 1.0);   // qutu süzgəci: titrəmir
		float par = step(dims.y - 1.2, lpos.y);
		float win = m2.x * m2.y * (1.0 - par);
		vec2 fo = hw + vec2(0.035);
		vec2 mf = clamp((min(f + aa * 0.5, fo) - max(f - aa * 0.5, -fo)) / aa, 0.0, 1.0);
		float fr = mf.x * mf.y * (1.0 - par) - win;                                      // çərçivə
		float far_m = smoothstep(0.35, 0.9, max(fw2.x, fw2.y));            // uzaqda orta örtük
		float avg = 4.0 * hw.x * hw.y;
		win = mix(win, avg * (1.0 - par), far_m);
		fr *= 1.0 - far_m;
		float h = hash13(vec3(id, 1.0) + seed);
		float hi = hash13(vec3(id, 5.0) + seed);
		vec3 g = glass * mix(0.45, 1.5, mix(h, 0.5, far_m));
		g = mix(g, vec3(0.42, 0.40, 0.36), step(0.82, hi) * 0.7 * (1.0 - far_m));   // pərdəli
		// yaxından: çərçivə dirəyi və köndələn
		float mu = 1.0 - smoothstep(0.012, 0.012 + aa.x, abs(f.x));
		mu = max(mu, 1.0 - smoothstep(0.010, 0.010 + aa.y, abs(f.y - hw.y * 0.35)));
		mu *= 1.0 - smoothstep(0.03, 0.12, max(fw2.x, fw2.y));
		g = mix(g, wall * 0.8, mu);
		g *= mix(1.0, 0.55, smoothstep(hw.y * 0.35, hw.y, f.y) * (1.0 - far_m));     // yuxarı kənarda dərinlik kölgəsi
		wall *= 1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.03 + fw2.y, abs(fract(u.y) - 0.02))) * (1.0 - far_m);   // mərtəbə xətti
		vec3 c = mix(wall, wall * 1.12, fr);
		ALBEDO = mix(c, g, win);
		ROUGHNESS = mix(0.9, 0.18, win * (1.0 - far_m * 0.7));
		if (emit_energy > 0.0) {
			float d = distance(wpos, CAMERA_POSITION_WORLD);
			float k = mix(1.0, far_factor, smoothstep(fade_near, fade_far, d));
			float on = step(hash13(vec3(id, 9.0) + seed), lit_chance);
			on = mix(on, lit_chance * 0.6, far_m);
			vec3 lc = h < 0.15 ? vec3(0.75, 0.85, 1.0) : mix(vec3(1.0, 0.62, 0.30), vec3(1.0, 0.82, 0.55), h);
			// otaq: tavan tərəfi parlaq, pərdəli tərəf tutqun
			float cur = smoothstep(hw.x * mix(0.1, 1.0, h), hw.x * mix(0.1, 1.0, h) + 0.03, abs(f.x));
			float sh = mix(mix(0.35, 1.0, smoothstep(-hw.y, hw.y, f.y)) * mix(1.0, 0.5, cur), 0.6, far_m);
			EMISSION = lc * on * win * (1.0 - mu) * emit_energy * k * mix(0.30, 1.1, hi * hi) * sh;
		}
		// küçə səviyyəsinə yaxın tündləşmə
		ALBEDO *= mix(0.6, 1.0, smoothstep(0.0, 14.0, wpos.y));
	}
}
