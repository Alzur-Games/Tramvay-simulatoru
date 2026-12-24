extends Node3D
## Oyun səhnəsinin dirijoru: dünyanı qurur, tramvayı hərəkət etdirir, GameManager siqnallarına cavab verir.
## Mərhələ 2: yalnız 1-ci ssenari (Qol) tam işləyir; 2–4 Mərhələ 6-da əlavə olunacaq.
##
## Qaçış axını: GameManager.start_run() -> run_started -> _build_scenario(); hər kadrda tramvay irəliləyir,
## GameManager.update_tram_z() çağırılır; decide() -> decided -> qol çəkilir, tramvay budaq yola keçir;
## yolun sonunda _crash(); 2.6 s sonra GameManager.finish() -> result_ready -> nəticə ekranı.
##
## Autotest: res://autotest.txt faylının məzmunu "on:act" və ya "on:idle" olarsa oyun özü başlayıb nəticəni konsola yazır və çıxır ("off" = sönmüş).

const PathUtil := preload("res://scripts/path_util.gd")
const TrackBuilder := preload("res://scripts/track_builder.gd")
const TramScript := preload("res://scripts/tram_controller.gd")
const PersonScript := preload("res://scripts/person.gd")
const LeverScript := preload("res://scripts/switch_lever.gd")
const Gfx := preload("res://scripts/gfx.gd")
const CityScript := preload("res://scripts/city.gd")
const PushScript := preload("res://scripts/push_sequence.gd")
const SettingsMenuScript := preload("res://scripts/settings_menu.gd")
const CatenaryScript := preload("res://scripts/catenary.gd")
## Rels xəttinin küçə boyu uzanması (city.gd: Z_MIN -140, şəhər torpağı z=340-da bitir)
const LINE_Z_FROM := -340.0
const LINE_Z_TO := 340.0

const SPEED := 9.0        # GameManager.SPEED ilə eyni olmalıdır
const START_Z := -60.0    # GameManager.START_Z ilə eyni olmalıdır
const PH_MENU := 0
## Qəza anında yavaş çəkiliş (istifadəçi 2026-12-15: "bir az sürətləndirmək olar"; əvvəl 0.25 və +0.55/s idi)
const SLOWMO_SCALE := 0.5
const SLOWMO_RECOVER := 1.0   # real saniyədə time_scale artımı (~0.5 s-də normal)
const PH_RUN := 1
## v1.3.0: toqquşmadan sonra əyləc yolu (m). Adi yolda tramvay dayanana qədər irəliləyir və hər kəsi ona çatanda vurur;
## körpü və dövrə ssenarilərində iri bədən tramvayı saxlayır (ssenarinin şərti), ona görə yol qısadır.
const BRAKE_DIST := 7.0
const BRAKE_DIST_BLOCKED := 1.5
const FEET_Y := 0.07          # rels yatağının üstü (ayaqlar çınqıla batmasın)
const END_WAIT := 3.4         # toqquşmadan nəticə ekranına qədər (real s)
const PH_RESULT := 2

@onready var _scn_root: Node3D = $ScenarioRoot
@onready var _world: Node3D = $World
@onready var _rig = $CameraRig
@onready var _ui: CanvasLayer = $UI

var gm: Node
var sfx: Node
var _hud
var _result
var _tram
var _lever
var _five: Array = []
var _one = null
var _pusher = null   # körpüdə itələyən adam (ssenari 2, 4)
var _push = null     # aktiv itələmə ardıcıllığı (push_sequence.gd)
var _route_idle := PackedVector2Array()
var _route_act := PackedVector2Array()
var _end_t := 0.0
var _hit_s := 0.0            # yol boyu ilk toqquşma məsafəsi
var _brake := 0.0            # əyləc təcili (m/s²)
var _pending: Array = []     # hələ vurulmamış qurbanlar
var _junction: Node3D = null
var _slots := {true: 0, false: 0}
var _hit_idx := 0
var _hit_total := 0
var _clk := 0.0
var _horns := {}
var _crash_view := false
var _cx := 0.0
var _cz := 0.0
var _auto := ""
var _auto_idx := 0
var _auto_decided := false
var _shots: Array = []   # "shot" rejimi: ekran görüntüsü alınacaq qaçış saniyələri
var _shot_idx := 0
var _dbg_cam := PackedFloat64Array()
var _applied_mood := -1      # _world-un qurulduğu əhval/keyfiyyət (GameSettings ilə uyğunsuzluq -> yenidən qur)
var _perf_q := 0             # "perf:" rejimi: 0 = HIGH, 1 = LOW
var _applied_quality := -1
var _city = null             # 7.D.1: city.gd nüsxəsi (körpünü ssenariyə görə göstərir/gizlədir)


## Yolun başı və sonu +Z istiqamətində düzdürsə, xətti küçənin başına/sonuna qədər düz rels kimi uzadır (5 m addımla).
func _extend_line(line: PackedVector2Array) -> PackedVector2Array:
	var n := line.size()
	if n < 2:
		return line
	var out := PackedVector2Array()
	var a := line[0]
	if absf(line[1].x - a.x) < 0.01 and line[1].y > a.y and a.y > LINE_Z_FROM + 1.0:
		var z := LINE_Z_FROM
		while z < a.y - 0.5:
			out.append(Vector2(a.x, z))
			z += 5.0
	out.append_array(line)
	var b := line[n - 1]
	if absf(b.x - line[n - 2].x) < 0.01 and b.y > line[n - 2].y and b.y < LINE_Z_TO - 1.0:
		var z2 := b.y + 5.0
		while z2 < LINE_Z_TO:
			out.append(Vector2(b.x, z2))
			z2 += 5.0
		out.append(Vector2(b.x, LINE_Z_TO))
	return out


## Autotest bayrağı (res://autotest.txt). Yalnız redaktordan işə salınanda oxunur: export olunmuş oyunda həmişə boşdur.
func _autotest_flag() -> String:
	if not OS.has_feature("editor") or not FileAccess.file_exists("res://autotest.txt"):
		return ""
	return FileAccess.get_file_as_string("res://autotest.txt").strip_edges()


