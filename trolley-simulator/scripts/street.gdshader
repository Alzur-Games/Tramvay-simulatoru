shader_type spatial;
// Küçə səthləri (v1.2.0): yol daşı, səki plitəsi, ballast, bordyur. Real teksturalar (Poly Haven, CC0), dünya koordinatlarında (xz).
//  - alb: rəng; nrh: RG = normal (GL), B = roughness, A = hündürlük
//  - noise: təkrarlanan küy (R böyük ləkə, G xırda dən, B şaquli zolaq, A yumşaq ləkə): prosedur fbm-dən ucuzdur
//  - gölməçə (tikişlərdən dolur), yaşlıq, kənarlarda kir (bordyur dibi, divar dibi) — SSAO olmayan Yüngül versiyada da dərinlik verir

uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float tile = 4.0;                    // teksturanın dünya ölçüsü (m)
uniform vec3 tint = vec3(1.0);
uniform float desat = 0.0;
uniform float normal_k = 1.0;
uniform float wetness = 0.5;                 // 0 quru .. 1 yaş
uniform float puddle_amount = 0.3;           // 0..1
uniform float puddle_rough = 0.04;
uniform float dirt_x = -1.0;                 // |x| bu xəttə yaxınlaşdıqca kir/kölgə (m); -1: yoxdur
uniform float dirt_w = 0.8;
uniform float dirt_k = 0.45;
uniform float dirt2_x = -1.0;
uniform float dirt2_w = 0.4;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 w = wpos.xz;
	bool side = abs(wn.y) < 0.5;
	if (side) {
		w = abs(wn.x) > abs(wn.z) ? wpos.zy : wpos.xy;   // bordyurun yan üzü
	}
	vec3 a = texture(alb, w / tile).rgb;
	vec4 h = texture(nrh, w / tile);
	float n1 = texture(noise, wpos.xz / 53.0).r;
	float n2 = texture(noise, wpos.xz / 13.7 + 0.37).a;
	float n3 = texture(noise, wpos.xz / 2.9).g;

	a = mix(a, vec3(dot(a, vec3(0.3, 0.59, 0.11))), desat) * tint;
	a *= mix(0.72, 1.22, n2) * mix(0.90, 1.10, n1);        // böyük ləkələr: təkrar görünmür

	// kənar kiri
	float ax = abs(wpos.x);
	float d1 = dirt_x < 0.0 ? 0.0 : 1.0 - smoothstep(0.0, dirt_w * (0.6 + 0.8 * n2), abs(ax - dirt_x));
	float d2 = dirt2_x < 0.0 ? 0.0 : 1.0 - smoothstep(0.0, dirt2_w * (0.6 + 0.8 * n2), abs(ax - dirt2_x));
	float dirt = max(d1, d2) * dirt_k;
	a *= 1.0 - dirt;

	// gölməçə: alçaq yerlərdən (tikiş) dolur
	float pn = n1 * 0.65 + n2 * 0.35;
	float thr = 1.0 - puddle_amount * 0.55;
	float pm = side ? 0.0 : smoothstep(thr, thr + 0.14, pn + (0.5 - h.a) * 0.06 + dirt * 0.05);
	float damp_ = smoothstep(thr - 0.16, thr, pn) * step(0.01, puddle_amount);     // gölməçə ətrafı nəm
	float wet = clamp(wetness + damp_ * 0.35 + (n3 - 0.5) * 0.25 * wetness, 0.0, 1.0);

	a *= mix(1.0, 0.62, wet);
	a *= mix(1.0, 0.5, pm);
	ALBEDO = a;

	vec3 nt = h.rgb * 2.0 - 1.0;
	float fw = max(length(dFdx(w)), length(dFdy(w)));
	float far_f = smoothstep(0.03, 0.20, fw);                 // uzaqda relyef pikseldən xırdadır
	nt.xy *= normal_k * (1.0 - 0.92 * pm) * (1.0 - 0.9 * far_f);
	if (!side) {
		vec3 nw = normalize(vec3(nt.x, 1.0, -nt.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	float r = h.b * mix(1.0, 0.42, wet) + (n3 - 0.5) * 0.10;
	ROUGHNESS = clamp(mix(r + far_f * 0.12, puddle_rough + far_f * 0.12, pm), 0.02, 1.0);
	SPECULAR = mix(0.4, 0.55, wet);
	AO = mix(1.0, 0.55 + 0.45 * h.a, 0.6) * (1.0 - dirt * 0.5);
	AO_LIGHT_AFFECT = 0.35;
}
