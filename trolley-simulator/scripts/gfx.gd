extends RefCounted
## Qrafika köməkçisi (v1.2.0): real teksturalı materiallar (assets/textures, Poly Haven CC0) və kənar hamarlaşdırma / kölgə ayarları.
## Bütün versiyalar (Standart və Yüngül) eyni shader-lərdən istifadə edir; fərq yalnız işıqlandırma effektlərindədir (game.gd).

const TEX := "res://assets/textures/"

## Yol nə qədər yaşdır: gündüz demək olar quru, gün batımı yağışdan sonra, gecə yaş (lampa əksləri)
const WET := {0: 0.12, 1: 0.72, 2: 0.80}
const PUDDLE := {0: 0.12, 1: 0.62, 2: 0.52}


static func tex(n: String) -> Texture2D:
	return load(TEX + n) as Texture2D


static func mat(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _leaf_compat() if (shader == "leaf" and GameSettings.is_compat()) else load("res://scripts/" + shader + ".gdshader") as Shader
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## OpenGL-də alpha_to_coverage işləmir: yarpaq kənarı pilləli qalır və kamera hərəkət edəndə titrəyir.
## Ona görə Yüngül versiyada kənar 1 pikselə qədər alfa ilə qarışdırılır (bütöv hissə əvvəlcədən dərinliyə yazılır).
static var _leaf_c: Shader = null
static func _leaf_compat() -> Shader:
	if _leaf_c == null:
		var c: String = (load("res://scripts/leaf.gdshader") as Shader).code
		c = c.replace("cull_disabled, alpha_to_coverage", "cull_disabled, depth_prepass_alpha")
		var i := c.find("	ALPHA = t.a;")
		c = c.substr(0, i) + "	ALPHA = clamp((t.a - cutoff) / max(fwidth(t.a), 0.02) + 0.5, 0.0, 1.0);\n}\n"
		_leaf_c = Shader.new()
		_leaf_c.code = c
	return _leaf_c


## kind: "road" yol daşı, "sidewalk" səki plitəsi, "curb" bordyur, "gravel" ballast
static func street(kind: String, mood: int) -> ShaderMaterial:
	var wet: float = WET[mood]
	var pud: float = PUDDLE[mood]
	var p := {"noise": tex("noise.png")}
	match kind:
		"road":
			p.merge({"alb": tex("road_alb.jpg"), "nrh": tex("road_nrh.png"), "tile": 3.6, "tint": Vector3(1.75, 1.78, 1.85),
				"desat": 0.25, "normal_k": 1.5, "wetness": wet, "puddle_amount": pud,
				"dirt_x": 7.8, "dirt_w": 1.1, "dirt_k": 0.55, "dirt2_x": 1.75, "dirt2_w": 0.7})
		"sidewalk":
			p.merge({"alb": tex("sidewalk_alb.jpg"), "nrh": tex("sidewalk_nrh.png"), "tile": 4.2, "tint": Vector3(1.75, 1.85, 2.05),
				"desat": 0.62, "normal_k": 1.3, "wetness": wet * 0.7, "puddle_amount": pud * 0.45,
				"dirt_x": 14.0, "dirt_w": 0.9, "dirt_k": 0.6, "dirt2_x": 8.1, "dirt2_w": 0.35})
		"curb":
			p.merge({"alb": tex("plaster_alb.jpg"), "nrh": tex("plaster_nrh.png"), "tile": 1.7, "tint": Vector3(0.95, 0.98, 0.98),
				"desat": 0.6, "normal_k": 1.6, "wetness": wet * 0.8, "puddle_amount": 0.0, "dirt_x": 7.8, "dirt_w": 0.10, "dirt_k": 0.35})
		"gravel":
			p.merge({"alb": tex("gravel_alb.jpg"), "nrh": tex("gravel_nrh.png"), "tile": 1.5, "tint": Vector3(0.30, 0.285, 0.275),
				"desat": 0.35, "normal_k": 2.0, "wetness": wet * 0.2, "puddle_amount": 0.0})
	return mat("street", p)


## Kənar hamarlaşdırma və kölgə keyfiyyəti.
## v1.3.1: Standart versiyada TAA (kadrları zamanla birləşdirir): pikseldən nazik məhəccər, çərçivə, yarpaq kamera hərəkətində
## titrəmir. MSAA 2x titrəməni azaltmırdı (1.88 → TAA ilə 1.19), FPS isə eynidir. OpenGL-də TAA yoxdur, orada MSAA 4x.
static func apply_viewport(vp: Viewport, high: bool, compat: bool) -> void:
	vp.use_taa = not compat
	vp.msaa_3d = Viewport.MSAA_4X if compat else Viewport.MSAA_DISABLED
	# HIGH-da SMAA: başqa əşyanın arxasından yeni açılan kənarlar (TAA-nın hələ tarixçəsi yoxdur) pilləli qalmasın
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if (high and not compat) else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_debanding = true
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_16X if high else Viewport.ANISOTROPY_8X
	vp.positional_shadow_atlas_size = 4096 if high else 2048
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	RenderingServer.gi_set_use_half_resolution(true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if high and not compat else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
