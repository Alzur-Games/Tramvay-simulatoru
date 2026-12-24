extends Node3D
## Tramvay (greybox): 5 ayrı seksiya, hər biri yolun öz nöqtəsini izləyir (rels dönəndə seksiyalar əyilir).
## Hərəkət: advance(ds) ilə yol boyu s məsafəsi artır, apply_pose() seksiyaları yerləşdirir.
## Model +Z-ə baxır (qabaq = +Z).

const PathUtil := preload("res://scripts/path_util.gd")
const SECTION_COUNT := 5
const PITCH := 4.0            # seksiyaların mərkəzləri arası məsafə
const YELLOW := Color("#F2B705")
const GRAPHITE := Color("#2b2e33")
const Gfx := preload("res://scripts/gfx.gd")
const ROOF_COLOR := Color("#3a3b3e")   # dam: isti qrafit (əvvəl mavimtıl/bənövşəyi idi)
const SIGN_ENERGY := 1.0      # lövhənin emissive enerjisi (3.0 idi: bloom yazını solğun göstərirdi)

## 7.D.5 (d): tranvay.png paftasına görə real model: 3 gövdə hissəsi (ön, orta, arxa) + 2 oynaq, cəmi 30 m.
## Mərkəzlər qabaq ucundan geriyə (m), hissə uzunluqları oynağın yarısı daxil. Real GLB-lər yoxdursa köhnə 5 seksiyalı model qalır.
const REAL_KINDS := ["head", "mid", "tail"]
const REAL_CENTERS := [5.075, 15.325, 25.25]
const REAL_LENGTHS := [10.15, 10.35, 9.5]
const ROOF_COLOR_REAL := Color("#85898e")   # paftada dam açıq boz
## Real model: oynaqda körük (iki hissənin orta bucaqı ilə dönür, döngənin xarici tərəfində açılan pazı örtür)
const JOINT_SIZE := Vector3(2.5, 2.62, 1.1)
const JOINT_Y := 1.66
const JOINT_COLOR := Color("#2c2e31")

var _real := false
var _paint := {}               # boya materialları (seksiyalar paylaşır)
var _n := SECTION_COUNT
var _off: Array = []          # hər seksiyanın mərkəzinin qabaq ucundan məsafəsi
var route := PackedVector2Array()
var length := 0.0
var s := 0.0                  # qabaq ucun yol boyu məsafəsi
var _secs: Array[Node3D] = []
var _joints: Array[Node3D] = []   # real model: hissələr arası körüklər


const MODEL_DIR := "res://assets/models/"

# ---------- Hərəkət fizikası (v1.3.0) ----------
const TRAM_LAYER := 8            # ragdoll sümükləri bu qatla toqquşur (person.gd)
const WHEEL_R := 0.30
const RAIL_TOP := 0.16
var speed := 0.0                 # cari sürət (m/s)
var _acc := 0.0                  # hamarlanmış təcil: əyləcdə burun aşağı enir
var _lean := 0.0                 # hamarlanmış yan təcil: döngədə gövdə çölə əyilir
var _wheels: Array[Node3D] = []
var _sparks: Array[CPUParticles3D] = []


func _ready() -> void:
	_real = true
	for kind in REAL_KINDS:
		if not ResourceLoader.exists(MODEL_DIR + "tram_real_%s.glb" % kind):
			_real = false
	if _real:
		_n = REAL_KINDS.size()
		for c in REAL_CENTERS:
			_off.append(c)
	else:
		_n = SECTION_COUNT
		for k in SECTION_COUNT:
			_off.append(2.0 + PITCH * k)
	for k in _n:
		var sec := Node3D.new()
		add_child(sec)
		_secs.append(sec)
		if not _build_model(sec, k):
			_build_section(sec, k)   # model yoxdursa greybox
	if _real:
		_build_joints()
		_build_bogies()
		_build_bodies()
		_build_sparks()
	_add_night_lights()