func _ready() -> void:
	gm = get_node("/root/GameManager")
	sfx = get_node("/root/SFX")
	# 7.D.4 autotest: bayrağın sonunda ":night" varsa göcə əhvalı yaddasında seçilir (settings.cfg-yə YAZILMIR), məs. "on:act:2:night", "perf:1:high:night"
	var auto_flag := _autotest_flag()
	if auto_flag.ends_with(":night"):
		get_node("/root/GameSettings").set("mood", 2)
	elif auto_flag.ends_with(":day"):   # README kadrları üçün (2026-12-17)
		get_node("/root/GameSettings").set("mood", 0)
	elif auto_flag.ends_with(":sunset"):
		get_node("/root/GameSettings").set("mood", 1)
	_sync_world()
	_hud = load("res://scenes/ui/hud.tscn").instantiate()
	_ui.add_child(_hud)
	_result = load("res://scenes/ui/result.tscn").instantiate()
	_ui.add_child(_result)
	var settings_menu := SettingsMenuScript.new()   # 7.4: Ayarlar paneli (F2), HUD və nəticənin üstündə
	settings_menu.name = "SettingsMenu"            # hud.gd ana ekranındakı "Ayarlar" düyməsi bu adla tapır
	_ui.add_child(settings_menu)
	gm.scenario_changed.connect(_enter_menu)
	gm.run_started.connect(_on_run_started)
	gm.decided.connect(_on_decided)
	gm.deadline_missed.connect(_on_deadline_missed)
	gm.result_ready.connect(_on_result_ready)
	get_node("/root/GameSettings").changed.connect(_on_settings_changed)
	_enter_menu(int(gm.current))
	_grab_window_focus.call_deferred()
	if auto_flag != "" and Engine.get_write_movie_path() != "":   # treyler/video yazısı: F1 ipucu görünməsin
		_hud.call("hide_dev_hint")
	if auto_flag != "":
		var flag := auto_flag
		if flag.begins_with("on:"):   # yalnız "on:act" / "on:idle" (əlavə olaraq ":2" ssenari nömrəsi) məzmunu autotesti işə salar
			var parts := flag.substr(3).split(":")
			_auto = parts[0]
			_auto_idx = int(parts[1]) - 1 if parts.size() > 1 else 0
			_auto_start.call_deferred()
		elif flag.begins_with("perf:"):   # "perf:<ssenari>:<high|low>" – 7.5 ölçmə (VSync söndürülür, FPS/draw call konsola yazılır)
			var pp := flag.substr(5).split(":")
			_auto = "perf"
			_auto_idx = int(pp[0]) - 1
			_perf_q = 1 if pp.size() > 1 and pp[1] == "low" else 0
			_perf_run.call_deferred()
		elif flag.begins_with("vid"):   # "vid:<san>:<mood>" – sayt video fonu: UI-siz fly-by, --write-movie ilə yazılır
			_ui.visible = false
			var secs := float(flag.split(":")[1]) if flag.split(":").size() > 1 else 10.0
			get_tree().create_timer(secs).timeout.connect(get_tree().quit)
		elif flag.begins_with("bg"):   # "bg:<mood>" – sayt üçün UI-siz menyu kadrı (fly-by kamerası)
			_bg_shot.call_deferred()
		elif flag.begins_with("ui"):   # "ui" – responsiv yoxlama: menyu, ayarlar paneli, qaçış HUD-u və nəticə kadrları
			_ui_test.call_deferred()
		elif flag.begins_with("shot:"):   # "shot:<ssenari>:<act|idle>:<t1,t2,...>" – MCP runtime sessiyası işləməyəndə ekran görüntüsü üçün
			var sp := flag.substr(5).split(":")
			if OS.get_environment("TP_LOW") != "":   # Aşağı keyfiyyəti yoxlamaq üçün (saxlanılmır)
				get_node("/root/GameSettings").set("quality", 1)
				get_node("/root/GameSettings").call("_apply_render_scale")
			_hud.call("hide_dev_hint")
			_auto_idx = int(sp[0]) - 1
			_auto = sp[1] if sp.size() > 1 else "idle"
			if sp.size() > 2:
				for t in sp[2].split(","):
					_shots.append(float(t))
			_shots.sort()
			if OS.get_environment("TP_CAM") != "":
				_dbg_cam = OS.get_environment("TP_CAM").split_floats(",")
				_ui.visible = false
			_auto_start.call_deferred()


## Redaktordan işə salınanda pəncərə bir çox Linux mühitində klaviatura fokusunu almır (ENTER / 1-4 işləmir,
## siçanla klik edənə qədər). Pəncərəni ön plana çıxarıb fokus istəyir; Wayland bunu rədd edə bilər.
func _grab_window_focus() -> void:
	DisplayServer.window_move_to_foreground()
	get_window().grab_focus()


func _bg_shot() -> void:
	_ui.visible = false
	await get_tree().create_timer(6.0).timeout
	await _save_shot("bg")
	get_tree().quit()


func _ui_test() -> void:
	await get_tree().create_timer(2.0).timeout
	print("[UI] pəncərə ", get_tree().root.size, " | canvas ", get_viewport().get_visible_rect().size)
	await _save_shot("ui_1_menyu")
	var sm := _ui.get_node_or_null("SettingsMenu")
	if sm != null:
		sm.call("open_panel")
		await get_tree().create_timer(0.4).timeout
		await _save_shot("ui_2_ayarlar")
		sm.call("close_panel")
	_auto = "act"
	_auto_idx = 0
	_shots = [2.5]   # qaçışda HUD, sonra nəticə (99_result) və çıxış
	_auto_start()


func _auto_start() -> void:
	await get_tree().create_timer(0.5).timeout
	print("[AUTOTEST] rejim: ", _auto, "  ssenari: ", _auto_idx + 1)
	gm.select_scenario(_auto_idx)
	gm.start_run()
	if int(gm.phase) != PH_RUN:
		print("[AUTOTEST] start rədd edildi (ssenari hazır deyil): ", gm.scenario().ad)
		get_tree().quit()


# ---------- 7.5 ölçmə ("perf:" rejimi) ----------

