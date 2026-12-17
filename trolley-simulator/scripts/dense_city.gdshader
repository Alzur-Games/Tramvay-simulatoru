shader_type spatial;
// 7.D.4 duzelis: gecede six sheher qutulari (MultiMesh). StandardMaterial3D triplanar emissive-in 3 problemi:
// (1) damlar da pencere maskasi ile yanirdi, (2) uzaqda mipmap ortalamasi butun fasadi bir rengde yandirirdi,
// (3) pencere parlaqligi mesafeden asili deyildi. Burada: yalniz yan divarlarda emissive, mesafe ile zeifleyir.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emit_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 26.4;
uniform float emit_energy = 0.85;
uniform float fade_near = 60.0;
uniform float fade_far = 240.0;
uniform float far_factor = 0.12;

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 inst_col;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	inst_col = COLOR;
}

void fragment() {
	bool roof = abs(wnrm.y) > 0.7;
	vec2 uv;
	if (roof) {
		uv = wpos.xz / tile;
	} else if (abs(wnrm.x) > abs(wnrm.z)) {
		uv = vec2(wpos.z, -wpos.y) / tile;
	} else {
		uv = vec2(wpos.x, -wpos.y) / tile;
	}
	vec3 wall = roof ? vec3(0.8) : texture(albedo_tex, uv).rgb;
	ALBEDO = wall * inst_col.rgb;
	ROUGHNESS = 0.9;
	if (!roof) {
		float d = distance(wpos, CAMERA_POSITION_WORLD);
		float f = mix(1.0, far_factor, smoothstep(fade_near, fade_far, d));
		EMISSION = texture(emit_tex, uv).rgb * emit_energy * f;
	}
}
