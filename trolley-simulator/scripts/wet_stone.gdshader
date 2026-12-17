shader_type spatial;
// Yaş daş döşəmə (Mərhələ 5, bənd 2). Hamısı prosedural, dünya koordinatlarında (xz):
//  - daş/kərpic naxışı (stagger=1: növbələşən cərgə, 0: düz plitə), tikiş, hər daşın öz tonu
//  - tikiş/relyef normalı (riyazi, tekstura yoxdur)
//  - gölməçə maskası: aşağı roughness (SSR + səma əksi), daha tünd, səthi düz
//  - uzaqda naxış piksel izinə görə solur (titrəmə olmasın)

uniform vec3 stone_a : source_color = vec3(0.30, 0.27, 0.25);
uniform vec3 stone_b : source_color = vec3(0.42, 0.38, 0.34);
uniform vec3 seam_col : source_color = vec3(0.08, 0.07, 0.07);
uniform vec2 cell = vec2(0.5, 0.25);       // daşın ölçüsü (m)
uniform float stagger = 1.0;               // 1: cərgələr yarım daş sürüşür
uniform float seam_width = 0.07;           // tikiş eni, kiçik tərəfə nisbətdə
uniform float relief = 0.015;              // relyef dərinliyi (m), normal gücünü təyin edir
uniform float wetness = 0.8;               // 0 quru .. 1 tam yaş
uniform float rough_dry = 0.7;
uniform float rough_wet = 0.28;
uniform float puddle_amount = 0.4;         // 0..1: gölməçə örtüyü
uniform float puddle_scale = 0.05;         // gölməçə ölçüsü (kiçik = böyük gölməçə)
uniform float puddle_rough = 0.03;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return s;
}

// x: hündürlük (0 tikiş .. 1 daş), y: daşın təsadüfi ədədi
vec2 stone(vec2 w) {
	vec2 uv = w / cell;
	float row = floor(uv.y);
	uv.x += stagger * 0.5 * mod(row, 2.0);
	vec2 id = floor(uv);
	vec2 f = fract(uv);
	vec2 d = min(f, 1.0 - f) * cell;
	float e = min(d.x, d.y);
	float sw = seam_width * min(cell.x, cell.y);
	float h = smoothstep(0.0, sw, e);
	float dome = 1.0 - 0.12 * dot(f - 0.5, f - 0.5) * 4.0;   // daşın üstü azca qabarıq
	return vec2(h * dome, hash21(id + 3.7));
}

float puddle_mask(vec2 w, float seam_h) {
	float pn = fbm(w * puddle_scale);
	float thr = mix(0.72, 0.38, puddle_amount);
	return smoothstep(thr, thr + 0.05, pn + (1.0 - seam_h) * 0.03);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = wpos.xz;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float up = smoothstep(0.7, 0.95, wn.y);   // yalnız üfüqi üzlərdə naxış

	float fp = max(length(dFdx(w)), length(dFdy(w)));          // piksel izi (m)
	float cmin = min(cell.x, cell.y);
	float fade = (1.0 - smoothstep(cmin * 0.12, cmin * 0.5, fp)) * up;

	vec2 s0 = stone(w);
	float pm = puddle_mask(w, s0.x);

	// Normal: dünya fəzasında hündürlük sahəsinin sonlu fərqləri, gölməçədə düz
	float e = max(0.004, fp * 0.5);
	float hx = stone(w + vec2(e, 0.0)).x - stone(w - vec2(e, 0.0)).x;
	float hz = stone(w + vec2(0.0, e)).x - stone(w - vec2(0.0, e)).x;
	float k = relief / (2.0 * e) * fade * (1.0 - pm * 0.85);
	vec3 nw = normalize(vec3(-hx * k, 1.0, -hz * k));
	nw = normalize(mix(wn, nw, up));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// Rəng
	vec3 col = mix(stone_a, stone_b, s0.y);
	col *= 0.88 + 0.24 * fbm(w * 3.0);                         // dən/ləkə
	col = mix(col, seam_col, (1.0 - s0.x) * fade * 0.9);
	col *= mix(1.0, 0.72, wetness);                             // yaş daş tündləşir
	col *= mix(1.0, 0.55, pm);                                  // gölməçə daha tünd
	ALBEDO = col;

	// Roughness: yaş daş hamar, tikiş daha kobud, gölməçə güzgü kimi
	float base = mix(rough_dry, rough_wet, wetness);
	base += (fbm(w * 1.3 + 5.0) - 0.5) * 0.25 * wetness;      // yarı quru ləkələr
	base = mix(base, 0.75, (1.0 - s0.x) * fade * 0.7);
	ROUGHNESS = clamp(mix(base, puddle_rough, pm), 0.02, 1.0);
	SPECULAR = 0.55;
	METALLIC = 0.0;
}