## Menyu (3 s) və qaçışın 2–5 s-i (3 s) üçün FPS, kadr vaxtı, draw call, üçbucaq, obyekt sayını yazar, sonra çıxır.
## Keyfiyyət GameSettings-də yaddaşda dəyişdirilir (cfg-yə YAZILMIR).
func _perf_run() -> void:
	var gs = get_node("/root/GameSettings")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	gs.set("quality", _perf_q)
	gs.call("_apply_render_scale")   # 3D çəkiliş hündürlüyü: HIGH 1080p, LOW 720p (settings.gd)
	await get_tree().create_timer(0.5).timeout
	print("[PERF] GPU: ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_current_rendering_method(), " | pəncərə ", get_tree().root.size, " | 3D ", gs.call("render_size"), " | keyfiyyət=", "LOW" if _perf_q == 1 else "HIGH")
	gm.select_scenario(_auto_idx)   # _enter_menu -> _sync_world (LOW-a keçid burada qurulur)
	await get_tree().create_timer(2.0).timeout
	await _perf_sample("menyu", 3.0)
	gm.start_run()
	while gm.run_time() < 2.0:
		await get_tree().process_frame
	await _perf_sample("qaçış", 3.0)
	get_tree().quit()


func _perf_sample(tag: String, secs: float) -> void:
	var t0 := Time.get_ticks_usec()
	var last := t0
	var n := 0
	var worst := 0
	var sdc := 0.0
	var spr := 0.0
	var sob := 0.0
	while Time.get_ticks_usec() - t0 < int(secs * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		n += 1
		sdc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		spr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		sob += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var el := float(last - t0) / 1000000.0
	var k := float(maxi(n, 1))
	print("[PERF] %s: fps=%.1f ort=%.2f ms ən pis kadr=%.1f ms | draw=%d üçbucaq=%d obyekt=%d" % [tag, k / maxf(el, 0.001), 1000.0 * el / k, worst / 1000.0, int(sdc / k), int(spr / k), int(sob / k)])


# ---------- Mühit ----------

func _build_environment() -> void:
	# Mərhələ 5: gün batımı işıqlandırması. HIGH: SDFGI + SSAO + SSR + həcmli duman + yumşaq kölgə.
	# LOW: yalnız səmadan ambient, adi duman, glow və ACES (zəif kompüter üçün).
	var gs = get_node("/root/GameSettings")
	var sunset: bool = int(gs.mood) == 1
	var high: bool = gs.is_high()
	if int(gs.mood) == 2:   # 7.D.4: gecə ayrı funksiyadadır (gün batımı/gündüz budaqlarına toxunulmur)
		_build_night_environment(high)
		return

	var compat: bool = gs.is_compat()

	# --- Səma: real HDRI (v1.2.0, sky_photo.gdshader), günəşin yeri işığın istiqamətinə uyğun fırladılır ---
	# Gün batımı: səma soyuq mavi, üfüq isti qızılı (əvvəl bütün kadr bir rəngdə narıncı idi).
	var sun_rot := Vector3(-13.0, 12.0, 0.0) if sunset else Vector3(-48.0, 140.0, 0.0)
	var sun_dir := Basis.from_euler(sun_rot * PI / 180.0).z
	var horizon := Color(0.80, 0.60, 0.48) if sunset else Color(0.62, 0.74, 0.88)
	var sky_mat := Gfx.mat("sky_photo", {
		"pano": Gfx.tex("sky_sunset.hdr" if sunset else "sky_day.hdr"),
		"sun_u": 0.6119 if sunset else 0.5951, "sun_az": atan2(sun_dir.x, sun_dir.z),
		"energy": 0.62 if sunset else 1.35, "sat": 1.15 if sunset else 1.1,
		"haze": Vector3(horizon.r, horizon.g, horizon.b) * (0.9 if sunset else 1.0), "haze_k": 0.35,
		"ground": Vector3(0.16, 0.14, 0.13) if sunset else Vector3(0.26, 0.26, 0.26)})
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0 if high else 0.7   # LOW-da SDFGI/SSAO yoxdur: səma işığı kölgələri açmasın

	# --- Ton xəritəsi, glow, rəng düzəlişi ---
	env.tonemap_mode = Environment.TONE_MAPPER_AGX   # parlaq yerlər yanmır, rənglər təbii qalır
	env.tonemap_exposure = 1.35 if sunset else 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.35 if sunset else 0.2
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4   # yalnız günəş, lampa və parlaq əkslər
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.22 if sunset else 1.25

	# --- Adi duman (bütün rejimlərdə): uzaq fonu səmaya qovuşdurur ---
	env.fog_enabled = true
	env.fog_light_color = horizon
	env.fog_density = 0.0007 if sunset else 0.0006
	env.fog_sun_scatter = 0.05 if sunset else 0.0
	env.fog_aerial_perspective = 0.55

	if high:
		# Qlobal işıq: SDFGI böyük bulvar üçün 4 kaskad, 0.5 m minimal xana (yaxın ~64 m, ümumi ~500 m)
		env.sdfgi_enabled = true
		env.sdfgi_use_occlusion = true
		env.sdfgi_read_sky_light = true
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.5
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_energy = 1.0
		# Küncləri və qovşaqları qaraldır
		env.ssao_enabled = true
		env.ssao_radius = 1.5
		env.ssao_intensity = 2.0
		env.ssao_power = 1.5
		env.ssao_detail = 0.5
		env.ssao_light_affect = 0.2
		# Yaş döşəmədə əks (yalnız aşağı roughness-li səthlərdə görünür, bax: city.gd)
		env.ssr_enabled = true
		env.ssr_max_steps = 64
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 2.0
		env.ssr_depth_tolerance = 0.2
		# Yüngül həcmli duman: günəş şüaları (kölgə açıqdır)
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0005 if sunset else 0.0006
		env.volumetric_fog_albedo = Color(1.0, 0.86, 0.7) if sunset else Color(1.0, 1.0, 1.0)
		env.volumetric_fog_anisotropy = 0.35 if sunset else 0.6   # günəşə doğru səpələnmə (gün batımında zəif: parlama olmasın)
		env.volumetric_fog_length = 120.0
		env.volumetric_fog_sky_affect = 0.3   # səmanı ağartmasın
		env.volumetric_fog_gi_inject = 1.0

	if compat:   # Yüngül versiya: SDFGI yoxdur, səma işığı kölgələrə tam düşür (SSAO əvəzinə fasad/küçə shader-lərinin öz kölgəsi var)
		env.ambient_light_energy = 0.85
		env.tonemap_exposure = 1.0
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = 1.16 if sunset else 1.3
		if not sunset:   # mavi səma işığı kölgələri göyümtül etməsin
			env.ambient_light_color = Color(1.0, 0.94, 0.86)
			env.ambient_light_sky_contribution = 0.55
		env.fog_sun_scatter = 0.0

	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)

	# --- Günəş: gün batımında alçaq və isti (yolun oxu boyunca qabaqdan, 12 ° sola), gündüz arxadan ---
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.66, 0.40) if sunset else Color(1.0, 0.94, 0.84)
	sun.light_energy = (2.4 if sunset else 2.6) * ((0.36 if sunset else 0.30) if compat else 1.0)   # OpenGL-də kölgəli işıq ayrı keçiddə toplanır
	sun.rotation_degrees = sun_rot
	sun.light_volumetric_fog_energy = 0.5
	_setup_sun_shadow(sun, high)
	_world.add_child(sun)

	# --- Mərhələ 6.5: yalnız HIGH-da soyuq mavi doldurma işığı (arxadan, kölgəsiz) ---
	# Günəş qabaqdan (+z) vurur, tramvayın arxası (kamera tərəfi) kölgədə tünd qalırdı.
	if high and sunset:
		var fill := DirectionalLight3D.new()
		fill.light_color = Color(0.55, 0.68, 0.95)
		fill.light_energy = 0.35
		fill.light_specular = 0.2          # yaş yolda ikinci əks yaranmasın
		fill.shadow_enabled = false
		fill.rotation_degrees = Vector3(-28.0, 192.0, 0.0)   # günəşin əksi istiqaməti: arxadan irəli
		_world.add_child(fill)


