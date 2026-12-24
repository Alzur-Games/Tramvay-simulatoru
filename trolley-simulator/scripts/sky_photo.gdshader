shader_type sky;
// Real səma şəkli (Poly Haven "puresky" HDRI, CC0): yalnız yuxarı yarımkürə saxlanılır (4096x1024), üfüqdən aşağı düz rəng.
uniform sampler2D pano : filter_linear, repeat_enable;
uniform float sun_u = 0.5;             // günəşin şəkildəki u-su
uniform float sun_az = 0.0;            // günəş işığının azimutu (atan(x, z))
uniform float energy = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 ground = vec3(0.2, 0.19, 0.18);
uniform vec3 haze = vec3(0.6);         // üfüq dumanı (şəhər dumanı ilə eyni ton)
uniform float haze_k = 0.5;
uniform float sat = 1.0;

void sky() {
	vec3 d = normalize(EYEDIR);
	float az = atan(d.x, d.z);
	float el = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5);
	vec2 uv = vec2(sun_u - (az - sun_az) / TAU, 1.0 - clamp(el, 0.002, 0.998));
	vec3 c = textureLod(pano, uv, 0.0).rgb * tint * energy;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, sat);
	c = mix(c, haze, haze_k * exp(-max(d.y, 0.0) * 9.0));
	c = mix(c, ground, smoothstep(0.0, -0.08, d.y));
	COLOR = c;
}