## Təkər arabaları: hər seksiyada 2 araba, 4 ox (ətəyin altından görünür, sürətlə fırlanır).
func _build_bogies() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#6d7176")
	steel.metallic = 0.8
	steel.roughness = 0.4
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#17181a")
	dark.roughness = 0.8
	var wm := CylinderMesh.new()
	wm.top_radius = WHEEL_R
	wm.bottom_radius = WHEEL_R
	wm.height = 0.12
	wm.radial_segments = 20
	wm.rings = 1
	var am := BoxMesh.new()
	am.size = Vector3(1.3, 0.1, 0.1)
	var fm := BoxMesh.new()
	fm.size = Vector3(1.9, 0.16, 2.3)
	for k in _n:
		for e in [-1.0, 1.0]:
			var z0: float = e * (float(REAL_LENGTHS[k]) * 0.5 - 2.3)
			var frame := MeshInstance3D.new()
			frame.mesh = fm
			frame.material_override = dark
			frame.position = Vector3(0.0, RAIL_TOP + 0.36, z0)
			_secs[k].add_child(frame)
			for a in [-0.85, 0.85]:
				var axle := Node3D.new()
				axle.position = Vector3(0.0, RAIL_TOP + WHEEL_R, z0 + a)
				_secs[k].add_child(axle)
				_wheels.append(axle)
				var bar := MeshInstance3D.new()
				bar.mesh = am
				bar.material_override = dark
				axle.add_child(bar)
				for side in [-1.0, 1.0]:
					var w := MeshInstance3D.new()
					w.mesh = wm
					w.material_override = steel
					w.position.x = side * 0.72
					w.rotation_degrees.z = 90.0
					axle.add_child(w)


## Hər seksiyanın hərəkətli gövdəsi: ragdoll tramvayın içindən keçmir, qabağı ilə itələnir.
func _build_bodies() -> void:
	for k in _n:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = TRAM_LAYER
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.6, 2.9, float(REAL_LENGTHS[k]) - 0.3)
		cs.shape = bx
		cs.position = Vector3(0.0, 1.85, -0.15 if k == 0 else 0.0)
		b.add_child(cs)
		_secs[k].add_child(b)


## Təcili əyləcdə təkərlərin altından çıxan qığılcım (toqquşmadan sonra, dayanana qədər).
func _build_sparks() -> void:
	var pm := BoxMesh.new()
	pm.size = Vector3(0.012, 0.012, 0.16)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.75, 0.35)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.15)
	m.emission_energy_multiplier = 8.0
	pm.material = m
	for k in [0, 1]:
		for side in [-1.0, 1.0]:
			var c := CPUParticles3D.new()
			c.mesh = pm
			c.amount = 36
			c.lifetime = 0.45
			c.emitting = false
			c.local_coords = false
			c.particle_flag_align_y = false
			c.direction = Vector3(side * 0.5, 0.35, -1.0)
			c.spread = 16.0
			c.initial_velocity_min = 3.0
			c.initial_velocity_max = 7.5
			c.gravity = Vector3(0.0, -9.8, 0.0)
			c.scale_amount_min = 0.5
			c.scale_amount_max = 1.2
			c.position = Vector3(side * 0.76, RAIL_TOP + 0.03, float(REAL_LENGTHS[k]) * 0.5 - 3.2)
			_secs[k].add_child(c)
			_sparks.append(c)


## Real model: hər oynaqda bir körük qutusu (2 ədəd). Hissələrin boz uç zolaqları düz yolda onu gizlədir.
func _build_joints() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = JOINT_COLOR
	m.roughness = 0.85
	var ribs: Array[BoxMesh] = []
	for shrink in [0.0, 0.12]:   # qatlar növbələşir: körük büzməli görünür
		var bm := BoxMesh.new()
		bm.size = Vector3(JOINT_SIZE.x - shrink, JOINT_SIZE.y - shrink * 0.5, JOINT_SIZE.z / 9.0)
		ribs.append(bm)
	for j in _n - 1:
		var root := Node3D.new()
		for q in 9:
			var mi := MeshInstance3D.new()
			mi.mesh = ribs[q % 2]
			mi.material_override = m
			mi.position.z = (q - 4) * JOINT_SIZE.z / 9.0
			root.add_child(mi)
		add_child(root)
		_joints.append(root)