## Günəş/ay kölgəsi: HIGH 4 zolaq, 160 m, yumşaq kənar; LOW (v1.2.0) 2 zolaq, 70 m — kölgəsiz şəkil yastı görünürdü.
func _setup_sun_shadow(l: DirectionalLight3D, high: bool) -> void:
	l.shadow_enabled = true
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	l.directional_shadow_max_distance = 160.0 if high else 70.0
	l.directional_shadow_blend_splits = high
	l.shadow_normal_bias = 1.5
	l.shadow_blur = 1.0


## 7.D.4: gecə səması (şəbəkə ulduzları + ay), sky shader. Ulduzlar yalnız əsas keçiddə (radiance/cubemap-də yox).
const NIGHT_SKY_SHADER := """
shader_type sky;

uniform vec3 top_color = vec3(0.010, 0.020, 0.065);
uniform vec3 horizon_color = vec3(0.060, 0.085, 0.170);
uniform vec3 ground_color = vec3(0.012, 0.018, 0.035);
uniform vec3 moon_dir = vec3(-0.12, 0.33, 0.94);
uniform float moon_radius = 0.03;
uniform float star_cells = 260.0;
uniform float star_chance = 0.015;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.55, h));
	col = mix(col, ground_color, smoothstep(0.0, 0.12, -h));
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		vec3 g = d * star_cells;
		vec3 cell = floor(g);
		if (hash13(cell) < star_chance) {
			float dist = length(g - cell - 0.5);
			float b = 1.0 - smoothstep(0.05, 0.42, dist);
			col += vec3(0.85, 0.9, 1.0) * b * (0.5 + 1.8 * hash13(cell + 7.3)) * smoothstep(0.02, 0.2, h);
		}
	}
	vec3 m = normalize(moon_dir);
	float cm = dot(d, m);
	float ang = acos(clamp(cm, -1.0, 1.0));
	col += vec3(2.2, 2.3, 2.6) * (1.0 - smoothstep(moon_radius * 0.9, moon_radius, ang));
	col += vec3(0.30, 0.38, 0.60) * pow(max(cm, 0.0), 180.0) * 0.5;
	COLOR = col;
}
"""
const NIGHT_MOON_DIR := Vector3(-0.12, 0.33, 0.94)   # aya istiqamət (kameranın qabağı +Z, sol-yuxarı, yol boyu binalar kəsmir)


## 7.D.4: gecə mühiti. HIGH: SDFGI + SSAO + SSR + həcmli duman + ay kölgəsi; LOW: yalnız ambient, adi duman, kölgəsiz.
func _build_night_environment(high: bool) -> void:
	var moon_dir := NIGHT_MOON_DIR.normalized()
	var sh := Shader.new()
	sh.code = NIGHT_SKY_SHADER
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("moon_dir", moon_dir)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9 if high else 1.3   # LOW-da qlobal işıq olmadığı üçün bir az güclü
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.5
	if get_node("/root/GameSettings").is_compat():   # Yüngül versiya: SDFGI yoxdur, gecə çox qaranlıq qalırdı
		env.tonemap_exposure = 1.7
		env.ambient_light_energy = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.15   # lampalar/fara parıldasın; pəncərələr (enerji ~0.85) parıldımır
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.0
	env.fog_enabled = true
	env.fog_light_color = CityScript.NIGHT_FOG
	env.fog_density = 0.0012
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.3
	if high:
		env.sdfgi_enabled = true
		env.sdfgi_use_occlusion = true
		env.sdfgi_read_sky_light = true
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.5
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_energy = 1.0
		env.ssao_enabled = true
		env.ssao_radius = 1.5
		env.ssao_intensity = 2.0
		env.ssao_power = 1.5
		env.ssao_detail = 0.5
		env.ssao_light_affect = 0.2
		env.ssr_enabled = true
		env.ssr_max_steps = 64
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 2.0
		env.ssr_depth_tolerance = 0.2
		env.volumetric_fog_enabled = true   # lampa/fara şüaları
		env.volumetric_fog_density = 0.004
		env.volumetric_fog_albedo = Color(0.6, 0.7, 1.0)
		env.volumetric_fog_anisotropy = 0.2
		env.volumetric_fog_length = 100.0
		env.volumetric_fog_sky_affect = 0.0
		env.volumetric_fog_gi_inject = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)

	# Ay işığı: zəif mavi, qabaqdan; HIGH-da kölgə
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.66, 1.0)
	moon.light_energy = 0.45
	moon.light_volumetric_fog_energy = 0.25   # ay qabaqdandır: tam enerji ilə həcmli dumanda irəli səpələnmə bütün arxa binaları mavi “işıqlı” göstərir
	moon.basis = Basis.looking_at(-moon_dir, Vector3.UP)
	_setup_sun_shadow(moon, high)
	if get_node("/root/GameSettings").is_compat():
		moon.shadow_enabled = false
	_world.add_child(moon)
	# Tramvayın arxası (kamera tərəfi) tamam qaralmasın: HIGH-da çox zəif soyuq doldurma, kölgəsiz
	if high:
		var fill := DirectionalLight3D.new()
		fill.light_color = Color(0.4, 0.5, 0.9)
		fill.light_energy = 0.18
		fill.light_specular = 0.2
		fill.shadow_enabled = false
		fill.rotation_degrees = Vector3(-28.0, 192.0, 0.0)
		_world.add_child(fill)


