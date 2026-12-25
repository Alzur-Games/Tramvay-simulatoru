shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
// Kontakt naqilləri (v1.3.1): enli bir pikseldən azdırsa bir pikselə qalınlaşır və o nisbətdə şəffaflaşır: qırıq-qırıq görünmür, titrəmir.
// UV2.x: naqilin eni (m), NORMAL: en istiqaməti (işarəsi kənarı göstərir).
uniform vec3 color : source_color = vec3(0.17, 0.17, 0.176);
varying float cov;

void vertex() {
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float px = 2.0 * length(vp) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float want = max(UV2.x, px * 1.3);
	cov = UV2.x / want;
	VERTEX += NORMAL * (want - UV2.x) * 0.5;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = color * 0.5;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	ALPHA = cov;
}