## 7.D.4 (yalnız gecə əhvalda): baş seksiyada qabaq fara (SpotLight3D), hər seksiyada salon işığı (emissive zəif zolaq + OmniLight3D).
## HIGH: fara kölgə atr, salon OmniLight3D 5 seksiyada; LOW: fara kölgəsiz, salon OmniLight3D yalnız 0/2/4 seksiyalarda (emissive hamsinda qalır).
func _add_night_lights() -> void:
	var gs = get_node("/root/GameSettings")
	if int(gs.mood) != 2:
		return
	var high: bool = gs.is_high()
	var spot := SpotLight3D.new()
	spot.name = "Headlight"
	spot.position = Vector3(0.0, 0.85, 5.2) if _real else Vector3(0.0, 1.05, 2.3)
	spot.basis = Basis.looking_at(Vector3(0.0, -0.1, 1.0).normalized(), Vector3.UP)
	spot.light_color = Color(1.0, 0.93, 0.78)
	spot.light_energy = 6.5   # 7.D.4c: 9.0 -> 6.5
	spot.spot_range = 55.0
	spot.spot_angle = 34.0
	spot.spot_attenuation = 0.8
	spot.shadow_enabled = high and not gs.is_compat()
	_secs[0].add_child(spot)
	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color(1.0, 0.92, 0.7)
	strip_mat.emission_enabled = true
	strip_mat.emission = Color(1.0, 0.88, 0.62)
	strip_mat.emission_energy_multiplier = 1.3   # 7.D.4c: 2.5 -> 1.3 (damda bloom/parıltı azalır)
	for k in _n:
		var strip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 0.04, (REAL_LENGTHS[k] - (4.0 if k == 0 else 1.6)) if _real else 3.0)   # baş seksiyada zolaq lövhədən geridə bitir
		strip.mesh = bm
		strip.position = Vector3(0.0, 2.68 if _real else 2.6, -1.2 if _real and k == 0 else 0.0)
		strip.material_override = strip_mat
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_secs[k].add_child(strip)
		if high or k % 2 == 0:
			var om := OmniLight3D.new()
			om.position = Vector3(0.0, 2.3 if _real else 2.2, 0.0)   # 7.D.4c: 2.45 -> 2.2 (damın altından uzaq)
			om.light_color = Color(1.0, 0.88, 0.66)
			om.light_energy = 0.6   # 7.D.4c: 0.9 -> 0.6
			om.omni_range = 4.4 if _real else 3.4   # 7.D.4c: 4.2 -> 3.4 (real model: uzun hissə)
			om.shadow_enabled = false
			_secs[k].add_child(om)


## Blender-dən export olunmuş .glb seksiyasını qoşur. Tapmasa false qaytarır (greybox istifadə olunur).
## Seksiya növləri: 0 = baş, 1–3 = orta (2-ci pantoqraflı), 4 = quyruq.
func _build_model(sec: Node3D, k: int) -> bool:
	if _real:
		var rps := load(MODEL_DIR + "tram_real_%s.glb" % REAL_KINDS[k]) as PackedScene
		if rps == null:
			return false
		sec.add_child(rps.instantiate())
		_tune_roof(sec)
		_tune_glass(sec)
		if k == 0:   # marşrut lövhəsi (TRAM_head / tram_sign) ön şüşənin üstündədir, yazı onun 3 sm qarşısında
			_dim_sign(sec)
			var rl := Label3D.new()
			rl.text = "28 Bakı"
			rl.font_size = 48
			rl.pixel_size = 0.0045
			rl.modulate = Color("#2a1500")
			rl.outline_size = 0
			rl.position = Vector3(0.0, 2.776, 4.186)
			rl.rotation_degrees.x = -27.6
			sec.add_child(rl)
		return true
	var kind := "mid"
	if k == 0:
		kind = "head"
	elif k == SECTION_COUNT - 1:
		kind = "tail"
	elif k == 2:
		kind = "midpan"
	var path := MODEL_DIR + "tram_%s.glb" % kind
	if not ResourceLoader.exists(path):
		return false
	var ps := load(path) as PackedScene
	if ps == null:
		return false
	sec.add_child(ps.instantiate())
	_tune_roof(sec)
	if k == 0:   # "28 Baku" yazısı baş seksiyanın lövhəsinin üstündə
		_dim_sign(sec)
		var lbl := Label3D.new()
		lbl.text = "28 Bakı"
		lbl.font_size = 48
		lbl.pixel_size = 0.0045
		lbl.modulate = Color("#2a1500")
		lbl.outline_size = 0
		# Lövhə mesh-inin 4 sm qarşısında (normal boyu), yoxsa yazı lövhənin içində gizlənir (depth test)
		lbl.position = Vector3(0, 2.882, 1.083)
		lbl.rotation_degrees.x = -34.2
		sec.add_child(lbl)
	return true