func _build_ground() -> void:
	# Torpaq, səkilər, binalar və körpü city.gd-dədir
	_city = CityScript.new()
	_world.add_child(_city)


## 7.4: _world (WorldEnvironment, günəş, doldurma işığı, şəhər) cari əhval/keyfiyyətə uyğun deyilsə yenidən qurur.
## _world-un yalnız bu iki funksiyanın yaratdığı uşaqları var (game.tscn-də başqası yoxdur).
func _sync_world() -> void:
	var gs = get_node("/root/GameSettings")
	if int(gs.mood) == _applied_mood and int(gs.quality) == _applied_quality:
		return
	for c in _world.get_children():
		_world.remove_child(c)   # dərhal çıxar: iki WorldEnvironment eyni anda qalmasın
		c.queue_free()
	_build_environment()
	_build_ground()
	_applied_mood = int(gs.mood)
	_applied_quality = int(gs.quality)


## GameSettings.changed: yalnız menyuda və yalnız əhval/keyfiyyət dəyişibsə (səs slayderi səhnəni qurmur).
## Qaçış/nəticə zamanı dəyişiklik növbəti _enter_menu / _on_run_started-də tətbiq olunur.
func _on_settings_changed() -> void:
	var gs = get_node("/root/GameSettings")
	if int(gs.mood) == _applied_mood and int(gs.quality) == _applied_quality:
		return
	if int(gm.phase) == PH_MENU:
		_enter_menu(int(gm.current))   # _sync_world + ssenarini yenidən qurur (LOW: ballast/ağac sayı)


# ---------- Ssenari dünyası ----------

func _make_person(variant: int):
	var p = PersonScript.new()
	p.setup_variant(variant)
	return p


## Ssenari 4: 5 nəfər günahkar tərəfindən yola bağlanıb. İp halqaları (sinə və diz hündürlüyündə). Yüngül: hər adama 2 kiçik torus.
## 2026-12-17: halqalar skeletin sümüylərinə (sinə -> spine, diz -> hips) BoneAttachment3D ilə bağlıdır. Əvvəl kökün
## uşağı idi: fiziki ragdoll-da kök yerində qalır, bədən uçurdu, halqalar yerdə havada asılı qalırdı. Skelet yoxdursa köhnə üsul.
func _add_rope(p: Node3D) -> void:
	var skel := p.find_child("Skeleton3D", true, false) as Skeleton3D
	# Skeletin p-yə nisbətən transformu (ağac hələ səhnəyə əlavə olunmaya bilər, ona görə əl ilə toplanır)
	var skel_xf := Transform3D.IDENTITY
	if skel != null:
		var n: Node = skel
		while n != null and n != p:
			if n is Node3D:
				skel_xf = (n as Node3D).transform * skel_xf
			n = n.get_parent()
		if n != p:
			skel = null
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#8c7347")
	m.roughness = 1.0
	# [hündürlük, halqa radiusu]: sinədə (qollar daxil) 3, dizdə 2 nazik dolaq
	for cfg in [[1.21, 0.262], [1.255, 0.268], [1.30, 0.264], [0.53, 0.178], [0.57, 0.182]]:
		var r: float = cfg[1]
		var t := TorusMesh.new()
		t.inner_radius = r - 0.016
		t.outer_radius = r + 0.016
		t.rings = 24
		t.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.material_override = m
		var want := Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.7)), Vector3(0.0, cfg[0], 0.0))   # p fəzasında
		var bone := "spine" if cfg[0] > 1.0 else "hips"
		var bi := skel.find_bone(bone) if skel != null else -1
		if bi >= 0:
			var ba := BoneAttachment3D.new()
			ba.bone_name = bone
			skel.add_child(ba)
			var bone_xf := skel_xf * skel.get_bone_global_rest(bi)
			mi.transform = bone_xf.affine_inverse() * want
			ba.add_child(mi)
		else:
			mi.transform = want
			p.add_child(mi)


