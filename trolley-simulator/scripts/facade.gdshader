shader_type spatial;
// Ön cərgə binaların daş/suvaq səthləri (v1.2.0). GLB-lərdə UV yoxdur: tekstura modelin öz koordinatında normal istiqamətinə görə
// proyeksiya olunur. Binanın ölçüləri məlumdur (bay 3.3 m, mərtəbə 3.5 m), ona görə sıxılma kölgəsi, pəncərə altı su izləri, künc daşları
// və birinci mərtəbənin rust daş bölgüsü riyazi hesablanır: həndəsə artmır, SSAO olmayan Yüngül versiyada da dərinlik görünür.
// kind: 0 divar (suvaq), 1 aşağı mərtəbə (rust daş), 2 haşiyə/karniz, 3 dam (şifer)

uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;
uniform vec3 color : source_color = vec3(0.84, 0.76, 0.60);
uniform vec3 trim : source_color = vec3(0.80, 0.75, 0.66);
uniform float tile = 3.0;
uniform float normal_k = 1.0;
uniform float half_w = 9.9;        // binanın yarım eni
uniform float top_y = 18.2;        // divarın yuxarısı
uniform float bay = 3.3;
uniform float floor_h = 3.5;
uniform float grime = 1.0;

varying vec3 lp;
varying vec3 ln;
varying flat vec3 seed;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	seed = NODE_POSITION_WORLD;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 an = abs(ln);
	bool front = an.z > 0.7;
	vec2 p = front ? lp.xy : (an.x > 0.7 ? lp.zy : lp.xz);
	if (kind == 3 && an.y < 0.97) {
		p = an.x > an.z ? vec2(lp.z, lp.y * 1.15) : vec2(lp.x, lp.y * 1.15);
	}
	vec2 off = fract(seed.xz * 0.137) * 7.0;
	vec3 t = texture(alb, (p + off) / tile).rgb;
	vec4 h = texture(nrh, (p + off) / tile);
	float big = texture(noise, (p + off * 3.0) / 19.0).r;
	float mid = texture(noise, (p + off) / 5.3).a;
	float streak = texture(noise, vec2((p.x + off.x) / 5.0, (p.y + off.y) / 26.0)).b;
	vec3 c;
	float rough = h.b;
	vec2 nn = (h.rg * 2.0 - 1.0) * normal_k;
	float ao = 1.0;
	float fw = max(length(dFdx(p)), length(dFdy(p)));

	if (kind == 3) {                                   // dam: boz-mavi şifer
		float l = dot(t, vec3(0.33)) / 0.255;
		c = color * mix(1.0, l, 0.85) * mix(0.75, 1.2, big);
		rough = mix(h.b, 0.55, 0.4);
		if (an.y > 0.97) {
			nn *= 0.4;
		}
	} else {
		float l = dot(t, vec3(0.33)) / 0.383;
		c = (kind == 2 ? trim : color);
		c *= mix(1.0, l, 0.9) * mix(0.86, 1.10, big) * mix(0.94, 1.05, mid);
		float dirty = 0.0;
		if (kind == 0) {
			float fy = mod(lp.y, floor_h);
			float fl = floor(lp.y / floor_h);
			float fx = (fract(lp.x / bay) - 0.5) * bay;
			if (front) {
				// pəncərə çərçivəsinin ətrafında sıxılma kölgəsi
				vec2 q = abs(vec2(fx, fy - 2.3)) - vec2(0.72, 1.22);
				float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
				ao *= 1.0 - 0.42 * (1.0 - smoothstep(0.0, 0.30, d));
				// pəncərə altından axan su izi
				float under = smoothstep(1.05, 0.95, fy) * smoothstep(-0.5, 0.95, fy) * (1.0 - smoothstep(0.45, 0.95, abs(fx)));
				dirty += under * smoothstep(0.35, 0.9, streak) * 0.75;
				// balkon altı (1-ci və 3-cü mərtəbə arası karniz)
				if (fl < 1.5) {
					ao *= 1.0 - 0.35 * (1.0 - smoothstep(4.6, 5.0, lp.y));
				}
				// künc daşları (quoin): növbələşən uzun/qısa blok
				float row = floor(lp.y / 0.5);
				float ql = mod(row, 2.0) < 0.5 ? 0.75 : 0.48;
				float ex = half_w - abs(lp.x);
				if (ex < ql) {
					vec2 e = vec2(min(ql - ex, ex + 0.3), min(fract(lp.y / 0.5), 1.0 - fract(lp.y / 0.5)) * 0.5);
					float g = 1.0 - smoothstep(0.012, 0.012 + max(0.018, fw), min(e.x, e.y));
					c = mix(trim * mix(1.0, l, 0.9) * mix(0.86, 1.06, hash21(vec2(row, floor(seed.z)))), c * 0.55, g * 0.7);
				}
			}
			if (!front) {
				// yan (qonşu) divar: suvaqsız əhəng daşı hörgü (aqlay), mərtəbə xətləri
				vec2 cs = vec2(0.62, 0.31);
				float rw = floor(p.y / cs.y);
				vec2 u = vec2(p.x + mod(rw, 2.0) * 0.31, p.y);
				vec2 f = fract(u / cs) * cs;
				vec2 e2 = min(f, cs - f);
				float aa = max(0.012, fw);
				float g = 1.0 - smoothstep(0.006, 0.006 + aa, min(e2.x, e2.y));
				float fade = 1.0 - smoothstep(0.05, 0.22, fw);
				vec3 st = mix(trim, color, 0.35) * 0.86 * mix(0.88, 1.08, big) * mix(1.0, l, 0.9);
				st *= mix(1.0, mix(0.78, 1.14, hash21(floor(u / cs) + floor(seed.xz))), fade);
				c = st * (1.0 - 0.42 * g * fade);
				nn *= 1.6;
				ao *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.25, abs(fy - 0.12)));
				ao *= mix(0.6, 1.0, smoothstep(0.0, 2.2, lp.y));
				dirty += smoothstep(0.45, 0.95, streak) * 0.35;
			}
			// damın karnizi altında kölgə və yağış zolaqları
			float under_top = 1.0 - smoothstep(0.0, 1.1, top_y - lp.y);
			ao *= 1.0 - 0.45 * under_top;
			dirty += (1.0 - smoothstep(0.0, 4.5, top_y - lp.y)) * smoothstep(0.55, 0.95, streak) * 0.7;
			dirty += smoothstep(0.72, 0.98, big) * 0.25;
		} else if (kind == 1) {
			// rust daş: 0.52 m cərgə, 1.1 m blok, V-tikiş
			float rh = 0.525;
			float row = floor(lp.y / rh);
			vec2 cell = vec2(1.1, rh);
			vec2 u = vec2(p.x + mod(row, 2.0) * 0.55, lp.y);
			vec2 id = floor(u / cell);
			vec2 f = fract(u / cell) * cell;
			vec2 e2 = min(f, cell - f);
			float aa = max(0.02, fw * 1.2);
			float gx = 1.0 - smoothstep(0.012, 0.012 + aa, e2.x);
			float gy = 1.0 - smoothstep(0.016, 0.016 + aa, e2.y);
			float fade = 1.0 - smoothstep(0.08, 0.35, fw);
			c *= mix(1.0, mix(0.88, 1.10, hash21(id + floor(seed.xz))), fade);
			c *= 1.0 - 0.55 * max(gx, gy) * fade;
			nn.x += (f.x < cell.x * 0.5 ? -1.0 : 1.0) * gx * 0.7 * fade;
			nn.y += (f.y < cell.y * 0.5 ? -1.0 : 1.0) * gy * 0.7 * fade;
			dirty += (1.0 - smoothstep(0.0, 1.3, lp.y + (mid - 0.5) * 0.9)) * 0.85;   // yerdən sıçrayan palçıq
			ao *= mix(0.55, 1.0, smoothstep(0.0, 0.7, lp.y));
			ao *= 1.0 - 0.45 * smoothstep(3.55, 4.1, lp.y);                      // karniz altı
			dirty += smoothstep(0.6, 0.95, streak) * 0.25;
		} else {
			// haşiyə: üst üzdə toz, altında kölgə
			dirty += (ln.y > 0.7 ? 0.45 : 0.0) + smoothstep(0.55, 0.95, streak) * 0.45;
			ao *= ln.y < -0.7 ? 0.6 : 1.0;
			c *= mix(0.9, 1.04, mid);
		}
		dirty = clamp(dirty * grime, 0.0, 1.0);
		c = mix(c, c * vec3(0.40, 0.37, 0.33), dirty);
		rough = clamp(mix(h.b, 0.95, 0.5), 0.0, 1.0);
	}
	ALBEDO = c * mix(1.0, ao, 0.45);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;

	// normal: üzün toxunan müstəvisində (model -> dünya -> görünüş)
	vec3 tx;
	vec3 ty;
	if (front) {
		tx = vec3(1.0, 0.0, 0.0);
		ty = vec3(0.0, 1.0, 0.0);
	} else if (an.x > 0.7) {
		tx = vec3(0.0, 0.0, 1.0);
		ty = vec3(0.0, 1.0, 0.0);
	} else {
		tx = vec3(1.0, 0.0, 0.0);
		ty = vec3(0.0, 0.0, 1.0);
	}
	vec3 no = normalize(ln + tx * nn.x + ty * nn.y);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(no, 0.0)).xyz);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
