shader_type spatial;
// Nazik əşyalar (balkon barmaqlığı, rels), v1.3.1: pikseldən nazik olanda kadrdan-kadra yanıb-sönürdü (görüntü "ilğım" kimi titrəyirdi).
// Uzaqda bir piksel eninə qədər qalınlaşdırılır, əvəzində rəngi fona qarışır: orta parlaqlıq eyni qalır, titrəmə olmur.
uniform vec3 color : source_color = vec3(0.035, 0.035, 0.04);
uniform vec3 back : source_color = vec3(0.45, 0.42, 0.38);   // arxasındakı səthin orta rəngi
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform float width = 0.022;                                   // əşyanın eni (m)
uniform bool flat_only = false;                                // yalnız yana qalınlaşır (rels)

varying float cov;

void vertex() {
	cov = 1.0;
	if (!IN_SHADOW_PASS) {
		vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float px = 2.0 * length(vp) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);   // bir pikselin dünyadakı ölçüsü
		float want = max(width, px * 1.15);
		cov = width / want;
		vec3 n = NORMAL;
		if (flat_only) {
			n.y = 0.0;
		}
		VERTEX += n * (want - width) * 0.5;
	}
}

void fragment() {
	ALBEDO = mix(back, color, cov);
	ROUGHNESS = mix(0.95, rough, cov * cov);
	METALLIC = metal * cov * cov;
	SPECULAR = 0.5 * cov;
}