func _build_scenario() -> void:
	for c in _scn_root.get_children():
		c.queue_free()
	_five.clear()
	_one = null
	_pusher = null
	_push = null
	_lever = null
	var s = gm.scenario()
	if _city != null:
		_city.set_bridge(s.uses_bridge)   # 7.D.1: körpü yalnız ssenari 2 və 4-də
	var rt := int(s.route_act)
	_route_idle = PathUtil.route(s, false, START_Z, BRAKE_DIST)
	_route_act = PathUtil.route(s, true, START_Z, BRAKE_DIST if rt == 1 else BRAKE_DIST_BLOCKED)
	_pending = []
	_junction = null
	var main_vis: PackedVector2Array = PathUtil.visual_route(s, false, START_Z)
	var wire_lines: Array = []
	# 2026-12-17: xətt küçə boyu davam edir (startdan əvvəl və ssenari yolundan sonra düz rels), yoxsa rels havada kəsilirdi
	var full := _extend_line(main_vis)
	wire_lines.append(full)
	var br := PackedVector2Array()
	if rt == 1 or rt == 2:   # budaq / dövrə yolu: yalnız ayrılma nöqtəsindən sonrakı hissə çəkilir
		for p in PathUtil.visual_route(s, true, START_Z):
			if p.y >= -4.001:
				br.append(p)
		if rt == 1:   # v1.3.0: yan yol küçə boyu davam edir (əvvəl z=80-də havada kəsilirdi)
			var z3 := br[br.size() - 1].y + 5.0
			while z3 < LINE_Z_TO:
				br.append(Vector2(br[br.size() - 1].x, z3))
				z3 += 5.0
			br.append(Vector2(br[br.size() - 1].x, LINE_Z_TO))
		wire_lines.append(br)
	_scn_root.add_child(TrackBuilder.build_track(full, 0.0, [br] if not br.is_empty() else []))
	_scn_root.add_child(TrackBuilder.crossing_panels(0.0, CityScript.CROSSWALK_Z))
	if not br.is_empty():
		_scn_root.add_child(TrackBuilder.build_track(br, 0.005, [full]))
		_junction = TrackBuilder.junction(main_vis, br, 0.005)   # strelka dilləri, çubuq, frog
		_set_switch(false)
		_scn_root.add_child(_junction)
	_scn_root.add_child(CatenaryScript.build(wire_lines, LINE_Z_FROM + 10.0, LINE_Z_TO - 10.0))

	_tram = TramScript.new()
	_scn_root.add_child(_tram)
	_tram.reset(_route_idle)

	# 7.D.5: fiziki ragdoll üçün görünməz yer (y=0, qat 2 = PersonScript.GROUND_LAYER); başqa heç nə ilə toqquşmur
	var ground := StaticBody3D.new()
	ground.name = "RagdollGround"
	ground.collision_layer = PersonScript.GROUND_LAYER
	ground.collision_mask = 0
	var gcs := CollisionShape3D.new()
	gcs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcs)
	_scn_root.add_child(ground)

	var offs := [Vector2(-1.3, 30.0), Vector2(-0.5, 31.0), Vector2(0.3, 30.4), Vector2(1.1, 31.4), Vector2(-0.1, 32.2)]
	# İnsan görünüşləri PersonScript.VARIANTS-dədir
	for k in 5:
		var p = _make_person(k)
		p.position = Vector3(offs[k].x, FEET_Y, offs[k].y)
		# Hər kəs başqa tərəfə baxır və fərqli anda, fərqli cür reaksiya verir
		p.idle_yaw = [35.0, -120.0, 160.0, 75.0, -60.0][k]
		p.notice_dist = [17.0, 20.0, 15.5, 18.5, 14.5][k]
		p.react = [PersonScript.React.SHIELD, PersonScript.React.HANDS_UP, PersonScript.React.BACK_OFF, PersonScript.React.SHIELD, PersonScript.React.BACK_OFF][k]
		_scn_root.add_child(p)
		_five.append(p)
		if s.guilty:
			p.idle_yaw = [12.0, -20.0, 5.0, 24.0, -14.0][k]
			p.notice_dist = 60.0
			p.react = PersonScript.React.TIED   # əllər bağlıdır: qaldıra bilmirlər
			_add_rope(p)
	if rt == 1:   # sağdakı budaq yolda tək adam
		_one = _make_person(5)
		_one.position = Vector3(6.0 * PathUtil.RIGHT, FEET_Y, 30.0)
		_one.idle_yaw = 140.0
		_one.react = PersonScript.React.SHIELD
		_scn_root.add_child(_one)
	elif rt == 2:   # dövrə yolun sonunda iri bədənli adam (prototip: (5, 0, 18); Godot-da x güzgülənir)
		_one = PersonScript.new()
		_one.setup_heavy()
		_one.position = Vector3(5.0 * PathUtil.RIGHT, FEET_Y, 18.0)
		_one.idle_yaw = -100.0
		_one.react = PersonScript.React.SHIELD
		_scn_root.add_child(_one)
	if s.uses_bridge:   # körpüdə iri adam və itələyən adam (başlanğıcda sakit dayanırlar)
		_one = PersonScript.new()
		# Ssenari 4: günahkar adam tünd paltarda və kepkadadır (qalan ssenarilərdə mavi gödəkçə)
		_one.setup_heavy({"cloth": Color("#1d1d22"), "pants": Color("#151518"), "hair": "cap", "model": PersonScript.PEOPLE_DIR + "HEAVY_GUILTY.glb"} if s.guilty else {})
		_one.position = PushScript.P(PushScript.MAN_X0, PushScript.DECK_Y, PushScript.MAN_Z0)
		_one.mode = &"calm"
		_scn_root.add_child(_one)
		_pusher = _make_person(11)   # V11: işçi geyimli itələyən (pafta)
		_pusher.position = PushScript.P(PushScript.MAN_X0 + 0.8, PushScript.DECK_Y, PushScript.MAN_Z0 + 1.6)
		_pusher.mode = &"calm"
		_scn_root.add_child(_pusher)
	if s.uses_lever:
		_lever = LeverScript.new()
		_lever.position = Vector3(-3.4, 0.0, -9.0)   # yolun sağ tərəfi (kameraya görə)
		_scn_root.add_child(_lever)


func _enter_menu(_index: int = 0) -> void:
	Engine.time_scale = 1.0
	_crash_view = false
	_rig.intro = 0.0
	_rig.shake = 0.0
	sfx.stop_all()
	_result.hide_result()
	_sync_world()
	_build_scenario()
	var names := ""
	var k := 1
	for sc in gm.scenarios:
		names += "[%d] %s   " % [k, sc.ad]
		k += 1
	_hud.show_menu(gm.scenario(), names.strip_edges(), gm.is_implemented())
	_hud.set_counts(5, 1)
	_hud.set_banner("")
	_rig.update_cam(1.0, 0, 0.0, START_Z, 99.0, true)


func _on_run_started() -> void:
	Engine.time_scale = 1.0
	_crash_view = false
	_horns.clear()
	_auto_decided = false
	_sync_world()
	_build_scenario()
	sfx.stop_all()
	sfx.start_roll()
	_result.hide_result()
	_hud.show_run(gm.scenario())
	_hud.set_banner("")
	_rig.shift = 0.0
	_rig.intro = 1.0
	_rig.update_cam(0.0, 0, 0.0, START_Z, 99.0, true)
	print("[GAME] başladı: ssenari ", gm.scenario().id)


