shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Ağac yarpaqları (v1.2.0): kartlar ayrı-ayrı deyil, bütöv çətir kimi işıqlanır (normal çətrin mərkəzindən), işıq yarpaqdan keçir,
// hər budaq və hər ağac azca fərqli ton alır, içəri/aşağı hissə tündləşir, yüngül külək.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 center = vec3(0.0, 5.0, 0.0);   // çətrin mərkəzi (model koordinatı)
uniform vec3 radius = vec3(4.0, 3.2, 4.0);
uniform vec3 tint = vec3(1.0);
uniform float cutoff = 0.42;

varying vec3 lp;
varying vec3 cn;
varying float tone;

void vertex() {
	lp = VERTEX;
	cn = normalize((VERTEX - center) / radius + vec3(0.0, 0.25, 0.0));
	vec3 wo = MODEL_MATRIX[3].xyz;
	tone = fract(sin(dot(wo.xz, vec2(12.98, 78.23))) * 437.5);
	float k = clamp((VERTEX.y - 1.5) / 6.0, 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.3 + wo.z + VERTEX.y * 0.9 + VERTEX.z) * 0.035 * k;
	VERTEX.z += cos(TIME * 1.1 + wo.x + VERTEX.x) * 0.03 * k;
	NORMAL = normalize(mix(NORMAL, cn, 0.8));
}

void fragment() {
	vec2 uv = UV * 2.0;                        // hər kartda 4 xırda budaq (yarpaqlar real ölçüdə görünsün)
	vec4 t = texture(tex, uv);
	float n = texture(noise, lp.xz * 0.23 + lp.y * 0.11 + tone).a;
	vec3 c = t.rgb * tint;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.78);
	c *= mix(vec3(0.62, 0.72, 0.62), vec3(1.10, 0.95, 0.62), n * 0.7 + tone * 0.3);
	float r = length((lp - center) / radius);
	float ao = mix(0.28, 1.0, smoothstep(0.35, 1.0, r)) * mix(0.6, 1.0, smoothstep(-0.9, 0.5, (lp.y - center.y) / radius.y));
	ALBEDO = c * mix(0.6, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.35 * ao;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(cn, 0.0)).xyz * 0.65 + (FRONT_FACING ? NORMAL : -NORMAL) * 0.35);
	// uzaqda alfa seyrəlməsin (mip), kənar MSAA ilə hamarlanır
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = uv * vec2(textureSize(tex, 0));
}