## Bütün mesh-lərdə "roof" materialının rəngini sarı-qrafit palitraya uyğunlaşdırır.
func _tune_roof(sec: Node3D) -> void:
	# v1.2.0: gövdə laklı boya (clearcoat) + toz, dam panel birləşmələri + his (tram_paint.gdshader)
	for n in sec.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null or not (mat.resource_name in ["tram_roof", "tram_body", "tram_skirt"]):
				continue
			if not _paint.has(mat.resource_name):
				var p := {"noise": Gfx.tex("noise.png")}
				match mat.resource_name:
					"tram_roof":
						p.merge({"color": ROOF_COLOR_REAL if _real else ROOF_COLOR, "rough": 0.55, "dirt": 0.75, "roof": true})
					"tram_body":
						p.merge({"color": mat.albedo_color, "rough": 0.38, "coat": 0.8, "dirt": 0.45, "band": Vector2(1.0, 2.24)})
					_:
						p.merge({"color": mat.albedo_color, "rough": 0.6, "dirt": 0.9})
				_paint[mat.resource_name] = Gfx.mat("tram_paint", p)
			mi.set_surface_override_material(i, _paint[mat.resource_name])


## Real model: gecə salon pəncərələri zəif isti işıqla parlayır (emissive), gündüz söndürülür (material GLB-dən paylaşılır, hər iki halda yazılır).
func _tune_glass(sec: Node3D) -> void:
	# v1.2.0: tram_glass.gdshader — salonun içi (oturacaq, dirək, tavan işığı) görünür
	var gs = get_node("/root/GameSettings")
	for n in sec.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat != null and mat.resource_name == "tram_glass":
				if not _paint.has("tram_glass"):
					_paint["tram_glass"] = Gfx.mat("tram_glass", {"lit": [0.0, 0.35, 1.0][int(gs.mood)], "ek": 3.0 if gs.is_compat() else 1.0})
				mi.set_surface_override_material(i, _paint["tram_glass"])


## Baş seksiyanın "tram_sign" materialının emissive enerjisini azaldır (yazı kontrastı üçün).
func _dim_sign(sec: Node3D) -> void:
	var mi := sec.find_child("TRAM_head", true, false) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if mat != null and mat.resource_name == "tram_sign":
			mat.emission_energy_multiplier = SIGN_ENERGY


func set_route(r: PackedVector2Array) -> void:
	route = r
	length = PathUtil.seglen(r)


## Yeni yolla başa qaytarır.
func reset(r: PackedVector2Array) -> void:
	set_route(r)
	s = 0.0
	speed = 0.0
	_acc = 0.0
	_lean = 0.0
	brake_effects(false)
	apply_pose(0.0, false)


func advance(ds: float) -> void:
	s = minf(length, s + ds)


func brake_effects(on: bool) -> void:
	for c in _sparks:
		c.emitting = on


## Gövdənin ətalət hərəkəti: accel m/s² (mənfi = əyləc), dt oyunun miqyaslanmış vaxtı.
func update_dynamics(new_speed: float, dt: float) -> void:
	if dt <= 0.0:
		return
	var a := (new_speed - speed) / dt
	speed = new_speed
	var k := 1.0 - exp(-dt * 7.0)
	_acc = lerpf(_acc, clampf(a, -9.0, 9.0), k)
	# döngənin əyriliyi: 3 m qabaqkı və arxadakı istiqamətin fərqi
	var h0 := PathUtil.pos_at(route, s - 3.0).y
	var h1 := PathUtil.pos_at(route, minf(s + 3.0, length)).y
	_lean = lerpf(_lean, angle_difference(h0, h1) / 6.0 * speed * speed, k)


func at_end() -> bool:
	return s >= length


## Qabaq ucun mövqeyi: Vector3(x, istiqamət_radian, z)
func head() -> Vector3:
	return PathUtil.pos_at(route, s)