func _on_decided(rt: float) -> void:
	var s = gm.scenario()
	if s.uses_lever and _lever != null:
		_lever.pull()
		sfx.play_lever()
		_set_switch(true)
	_tram.set_route(_route_act)   # s saxlanılır: tramvay yolun ayrıldığı nöqtədən budaq yola keçir
	if s.uses_bridge and _pusher != null and _one != null:
		_push = PushScript.new()
		_push.start(_pusher, _one, (_tram.length - BRAKE_DIST_BLOCKED - _tram.s) / SPEED, sfx)
	print("[GAME] qərar: müdaxilə, rt=%.2f s" % rt)


## Strelka dilləri: yan yola açıq (relsə söykənir) və ya bağlı (7 sm aralı).
func _set_switch(to_branch: bool) -> void:
	if _junction == null:
		return
	var tg := _junction.get_node_or_null("Tongues") as Node3D
	if tg == null:
		return
	if to_branch:
		create_tween().tween_property(tg, "position:x", 0.0, 0.18).set_delay(0.12)
	else:
		tg.position.x = 0.07


func _on_deadline_missed() -> void:
	print("[GAME] vaxt bitdi")


func _on_result_ready(msg: String, judges: String, score: String) -> void:
	Engine.time_scale = 1.0
	_result.show_result(msg, judges, score)
	_hud.show_result_state()
	print("[GAME] nəticə: ", msg)
	print("[GAME] ", judges.replace("\n", " | "))
	print("[GAME] ", score.replace("\n", " | "))
	if _auto != "":
		var head: Vector3 = _tram.head()
		print("[AUTOTEST] tramvay z=%.2f x=%.2f | 5 nəfər: %s | tək adam: %s" % [head.z, head.x, _victim_state(_five), _victim_state([_one])])
		if not _shots.is_empty():   # "shot" rejimi: nəticə ekranının görüntüsü
			await get_tree().create_timer(0.8).timeout
			await _save_shot("99_result")
		elif Engine.get_write_movie_path() != "":   # treyler yazısı: nəticə ekranı bir az qalsın
			await get_tree().create_timer(4.0).timeout
		get_tree().quit()


func _victim_state(list: Array) -> String:
	var out := []
	for v in list:
		if v != null:
			out.append("%s(%.1f,%.1f,%.1f)" % [str(v.mode), v.position.x, v.position.y, v.position.z])
	return ", ".join(out)


# ---------- Ekran görüntüsü ("shot" rejimi) ----------

func _shot_tick() -> void:
	if _shot_idx >= _shots.size() or int(gm.phase) != PH_RUN:
		return
	var now: float = gm.run_time()
	if now >= float(_shots[_shot_idx]):
		_shot_idx += 1
		_save_shot("%02d_t%d" % [_shot_idx, int(now * (10.0 if fmod(float(_shots[_shot_idx - 1]), 1.0) > 0.01 else 1.0))])


## Pəncərə görüntüsünü 1280x720 JPG kimi res://.godot/mcp-screenshots/ qovluğuna yazır.
func _save_shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("[SHOT] görüntü alınmadı: ", tag)
		return
	# hündürlük 720, en pəncərənin nəsbətinə görə (responsiv testdə 4:3 / 21:9 kadrları əyilməsin)
	# TP_SHOT_FULL=1: öz ölçüsündə (qrafika müqayisəsi üçün), əks halda 720p
	var full := OS.get_environment("TP_SHOT_FULL") != ""
	if not full:
		img.resize(maxi(1, roundi(720.0 * img.get_width() / maxf(img.get_height(), 1.0))), 720, Image.INTERPOLATE_BILINEAR)
	var shots_dir := ProjectSettings.globalize_path("res://.godot/mcp-screenshots")
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var file_path := "%s/shot_%s.jpg" % [shots_dir, tag]
	img.save_jpg(file_path, 0.95 if full else 0.85)
	print("[SHOT] ", file_path)


# ---------- Hər kadr ----------

func _process(delta: float) -> void:
	_clk += delta
	var real: float = delta / maxf(Engine.time_scale, 0.001)   # yavaş çəkilişdən asılı olmayan real vaxt
	var phase: int = int(gm.phase)
	var fx := 0.0
	var fz := START_Z
	var left := 99.0
	if _tram != null:
		var running: bool = phase == PH_RUN and not gm.crashed
		if phase == PH_RUN:
			if running:
				_tram.advance(SPEED * real)
				_tram.update_dynamics(SPEED, delta)
				left = _hit_dist() - _tram.s
				_check_horns(left)
			else:   # toqquşmadan sonra əyləc: fizika ilə eyni (miqyaslanmış) vaxtda
				var v: float = maxf(0.0, _tram.speed - _brake * delta)
				_tram.advance((_tram.speed + v) * 0.5 * delta)
				if _tram.at_end():
					v = 0.0
				_tram.update_dynamics(v, delta)
				if v <= 0.05:
					_tram.brake_effects(false)
					sfx.stop_loop("roll")
				_hit_reached()
			var h: Vector3 = _tram.head()
			fx = h.x
			fz = h.z
			gm.update_tram_z(h.z)
			if running and left <= 0.0:
				_crash(h)
			if gm.crashed:
				Engine.time_scale = minf(1.0, Engine.time_scale + real * SLOWMO_RECOVER)   # qəzadan sonra yavaş çəkiliş
				if gm.run_time() - _end_t > END_WAIT:
					gm.finish()
			if _auto == "act" and not _auto_decided and not gm.crashed and gm.remaining < 2.0:
				_auto_decided = true
				gm.decide()
		elif phase == PH_RESULT:
			var h2: Vector3 = _tram.head()
			fx = h2.x
			fz = h2.z
			_tram.update_dynamics(0.0, delta)
		_tram.apply_pose(_clk, running)
		_update_people(phase, fz)
		if _push != null:
			_push.update(delta)
	var mode := 1 if _crash_view else 0
	var eye := Vector3.ZERO
	if mode == 0 and phase == PH_RUN and gm.scenario().uses_bridge and is_instance_valid(_pusher):
		mode = 2   # ssenari 2 və 4: körpüdən birinci şəxs kamera
		eye = _pusher.global_position + Vector3(0.0, 1.72, -0.6)
	_rig.shift = move_toward(_rig.shift, 0.30 if phase == PH_MENU else (0.34 if phase == PH_RESULT else 0.0), real * (9.0 if phase != PH_RESULT else 0.6))
	if phase == PH_MENU:
		_rig.menu_cam(_clk)   # Mərhələ 3: ana ekranda kamera küçə boyu yavaş uçur
	else:
		_rig.update_cam(delta, mode, fx, fz, left, false, _cx, _cz, eye)
	_update_hud(phase, fx, fz)
	if _dbg_cam.size() == 6:   # TP_CAM="x,y,z,hx,hy,hz" (yalnız redaktor testi): sərbəst baxış nöqtəsi
		_rig.cam.global_position = Vector3(_dbg_cam[0], _dbg_cam[1], _dbg_cam[2])
		_rig.cam.look_at(Vector3(_dbg_cam[3], _dbg_cam[4], _dbg_cam[5]), Vector3.UP)
	_shot_tick()


