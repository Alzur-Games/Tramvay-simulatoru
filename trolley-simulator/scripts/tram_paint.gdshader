shader_type spatial;
render_mode cull_disabled;   // GLB-də ön şüşənin aşağı hissəsinin üzü içəri baxır: tək üzlü çəkiləndə tramvayın qabağında dəlik qalırdı
// Tramvay gövdəsi və damı (v1.2.0): laklı boya, panel birləşmələri, toz/his, suyun axdığı zolaqlar. GLB-də UV yoxdur: model koordinatı.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.9, 0.55, 0.0);
uniform float rough = 0.32;
uniform float metal = 0.0;
uniform float coat = 0.0;
uniform float dirt = 0.4;
uniform bool roof = false;
uniform float seam = 1.45;
uniform vec2 band = vec2(-1.0, -1.0);   // yanlarda qara şüşə zolağı (y aralığı): pəncərələr bütöv lent kimi görünür

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec2 p = abs(ln.y) > 0.6 ? lp.zx : (abs(ln.x) > 0.6 ? lp.zy : lp.xy);
	float n1 = texture(noise, p / 6.1).a;
	float n2 = texture(noise, p / 1.7).g;
	float st = texture(noise, roof ? vec2(lp.z / 3.0, lp.x / 9.0) : vec2(p.x / 3.0, p.y / 12.0)).b;
	vec3 c = color;
	float r = rough;
	float d;
	float fw = fwidth(lp.z);
	if (roof) {
		// panel birləşmələri: eninə hər `seam` m
		float s = abs(fract(lp.z / seam) - 0.5) * seam;
		float g = (1.0 - smoothstep(0.008, 0.008 + max(0.012, fw), s)) * step(0.5, ln.y);
		c *= 1.0 - 0.55 * g;
		c *= mix(0.92, 1.06, fract(sin(floor(lp.z / seam + 0.5) * 12.9) * 437.5));
		// ortada pantoqraf hisi, kənarda axma zolaqları
		d = (0.35 + 0.65 * (1.0 - smoothstep(0.15, 0.95, abs(lp.x)))) * mix(0.18, 0.55, n1) + smoothstep(0.55, 0.95, st) * 0.55;
	} else {
		d = (1.0 - smoothstep(0.35, 1.5, lp.y + (n1 - 0.5) * 0.7)) * 0.9 + smoothstep(0.7, 1.0, st) * 0.25;
	}
	float bl = 0.0;
	if (!roof && band.y > 0.0) {
		float fy = fwidth(lp.y);
		bl = smoothstep(band.x - fy, band.x + fy, lp.y) * (1.0 - smoothstep(band.y - fy, band.y + fy, lp.y)) * step(0.75, abs(ln.x));
		// zolağın altında nazik ağ xətt, gövdə panellərinin birləşmələri
		float wl = (1.0 - smoothstep(0.018, 0.018 + fy, abs(lp.y - band.x + 0.075))) * step(0.75, abs(ln.x));
		float sm = abs(fract(lp.z / 1.62) - 0.5) * 1.62;
		float pg = (1.0 - smoothstep(0.004, 0.004 + max(fw, 0.006), sm)) * step(0.75, abs(ln.x)) * (1.0 - bl);
		c = mix(c, vec3(0.86, 0.85, 0.80), wl);
		c *= 1.0 - 0.45 * pg;
		c = mix(c, vec3(0.012, 0.014, 0.017), bl);
		r = mix(r, 0.07, bl);
		d *= 1.0 - 0.8 * bl;
	}
	d = clamp(d * dirt, 0.0, 1.0);
	ALBEDO = mix(c, mix(c * 0.35, vec3(0.13, 0.115, 0.095), 0.5), d) * mix(0.96, 1.03, n2);
	ROUGHNESS = clamp(mix(r, 0.9, d) + (n2 - 0.5) * 0.08, 0.05, 1.0);
	METALLIC = metal * (1.0 - d);
	SPECULAR = 0.5;
	CLEARCOAT = coat * (1.0 - d) * (1.0 - bl);
	CLEARCOAT_ROUGHNESS = 0.06;
}
