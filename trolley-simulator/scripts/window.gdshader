shader_type spatial;
// Ön cərgə binaların pəncərələri (v1.2.0): çərçivə + arxasında "saxta otaq" (interior mapping: həndəsəsiz dərinlik), pərdə/jalüz,
// gecə lampalı otaqlar, şüşədə səma əksi (hər şüşə azca fərqli əyilir). Bütün əhvallarda işləyir.
// Şüşələrin yeri GLB-dən ölçülüb: 1-ci mərtəbə ±0.90 x 0.40..2.90; yuxarı ±0.525 x (mərtəbə + 1.28..3.33); dam pəncərəsi bay sərhədində ±0.40.

uniform float bay = 3.3;
uniform float floor_h = 3.5;
uniform float roof_y = 18.2;          // divarın yuxarısı: bundan yuxarıda dam pəncərələri
uniform float lit_chance = 0.0;
uniform float ground_chance = 0.0;
uniform float lit_energy = 1.0;
uniform float day = 0.12;              // sönük otağın gündüz işığı
uniform float reflect_rough = 0.05;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying vec3 lp;
varying vec3 ln;
varying vec3 cam_l;
varying flat vec3 seed;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	cam_l = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	seed = floor(NODE_POSITION_WORLD * 0.5);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Zolağın pikseldəki payı (qutu süzgəci): zolaq pikseldən nazik olanda da orta parlaqlıq sabit qalır, titrəmir.
float bar(float d, float hw, float fw) {
	return clamp((min(d + fw * 0.5, hw) - max(d - fw * 0.5, -hw)) / max(fw, 0.0001), 0.0, 1.0);
}

