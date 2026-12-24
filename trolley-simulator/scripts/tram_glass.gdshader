shader_type spatial;
render_mode cull_disabled;   // GLB-də ön şüşənin aşağı hissəsinin üzü içəri baxır: tək üzlü çəkiləndə tramvayın qabağında dəlik qalırdı
// Tramvay pəncərələri (v1.2.0): düz sarı/qara lövhə əvəzinə salon görünür: tavan işığı, oturacaq siluetləri, dirəklər; gündüz səma əksi.
uniform float lit = 0.0;             // 0 gündüz .. 1 gecə
uniform float ek = 1.0;              // OpenGL-də emissiya zəif çıxır
uniform float y0 = 0.9;
uniform float y1 = 2.7;

varying vec3 lp;
varying vec3 ln;
varying vec3 cam_l;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	cam_l = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float hash11(float p) {
	return fract(sin(p * 12.9898) * 43758.5453);
}

void fragment() {
	vec3 rd = normalize(lp - cam_l);
	vec3 col = vec3(0.0);
	if (abs(ln.x) > 0.5) {
		// salonun o biri tərəfinə qədər şüa (en ~2.4 m)
		float t = 2.3 / max(abs(rd.x), 0.12);
		vec3 h = lp + rd * t;
		float ceil_t = (2.75 - lp.y) / max(rd.y, 0.0001);
		float floor_t = (0.45 - lp.y) / min(rd.y, -0.0001);
		float v = clamp((h.y - 0.45) / 2.3, 0.0, 1.0);
		vec3 wall = mix(vec3(0.35, 0.33, 0.30), vec3(0.75, 0.73, 0.68), v);
		if (h.y < 1.55 && h.y > 0.45 && fract(h.z / 0.85) < 0.72) {
			wall = vec3(0.05, 0.10, 0.22);                       // oturacaq
		} else if (h.y > 1.5 && h.y < 2.45 && fract(h.z / 1.9) > 0.12) {
			wall = vec3(0.03, 0.04, 0.06);                       // qarşı pəncərə
		}
		col = wall;
		if (rd.y > 0.0 && ceil_t < t) {
			vec3 c = lp + rd * ceil_t;
			float strip = 1.0 - smoothstep(0.10, 0.16, abs(abs(c.x) - 0.45));
			col = vec3(0.70) + strip * 1.6;                      // tavan + işıq zolaqları
		} else if (rd.y < 0.0 && floor_t < t) {
			col = vec3(0.16, 0.16, 0.17);
		}
		// yaxın dirək
		float t2 = 0.75 / max(abs(rd.x), 0.12);
		vec3 q = lp + rd * t2;
		if (abs(fract(q.z / 2.1) - 0.5) < 0.012) {
			col = vec3(0.95, 0.65, 0.10);
		}
	} else {
		col = vec3(0.25, 0.23, 0.20) * mix(0.4, 1.0, smoothstep(1.2, 2.6, lp.y)) * mix(0.35, 1.0, smoothstep(1.0, 1.5, lp.y));   // qabaq/arxa şüşə: kabin tutqun, aşağıda pult
	}
	if (abs(ln.x) <= 0.5) {
		col *= mix(1.0, 0.16, lit);                              // gecə kabin işıqsızdır
	}
	vec3 warm = vec3(1.0, 0.84, 0.60);
	EMISSION = col * mix(vec3(0.035), warm * 0.62, lit) * ek;
	ALBEDO = vec3(0.008, 0.010, 0.013);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