func apply_pose(clk: float, moving: bool) -> void:
	for k in _n:
		var sec := _secs[k]
		if _real:
			# Ön və arxa uc relsdə, gövdə vətər boyunca: qonşu hissələr oynaqda eyni nöqtəni paylaşır (döngədə aralıq yaranmır)
			var half: float = float(REAL_LENGTHS[k]) * 0.5
			var fr := PathUtil.pos_at(route, s - float(_off[k]) + half)
			var rr := PathUtil.pos_at(route, s - float(_off[k]) - half)
			sec.position = Vector3((fr.x + rr.x) * 0.5, 0.0, (fr.z + rr.z) * 0.5)
			sec.rotation.y = atan2(fr.x - rr.x, fr.z - rr.z)
		else:
			var p := PathUtil.pos_at(route, s - float(_off[k]))
			sec.position = Vector3(p.x, 0.0, p.z)
			sec.rotation.y = p.y
		# Asma: sürətlə artan yırğalanma, döngədə çölə əyilmə, əyləcdə burnun enməsi (baş seksiyada daha güclü)
		var sw := clampf(speed / 9.0, 0.0, 1.0) if moving or speed > 0.05 else 0.0
		sec.rotation.z = sin(clk * 2.3 + k * 0.9) * deg_to_rad(0.30) * sw + clampf(_lean * 0.012, -0.035, 0.035)
		sec.rotation.x = clampf(-_acc * 0.0016, -0.012, 0.012) * (1.0 if k == 0 else 0.45)
		sec.position.y = absf(sin(clk * 7.1 + k)) * 0.010 * sw
	for w in _wheels:
		w.rotation.x = fmod(s / WHEEL_R, TAU)
	for j in _joints.size():
		var jp := PathUtil.pos_at(route, s - float(_off[j]) - float(REAL_LENGTHS[j]) * 0.5)
		var ya: float = _secs[j].rotation.y
		var jn := _joints[j]
		jn.position = Vector3(jp.x, JOINT_Y, jp.z)
		jn.rotation.y = ya + angle_difference(ya, _secs[j + 1].rotation.y) * 0.5


func _build_section(sec: Node3D, k: int) -> void:
	_box(sec, Vector3(2.5, 0.6, 3.7), Vector3(0, 0.6, 0), GRAPHITE, false, 0.6, 0.3)     # ətək
	_box(sec, Vector3(2.6, 2.0, 3.7), Vector3(0, 1.9, 0), YELLOW, false, 0.35, 0.1)      # gövdə
	_box(sec, Vector3(2.64, 0.8, 3.0), Vector3(0, 2.2, 0), GRAPHITE, false, 0.15, 0.5)   # pəncərə zolağı
	_box(sec, Vector3(2.3, 0.2, 3.5), Vector3(0, 3.0, 0), Color("#8a8f96"), false, 0.6)  # dam
	if k == 0:   # baş seksiya: şüşə, fənərlər, lövhə
		_box(sec, Vector3(2.2, 1.1, 0.06), Vector3(0, 2.2, 1.86), Color("#14181d"), false, 0.1, 0.6)
		_box(sec, Vector3(0.3, 0.18, 0.06), Vector3(-0.9, 1.0, 1.87), Color(1.0, 0.95, 0.8), true)
		_box(sec, Vector3(0.3, 0.18, 0.06), Vector3(0.9, 1.0, 1.87), Color(1.0, 0.95, 0.8), true)
		var lbl := Label3D.new()
		lbl.text = "28 Bakı"
		lbl.font_size = 64
		lbl.pixel_size = 0.006
		lbl.modulate = Color("#ffb020")
		lbl.outline_size = 8
		lbl.position = Vector3(0, 2.85, 1.9)
		sec.add_child(lbl)
	if k == SECTION_COUNT - 1:   # son seksiya: qırmızı fənərlər
		_box(sec, Vector3(0.3, 0.18, 0.06), Vector3(-0.9, 1.0, -1.87), Color(0.9, 0.1, 0.1), true)
		_box(sec, Vector3(0.3, 0.18, 0.06), Vector3(0.9, 1.0, -1.87), Color(0.9, 0.1, 0.1), true)


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, glow: bool = false,
		rough: float = 0.5, metal: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.0
	mi.material_override = m
	parent.add_child(mi)
