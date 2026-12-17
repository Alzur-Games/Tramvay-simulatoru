shader_type spatial;
// 2026-12-17: gecə ön cərgə binaların pəncərə şüşəsi (bld_glass). Əvvəl dünya koordinatlı triplanar maska idi: maska real
// pəncərələrlə üst-üstə düşmürdü, pəncərənin yarısı yanır, işıqlı ləkə qonşu çərçivəyə keçirdi (təbii görünmürdü).
// İndi hər pəncərə modelin öz koordinatında xanadır (bay 3.3 m, mərtəbə 3.5 m; GLB-də bütün pəncərələr bu torda xananın
// içindədir) və bütöv yanır ya da sönükdür. Seçim binanın dünya mövqeyi + xana ilə hash: hər binada fərqli naxış.

uniform vec3 albedo : source_color = vec3(0.05, 0.09, 0.13);
uniform float roughness = 0.12;
uniform float metallic = 0.3;
uniform float lit_chance = 0.30;
uniform float emit_energy = 0.75;
uniform float ground_chance = 0.18;   // birinci mərtəbə (böyük vitrinlər): az və zəif yanır, işıq qutusu kimi görünməsin
uniform float bay = 3.3;
uniform float floor_h = 3.5;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	vec2 cell = floor(vec2(lpos.x / bay, lpos.y / floor_h));
	vec3 seed = vec3(cell, 0.0) + floor(NODE_POSITION_WORLD * 0.5);
	bool ground = cell.y < 0.5;
	if (hash13(seed + vec3(0.0, 0.0, 7.0)) < (ground ? ground_chance : lit_chance)) {
		float t = hash13(seed + vec3(3.0, 1.0, 0.0));
		// əsasən isti közərmə lampa tonları, ~15 % soyuq (LED / televizor)
		vec3 col = t < 0.15 ? vec3(0.80, 0.88, 1.0) : mix(vec3(1.0, 0.70, 0.40), vec3(1.0, 0.86, 0.66), (t - 0.15) / 0.85);
		float b = mix(0.55, 1.0, hash13(seed + vec3(5.0, 2.0, 9.0)));
		// tavan işığı: pəncərənin yuxarısı bir az parlaq
		float fy = fract(lpos.y / floor_h);
		// otaq dərinliyi: şüşənin kənarları (pərdə, divar) bir az tünd, mərkəz parlaq (şüşə bayın ~0.27..0.73 hissəsidir)
		float ex = abs(fract(lpos.x / bay) - 0.5);
		float edge = 1.0 - 0.45 * smoothstep(0.08, 0.22, ex);
		EMISSION = col * emit_energy * b * edge * (ground ? 0.6 : 1.0) * (0.8 + 0.2 * smoothstep(0.3, 0.75, fy));
	}
}