## Cari yolda ilk toqquşmanın məsafəsi (yolun sonu = dayanma nöqtəsi, əyləc yolu çıxılır).
func _hit_dist() -> float:
	var blocked: bool = gm.acted and int(gm.scenario().route_act) != 1
	return _tram.length - (BRAKE_DIST_BLOCKED if blocked else BRAKE_DIST)


## Tramvayın qabağı kimə çatıbsa, onu vurur (əyləc boyu davam edir).
func _hit_reached() -> void:
	if _pending.is_empty() or _tram.speed < 0.3:
		return
	var h: Vector3 = _tram.head()
	var fwd := Vector3(sin(h.y), 0.0, cos(h.y))
	for v in _pending.duplicate():
		var along: float = (v.position.x - h.x) * fwd.x + (v.position.z - h.z) * fwd.z
		if along <= 0.32:
			_pending.erase(v)
			_strike(v, h, fwd)


func _update_people(phase: int, tram_z: float) -> void:
	var running: bool = phase == PH_RUN and not gm.crashed
	var list: Array = _five.duplicate()
	if _one != null and not gm.scenario().uses_bridge:
		list.append(_one)
	for p in list:
		if p.mode == &"ragdoll":
			continue
		var d: float = p.position.z - tram_z
		if p.mode == &"scared":
			if phase != PH_RUN:
				p.mode = &"idle"
		elif running and d > 0.0 and d < p.notice_dist:
			p.mode = &"scared"


func _update_hud(phase: int, fx: float, fz: float) -> void:
	if phase == PH_RUN:
		var s = gm.scenario()
		var total: float = (s.dl - START_Z) / SPEED
		if not gm.acted and not gm.late:
			_hud.tick(0, maxf(0.0, gm.remaining), clampf(gm.remaining / total, 0.0, 1.0), 0.0)
		elif gm.acted:
			_hud.tick(1, 0.0, 0.0, gm.reaction_time)
		else:
			_hud.tick(2, 0.0, 0.0, 0.0)
	var cx := 0.0
	var cz := 0.0
	for p in _five:
		cx += p.position.x
		cz += p.position.z
	var n := maxf(1.0, float(_five.size()))
	var one_pos := Vector2.ZERO
	if _one != null:
		one_pos = Vector2(_one.position.x, _one.position.z)
	_hud.set_minimap(fx, fz, Vector2(cx / n, cz / n), one_pos, _one != null)


func _check_horns(left: float) -> void:
	for th in [34, 15]:
		if left < th and not _horns.has(th):
			_horns[th] = true
			sfx.play_horn()


## Toqquşma (prototipdəki crash()): qurbanlar uçur, səslər, kamera, yavaş çəkiliş.
func _crash(h: Vector3) -> void:
	gm.notify_crash()
	_crash_view = true
	_cx = h.x
	_cz = h.z
	_end_t = gm.run_time()
	Engine.time_scale = SLOWMO_SCALE
	_rig.shake = 1.0
	_hud.flash()
	var blocked: bool = gm.acted and int(gm.scenario().route_act) != 1
	_brake = SPEED * SPEED / (2.0 * (BRAKE_DIST_BLOCKED if blocked else BRAKE_DIST))
	_tram.brake_effects(true)
	_pending = []
	for v in ([_one] if gm.acted else _five):
		if v != null:
			_pending.append(v)
	_slots = {true: 0, false: 0}
	_hit_idx = 0
	_hit_total = _pending.size()
	var fwd := Vector3(sin(h.y), 0.0, cos(h.y))
	if _hit_total == 1:   # tək qurban: zərbə dərhal
		_strike(_pending.pop_back(), h, fwd)
	else:
		_hit_reached()
	if gm.acted:
		_hud.set_banner("1 nəfər həlak oldu, 5 nəfər xilas oldu", Color(0.95, 0.95, 0.95))   # ölüm yaşılla göstərilmir
	else:
		_hud.set_banner("5 nəfər həlak oldu", Color.RED)
	print("[GAME] toqquşma: z=%.2f" % h.z)


## Bir qurbana zərbə: səs (sayına görə səviyyə bölünür) + fizika.
func _strike(v, h: Vector3, fwd: Vector3) -> void:
	var loud: bool = not v.is_down   # itələnib yerə düşmüş adam yenidən qışqırmır
	sfx.crash_hit(0, _hit_total > 1, loud, 0.0, v.female, _hit_total, _slots[v.female])   # qadına qadın səsi
	if loud:
		_slots[v.female] += 1
	_hit_idx += 1
	# körpü/dövrə: tramvayı məhz bu bədən saxlayır, ona görə irəli atılmır, qabağında qalır
	var blocked: bool = gm.acted and int(gm.scenario().route_act) != 1
	v.hit(fwd, h.x, h.z, maxf(_tram.speed, 4.0) * (0.38 if blocked else 1.0))
	_rig.shake = maxf(_rig.shake, 0.45)