void fragment() {
	bool roof = lp.y > roof_y;
	float fl = roof ? 9.0 : floor(lp.y / floor_h);
	bool ground = fl < 0.5;
	float ci;
	vec2 c0;   // şüşənin mərkəzi (x, y)
	vec2 hs;   // yarım ölçü
	if (roof) {
		ci = floor(lp.x / bay + 0.5) + 100.0;
		c0 = vec2((ci - 100.0) * bay, roof_y + 1.60);
		hs = vec2(0.40, 0.45);
	} else {
		ci = floor(lp.x / bay);
		c0 = vec2((ci + 0.5) * bay, fl * floor_h + (ground ? 1.65 : 2.305));
		hs = ground ? vec2(0.90, 1.25) : vec2(0.525, 1.025);
	}
	vec3 id = vec3(ci, fl, 0.0) + seed;
	vec2 q = lp.xy - c0;                         // şüşədə metr
	float fx = max(length(vec2(dFdx(lp.x), dFdy(lp.x))), 0.0005);   // pikselin eni və hündürlüyü (fasad yandan görünəndə çox fərqlənir)
	float fyy = max(length(vec2(dFdx(lp.y), dFdy(lp.y))), 0.0005);
	float fw = max(fx, fyy);

	// ---- çərçivə ----
	float bw = ground ? 0.07 : 0.055;
	vec2 e = hs - abs(q);
	float ty = ground ? hs.y * 0.50 : hs.y * 0.42;
	float glass_in = bar(q.x, hs.x - bw, fx) * bar(q.y, hs.y - bw, fyy);
	float frame = 1.0 - glass_in * (1.0 - bar(q.x, 0.028, fx)) * (1.0 - bar(q.y - ty, 0.026, fyy));   // kənar, orta dirək, üst köndələn
	if (ground) {
		frame = max(frame, smoothstep(-fyy * 0.5, fyy * 0.5, -hs.y * 0.62 - q.y));                   // vitrinin alt paneli
	}
	if (ln.z < 0.7) {
		frame = 1.0;
	}
	float hb = hash13(vec3(seed.x, 3.0, seed.z));
	vec3 fcol = hb < 0.35 ? vec3(0.55, 0.53, 0.48) : (hb < 0.6 ? vec3(0.10, 0.065, 0.04) : (hb < 0.8 ? vec3(0.05, 0.085, 0.07) : vec3(0.07, 0.075, 0.085)));
	fcol *= 0.8 + 0.3 * texture(noise, q * 0.7).g;

	// ---- otaq (interior mapping) ----
	vec3 rd = normalize(lp - cam_l);
	rd.z = min(rd.z, -0.02);
	float depth = ground ? 5.0 : 3.6;
	vec3 ro = vec3(lp.x - (roof ? c0.x : (ci + 0.5) * bay), lp.y - fl * floor_h, 0.0);
	if (roof) {
		ro.y = q.y + 1.6;
	}
	vec3 bmin = vec3(-bay * 0.5, 0.1, -depth);
	vec3 bmax = vec3(bay * 0.5, 3.35, 0.0);
	vec3 tt = (mix(bmin, bmax, step(vec3(0.0), rd)) - ro) / rd;
	float tx = tt.x;
	float tyy = tt.y;
	float tz = (-depth) / rd.z;
	float tm = min(tx, min(tyy, tz));
	vec3 hit = ro + rd * tm;
	float h1 = hash13(id + vec3(1.0, 5.0, 2.0));
	float h2 = hash13(id + vec3(4.0, 1.0, 9.0));
	float h3 = hash13(id + vec3(8.0, 6.0, 3.0));
	vec3 wallc = mix(vec3(0.62, 0.55, 0.45), mix(vec3(0.45, 0.52, 0.50), vec3(0.66, 0.60, 0.56), h2), h1);
	vec3 rc;
	if (tm == tz) {
		rc = wallc;
		// arxa divarda şkaf / şəkil / qapı siluetləri
		vec2 b = vec2(hit.x, hit.y);
		float cx = (h3 - 0.5) * 1.8;
		if (abs(b.x - cx) < 0.45 + 0.35 * h1 && b.y < 1.1 + 1.0 * h2) {
			rc = mix(vec3(0.16, 0.09, 0.05), vec3(0.30, 0.24, 0.18), h2);
		} else if (abs(b.x + cx * 0.9) < 0.32 && abs(b.y - 1.9) < 0.26) {
			rc = mix(vec3(0.20, 0.28, 0.36), vec3(0.55, 0.30, 0.18), h3);
		}
	} else if (tm == tx) {
		rc = wallc * 0.72;
	} else {
		rc = rd.y > 0.0 ? vec3(0.70, 0.68, 0.64) : vec3(0.24, 0.15, 0.09);
	}
	float lit = hash13(id + vec3(0.0, 0.0, 7.0)) < (ground ? ground_chance : lit_chance) ? 1.0 : 0.0;
	// lampa tavandadır: yaxın səthlər daha işıqlı
	float ld = length(hit - vec3(0.0, 2.7, -depth * 0.5));
	float lamp = 1.5 / (0.6 + ld * ld * 0.55);
	float ht = hash13(id + vec3(3.0, 1.0, 0.0));
	vec3 lc = ht < 0.14 ? vec3(0.72, 0.84, 1.0) : mix(vec3(1.0, 0.58, 0.26), vec3(1.0, 0.78, 0.50), ht);
	float daylight = day * exp(hit.z * 0.45);
	vec3 room = rc * (vec3(daylight) + lit * lc * lamp * lit_energy * mix(0.6, 1.15, h2));

	// ---- pərdə / jalüz (şüşənin dərhal arxasında) ----
	float ck = hash13(id + vec3(2.0, 7.0, 5.0));
	float cov = 0.0;
	vec3 cc = mix(vec3(0.74, 0.70, 0.62), mix(vec3(0.55, 0.30, 0.24), vec3(0.35, 0.42, 0.45), h3), step(0.62, h1));
	vec2 pq = q + rd.xy / -rd.z * -0.10;
	if (!ground || roof) {
		if (ck < 0.62) {                                                   // iki tərəfə çəkilmiş pərdə
			float open = mix(0.05, 0.85, h2) * hs.x;
			float ed = open + 0.05 * sin(pq.y * 1.7 + h1 * 6.0);
			cov = smoothstep(ed - 0.01, ed + 0.01 + fw, abs(pq.x));
			cc *= 0.70 + 0.30 * sin(pq.x * 58.0 + sin(pq.y * 2.0) * 1.5) * (1.0 - smoothstep(0.02, 0.06, fw));
		} else if (ck < 0.80) {                                            // jalüz
			float bot = mix(-0.8, 0.9, h2) * hs.y;
			cov = smoothstep(bot - 0.01, bot + 0.01 + fw, pq.y);
			cc = vec3(0.70, 0.68, 0.62) * (0.80 + 0.20 * sin(pq.y * 120.0) * (1.0 - smoothstep(0.01, 0.03, fw)));
		}
	}
	vec3 curtain = cc * (vec3(day * 1.5) + lit * lc * lit_energy * 0.55);
	vec3 inside = mix(room, curtain, cov * 0.94);
	// uzaqda otağın içindəki xırda siluetlər titrəməsin: pəncərənin orta rənginə keçir
	vec3 lit_avg = lit * lc * lit_energy * mix(0.6, 1.15, h2);
	vec3 avg_in = mix(wallc * 0.62 * (vec3(day * 0.45) + lit_avg * 0.55), cc * (vec3(day * 1.5) + lit_avg * 0.5), (ground && !roof) ? 0.0 : (ck < 0.80 ? 0.5 : 0.0));
	inside = mix(inside, avg_in, smoothstep(0.05, 0.16, fw));

	// ---- şüşə ----
	vec2 tilt = (vec2(hash13(id + 11.0), hash13(id + 17.0)) - 0.5) * 0.035
		+ (texture(noise, (lp.xy + seed.xz) * 0.23).ra - 0.5) * 0.03;
	vec3 no = normalize(vec3(tilt, 1.0));
	vec3 nl = mix(no, ln, frame);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nl, 0.0)).xyz);
	float fres = 0.05 + 0.95 * pow(1.0 - clamp(dot(-rd, vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 5.0);
	// çərçivə dərinliyi: şüşənin kənarında kölgə
	float edge = mix(0.55, 1.0, smoothstep(0.0, 0.16 + fw, min(e.x, e.y) - bw)) * mix(0.75, 1.0, smoothstep(0.0, 0.25, e.y - bw + step(q.y, 0.0)));
	ALBEDO = mix(vec3(0.012, 0.015, 0.018), fcol, frame);
	EMISSION = inside * edge * (1.0 - fres) * (1.0 - frame);
	ROUGHNESS = mix(reflect_rough, 0.55, frame);
	SPECULAR = mix(0.75, 0.4, frame);
	METALLIC = 0.0;
}
