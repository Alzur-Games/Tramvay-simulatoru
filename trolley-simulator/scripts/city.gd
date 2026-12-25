extends Node3D
## Bakı bulvarı mühiti: daş döşəmə, səkilər, bej daş binalar (iki cərgə), piyada körpüsü,
## küçə rekvizitləri (lampa, skamya, zibil qabı, svetofor, "40" nişanı, dayanacaq), ağaclar (MultiMesh),
## uzaq fon (Alov Qüllələri, TV qülləsi) və dəniz.
## Modellər Blender-dən gəlir (assets/models/*.glb); yoxdursa həmin hissə buraxılır.
## Yol x=0-dadır, tramvay +Z-ə gedir. Binalar x=±14 xəttində cərgələnir, fasad yola baxır.
##
## Koordinat qeydi: Blender-də modellərin ön tərəfi -Y idi, glTF-də +Z olur. Sol cərgə (x<0) +90°,
## sağ cərgə (x>0) -90° fırlanır ki, fasadlar yola baxsın. Rekvizitlər üçün də eyni qayda:
## modelin "ön"ü +Z-dir; yaw=-90° -> -X-ə baxır, +90° -> +X-ə, 180° -> -Z-ə (tramvayın gəldiyi tərəfə).

const MODEL_DIR := "res://assets/models/"
const CROSSWALK_Z := -40.0       # 2026-12-17: piyada keçidi (zəbrə) + svetoforlar
const BRIDGE_Z := 16.0           # körpünün z mövqeyi (2 və 4-cü ssenarilərdə tramvay z=12.8-də dayanır)
## Körpünün Y oxunda miqyası: göyərtənin altı 4.445 m idi, tramvay pantoqrafı 4.43 m (1.5 sm boşluq).
## 1.09 ilə alt səviyyə ~4.85 m olur (~0.4 m boşluq). Qaldırmaq yox, miqyas: dayaqlar yerdə qalır.
## Ssenari 2/4 (Mərhələ 6): göyərtə üstü ində ~1.09 x (Blender hündürlüyü); adam bu y-də qoyulmalıdır.
const BRIDGE_SCALE_Y := 1.09
const GAP := Vector2(6.0, 26.0)  # körpü pilləkəni üçün binasız z aralığı
const ROW_X := 14.0              # fasadın x mövqeyi
const DEPTH := 9.0               # bina dərinliyi (Blender modeli ilə eyni)
const Z_MIN := -140.0
const Z_MAX := 190.0
## Variantın enliyi (Blender-də: bays * 3.3)
const LOTS := {"a": 19.8, "b": 13.2, "c": 26.4}
## Körpü pilləkəni zonası: bu z aralığında lampa/ağac qoyulmur
const PROP_ZONE := Vector2(-3.0, 30.0)
## Dayanacaq: sol səkidə (+X), açıq tərəfi yola baxır
const SHELTER_POS := Vector3(11.8, 0.0, -32.0)
const FONT_PATH := "res://assets/fonts/font.ttf"
const PersonScript := preload("res://scripts/person.gd")
const Gfx := preload("res://scripts/gfx.gd")
## Svetofor dövrü (san.): qırmızı -> yaşıl -> sarı
const SIG_RED := 6.0
const SIG_GREEN := 5.0
const SIG_AMBER := 1.5
const WALK_SPEED := 1.3          # piyadanın sürəti (m/s)
## Svetofor linzası: aktiv fazada emissive enerjisi, sönük fazada albedo çarpanı (gündüz işığında seçilsin deyə)
const LENS_ON_ENERGY := 9.0
const LENS_OFF_DIM := 0.25
## 7.D.3: sıx şəhər. Ön binaların ölçülmüş hündürlüyü 17.4 (bld_c) / 20.9 (bld_a) / 24.4 m (bld_b).
const DENSE_X0 := 25.5           # arxa blokların daxili kənarı (ön cərgə x=14..23, 2.5 m boşluq)
const DENSE_Z_END := 340.0       # şəhər torpağı z=350-də bitir
const TOWER_SPOTS := [Vector2(-95.0, 760.0), Vector2(150.0, 920.0)]   # Alov Qüllələri, TV qülləsi
const TOWER_CLEAR := 40.0
## 7.D.4: gecə dumanının/ufqun rəngi (game.gd _build_night_environment fog_light_color ilə eyni)
const NIGHT_FOG := Color(0.055, 0.075, 0.13)
## 7.D.5 (c): real küçə lampası (Poly Haven street_lamp_01, ~30k üçbucaq). Yalnız kameraya yaxın görünür (visibility range),
## uzaqda köhnə sadə prop_lamp qalır. LAMP_LIGHT_Y: real lampanın başının hündürlüyü (köhnə lampada 4.45).
const LAMP_REAL := "lamp_real"
const LAMP_LIGHT_Y := 3.3
const LAMP_LOD_HIGH := 40.0
const LAMP_LOD_LOW := 25.0
const LAMP_FADE := 6.0
const LAMP_FAR_OLD := false   # true: 40/25 m-dən uzaqda köhnə prop_lamp (LOD); false: hər yerdə real lampa (istifadəçi qərarı 2026-12-15)
## 7.D.5 (c): real kondisioner (Poly Haven exterior_aircon_unit, təmiz, ~9.5k üçbucaq). Yalnız HIGH-da, ön cərgə binaların fasadında
## (divar yerli z=4.5, bay sərhədində = iki pəncərə arası, sill hündürlüyündə). Hər nüsxə ayrı node, yalnız yaxından görünür (visibility range);
## kölgəsiz. Model yoxdursa heç nə qoyulmur. Öz RNG-si var: bina düzülüşü dəyişmir.
const AIRCON_REAL := "aircon_real"
const AIRCON_LOD := 45.0
const AIRCON_MAX := 16           # əsas cərgə üçün
const AIRCON_MAX_FILLER := 4     # körpüsüz doldurucu binalar üçün
const AIRCON_Z_RANGE := 110.0    # yalnız |z| <= 110 binalarda
const AIRCON_WALL_Z := 4.5       # bld_a/b/c-də ön divar (yerli koordinat)
const AIRCON_BAY := 3.3
const AIRCON_HEIGHTS := [5.25, 8.75, 12.25]   # nüsxənin altı (pəncərə mərkəzləri 5.8 / 9.3 / 12.8)
## 7.D.5 (c) fasad: Poly Haven modular_urban_apartments_facade (CC0, James Ray Cock) giriş detalı. Yalnız HIGH-da, aşağı mərtəbə (z 0..3, ön divar yerli 4.5):
## bay mərkəzində qapı modulu (facade_door_a/b), yanlarında vitrin (facade_shop). Modul eni 3.0, bay 3.3. Ayrı node, yalnız yaxından görünür.
## Modeldə front müstəvisi y=0, qapı 0.2 irəli çıxır; 0.03 irəli qoyulur (bld divarı ilə z-fighting olmasın). Model yoxdursa heç nə qoyulmur.
const FACADE_DOORS := ["facade_door_a", "facade_door_b"]
const FACADE_SHOP := "facade_shop"
const FACADE_LOD := 45.0
const FACADE_MAX := 20           # qapı sayı: əsas cərgə
const FACADE_MAX_FILLER := 4
const FACADE_SHOP_MAX := 40
const FACADE_SHOP_MAX_FILLER := 8
const FACADE_Z_RANGE := 110.0
const FACADE_OFFSET := 0.03


var _scenes := {}
var _walkers: Array = []         # səkidə gednələr: {n, zmin, zmax, dir}
var _lens_mats := {}             # svetofor linzaları: "red" / "amber" / "green" -> material
var _sig_t := 0.0
var _bridge_root: Node3D = null  # 7.D.1: körpü (yalnız uses_bridge ssenarilərində görünür)
var _filler: Node3D = null       # 7.D.1: körpüsüz ssenarilərdə körpü aralığını dolduran bina/lampa/ağaclar
var _gap_from := {}              # side -> körpü aralığından əvvəl son binanın bitdiyi z (bax: _build_buildings)
var _row_end := {}               # side -> ön bina cərgəsinin bitdiyi z (7.D.3: yolun davamı buradan başlayır)
var _ac_rng := RandomNumberGenerator.new()
var _ac_count := 0
var _ac_filler_count := 0
var _fc_rng := RandomNumberGenerator.new()
var _fc_count := 0
var _fc_filler_count := 0
var _fc_shop_count := 0
var _fc_shop_filler_count := 0


func _ready() -> void:
	_ac_rng.seed = 55
	_fc_rng.seed = 77
	_build_ground()
	_build_sidewalks()
	_build_bridge()
	_build_buildings()
	_build_props()
	_build_people()
	_build_trees()
	_build_skyline()
	_build_far_backdrop()
	_build_filler()
	_build_dense_city()


func _load(model_name: String) -> PackedScene:
	if _scenes.has(model_name):
		return _scenes[model_name]
	var path := MODEL_DIR + model_name + ".glb"
	var ps: PackedScene = null
	if ResourceLoader.exists(path):
		ps = load(path) as PackedScene
	_scenes[model_name] = ps
	return ps


func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


## Modeli verilmiş yerdə yaradır. Model yoxdursa null qaytarır.
func _spawn(model_name: String, pos: Vector3, yaw_deg: float = 0.0, scl: float = 1.0) -> Node3D:
	var ps := _load(model_name)
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	n.scale = Vector3.ONE * scl
	add_child(n)
	return n


## Modelin ilk Mesh resursu (MultiMesh üçün). Müvəqqəti nüsxə silinir, mesh qalır.
func _mesh_of(model_name: String) -> Mesh:
	var ps := _load(model_name)
	if ps == null:
		return null
	var inst := ps.instantiate()
	var found := inst.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = null
	if not found.is_empty():
		m = (found[0] as MeshInstance3D).mesh
	inst.free()
	return m


## Küçə lampasının işığı (fənərlərin emissive-i modeldədir, hər iki keyfiyyətlə görünür).
## Gün batımı/gündüz: yalnız HIGH-da zəif isti işıq (əvvəlki kimi). Gecə (7.D.4): yalnız kameraya yaxın lampalara
## (HIGH z -110..80, LOW z -64..36), kölgə yalnız HIGH-da z -52..36 aralığındakılara (say ölçməylə məhdudlaşdırılır).
func _add_lamp_light(lamp: Node3D, z: float, high: bool) -> void:
	var mood := int(get_node("/root/GameSettings").mood)
	var night: bool = mood == 2
	if mood == 0:   # 2026-12-17: gündüz lampalar sönükdür (real şəhərdə günorta yanmır)
		return
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, float(lamp.get_meta("light_y", 4.45)), 0.0)
	light.light_color = Color(1.0, 0.72, 0.4)
	if night:
		if z < (-110.0 if high else -64.0) or z > (80.0 if high else 36.0):
			light.free()
			return
		light.light_energy = 3.5
		light.omni_range = 18.0
		light.shadow_enabled = high and not get_node("/root/GameSettings").is_compat() and z >= -52.0 and z <= 36.0
	else:
		if not high:
			light.free()
			return
		light.light_energy = 2.0
		light.omni_range = 14.0
	lamp.add_child(light)


## 7.D.5 (c): lampa = kök Node3D + yaxın real model + uzaq sadə model (hər biri öz məsafə aralığında görünür).
## Real model yoxdursa köhnə prop_lamp qaytarılır. Kök node-a OmniLight3D _add_lamp_light ilə əlavə olunur.
var _lamp_bulbs := {}
func _spawn_lamp(pos: Vector3) -> Node3D:
	var real := _load(LAMP_REAL)
	if real == null:
		return _spawn("prop_lamp", pos)
	var high: bool = get_node("/root/GameSettings").is_high()
	var lod := LAMP_LOD_HIGH if high else LAMP_LOD_LOW
	var root := Node3D.new()
	root.position = pos
	root.set_meta("light_y", LAMP_LIGHT_Y)
	add_child(root)
	var near := real.instantiate() as Node3D
	root.add_child(near)
	_light_lamp_bulb(near)
	if LAMP_FAR_OLD:   # 2026-12-15: söndürülüb (keçid zolağında köhnə lampa yenisinin üstündə görünürdü); hər yerdə real lampa
		_set_lod(near, 0.0, lod)
		var far_ps := _load("prop_lamp")
		if far_ps != null:
			var far := far_ps.instantiate() as Node3D
			root.add_child(far)
			_set_lod(far, lod, 0.0)
	return root


## Node-un bütün mesh-lərinə görünmə aralığı: begin..end (0 = sərhəd yoxdur), dither ilə yumşaq keçid.
func _set_lod(n: Node3D, begin: float, end: float) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		mi.visibility_range_begin = begin
		mi.visibility_range_end = end
		if begin > 0.0:
			mi.visibility_range_begin_margin = LAMP_FADE
		if end > 0.0:
			mi.visibility_range_end_margin = LAMP_FADE
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Real lampanın ampul ("_bulb") və şüşə ("_glass") materialları: ampul emissive (gecədə güclü); şüşə idxalda demək olar
## qeyri-şəffaf idi (fənər gecə qara görünürdü), ona görə alfa 0.35 + gecədə isti parıltı. Nüsxə bir dəfə yaranır.
func _light_lamp_bulb(n: Node3D) -> void:
	var mood := int(get_node("/root/GameSettings").mood)
	var night: bool = mood == 2
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			var glass: bool = base.resource_name.ends_with("_glass")
			if not glass and not base.resource_name.ends_with("_bulb"):
				continue
			if not _lamp_bulbs.has(base):
				var m := base.duplicate() as StandardMaterial3D
				if glass:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color.a = 0.35
					m.emission_enabled = night
					m.emission = Color(1.0, 0.68, 0.35)
					m.emission_energy_multiplier = 1.2
				else:
					m.emission_enabled = mood != 0   # gündüz ampul sönükdür
					m.emission = Color(1.0, 0.72, 0.4)
					m.emission_energy_multiplier = 4.0 if night else 1.0
				_lamp_bulbs[base] = m
			mi.set_surface_override_material(i, _lamp_bulbs[base])


## Pəncərələr (window.gdshader, v1.2.0): çərçivə, arxasında saxta otaq, pərdə, səma əksi. Yanan pəncərələrin payı əhvala görə.
## Hər variantın (dam hündürlüyü) materialı bir dəfə yaranır, bütün binalar paylaşır.
var _glass_mats := {}
func _light_windows(bld: Node3D) -> void:
	var mood := int(get_node("/root/GameSettings").mood)
	var ek := 3.5 if get_node("/root/GameSettings").is_compat() else 1.0   # OpenGL-də emissiya xeyli zəif çıxır
	for n in bld.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var top := snappedf(mi.mesh.get_aabb().end.y - 2.7, 0.1)
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null or not base.resource_name.begins_with("bld_glass"):
				continue
			if not _glass_mats.has(top):
				_glass_mats[top] = Gfx.mat("window", {"noise": Gfx.tex("noise.png"), "bay": AIRCON_BAY, "roof_y": top,
					"lit_chance": [0.0, 0.16, 0.36][mood], "ground_chance": [0.10, 0.30, 0.30][mood],
					"lit_energy": [0.5, 1.4, 1.5][mood] * ek, "day": [0.22, 0.07, 0.006][mood] * ek})
			mi.set_surface_override_material(i, _glass_mats[top])


## 7.D.5 (c): binanın fasadına kondisioner (bld çevrilmiş node-dur: yerli +Z yola baxır, nüsxənin də ön tərəfi +Z).
func _add_aircon(bld: Node3D, lot_w: float, z: float, filler: bool) -> void:
	if not get_node("/root/GameSettings").is_high():
		return
	if (_ac_filler_count if filler else _ac_count) >= (AIRCON_MAX_FILLER if filler else AIRCON_MAX):
		return
	if absf(z) > AIRCON_Z_RANGE or _ac_rng.randf() > 0.75:
		return
	var ps := _load(AIRCON_REAL)
	if ps == null:
		return
	var bays := int(round(lot_w / AIRCON_BAY))
	if bays < 2:
		return
	var k := _ac_rng.randi_range(1, bays - 1)
	var h: float = AIRCON_HEIGHTS[_ac_rng.randi() % AIRCON_HEIGHTS.size()]
	var ac := ps.instantiate() as Node3D
	ac.position = Vector3(-lot_w / 2.0 + AIRCON_BAY * float(k), h, AIRCON_WALL_Z)
	bld.add_child(ac)
	_set_lod(ac, 0.0, AIRCON_LOD)
	for c in ac.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if filler:
		_ac_filler_count += 1
	else:
		_ac_count += 1


## 7.D.5 (c) fasad: bay mərkəzində giriş (qapı) + yanındakı bayda vitrin. Öz RNG-si var (_fc_rng): bina düzülüşü dəyişmir.
func _add_facade(bld: Node3D, lot_w: float, z: float, filler: bool) -> void:
	if not get_node("/root/GameSettings").is_high():
		return
	if (_fc_filler_count if filler else _fc_count) >= (FACADE_MAX_FILLER if filler else FACADE_MAX):
		return
	if absf(z) > FACADE_Z_RANGE or _fc_rng.randf() > 0.9:
		return
	var bays := int(round(lot_w / AIRCON_BAY))
	if bays < 2:
		return
	var d := _fc_rng.randi_range(0, bays - 1)
	var door_name: String = FACADE_DOORS[_fc_rng.randi() % FACADE_DOORS.size()]
	var door_ps := _load(door_name)
	if door_ps == null:
		return
	var shop_ps := _load(FACADE_SHOP)
	var slots: Array = [[d, door_ps, true]]
	for nb in [d - 1, d + 1]:
		if nb >= 0 and nb < bays and shop_ps != null and _fc_rng.randf() < 0.8:
			slots.append([nb, shop_ps, false])
	for s in slots:
		var is_door: bool = s[2]
		if not is_door:
			if (_fc_shop_filler_count if filler else _fc_shop_count) >= (FACADE_SHOP_MAX_FILLER if filler else FACADE_SHOP_MAX):
				continue
			if filler:
				_fc_shop_filler_count += 1
			else:
				_fc_shop_count += 1
		var ps: PackedScene = s[1]
		var f := ps.instantiate() as Node3D
		f.position = Vector3(-lot_w / 2.0 + AIRCON_BAY * (float(s[0]) + 0.5), 0.0, AIRCON_WALL_Z + FACADE_OFFSET)
		bld.add_child(f)
		_set_lod(f, 0.0, FACADE_LOD)
		for c in f.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if filler:
		_fc_filler_count += 1
	else:
		_fc_count += 1


## Mərhələ 4 (e): tramvay dayanacağı nişanı. Boz dirək (2.9 m), üstə yaşıl lövhə ağ "T" hərfi ilə, altında ağ
## lövhə "DAYANACAQ" yazısı ilə. Lövhələr hərəkətə perpendikulyardır (iki üzü də yazılıdır: gələn və gedən tərəfə). Hər iki keyfiyyətdə.
const PLATE_X := -0.36   # lövhələr dirəyin yanında (yola tərəf), dirək yazını örtməsin
func _build_stop_sign(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.04
	cm.height = 2.9
	cm.radial_segments = 10
	pole.mesh = cm
	pole.position.y = 1.45
	pole.material_override = _mat(Color(0.42, 0.45, 0.48), 0.5)
	root.add_child(pole)
	# [y mərkəzi, hündürlük, fon rəngi, mətn, şrift ölçüsü, mətn rəngi]
	var plates := [
		[2.55, 0.62, Color(0.05, 0.45, 0.25), "T", 150, Color.WHITE],
		[2.10, 0.22, Color(0.95, 0.95, 0.93), "DAYANACAQ", 44, Color(0.06, 0.25, 0.14)],
	]
	for p in plates:
		var pm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.62, p[1], 0.03)
		pm.mesh = bm
		pm.position = Vector3(PLATE_X, p[0], 0.0)
		pm.material_override = _mat(p[2], 0.5)
		root.add_child(pm)
		for face in [-1.0, 1.0]:   # -1: tramvayın gəldiyi tərəfə (-Z), +1: arxa üz
			var lab := Label3D.new()
			lab.text = p[3]
			lab.font = load(FONT_PATH) as Font
			lab.font_size = p[4]
			lab.pixel_size = 0.0028
			lab.outline_size = 0
			lab.modulate = p[5]
			lab.double_sided = false
			lab.position = Vector3(PLATE_X, p[0], face * 0.017)
			lab.rotation_degrees.y = 180.0 if face < 0.0 else 0.0
			root.add_child(lab)


func _in_zone(z: float, pad: float = 0.0) -> bool:
	return z > PROP_ZONE.x - pad and z < PROP_ZONE.y + pad


func _build_ground() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	g.mesh = pm
	g.material_override = _wet_stone(true)   # yol: daş döşəmə (bax: street.gdshader)
	add_child(g)


## İki səki: bir qədər hündür, açıq rəngli daş zolaq + bordyur.
func _build_sidewalks() -> void:
	for side in [-1.0, 1.0]:
		var sw := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ROW_X - 8.0, 0.16, Z_MAX - Z_MIN)
		sw.mesh = bm
		sw.position = Vector3(side * (8.0 + bm.size.x / 2.0), 0.08, (Z_MAX + Z_MIN) / 2.0)
		sw.material_override = _wet_stone(false)   # səki: yaş daş plita
		add_child(sw)
		var curb := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.3, 0.2, Z_MAX - Z_MIN)
		curb.mesh = cm
		curb.position = Vector3(side * 7.95, 0.1, (Z_MAX + Z_MIN) / 2.0)
		curb.material_override = _curb()
		add_child(curb)


func _build_bridge() -> void:
	var ps := _load("bridge")
	if ps == null:
		return
	var b := ps.instantiate() as Node3D
	b.position = Vector3(0.0, 0.0, BRIDGE_Z)
	b.scale = Vector3(1.0, BRIDGE_SCALE_Y, 1.0)
	add_child(b)
	_bridge_root = b


## Mərhələ 4 (a): fasad rəngləri. GLB-də divar "bld_stone_*", yarım-tünd zolaqlar "bld_dark_*" materialdır; ağ haşiyə (bld_light),
## şüşə, dəmir və dam dəyişmir. Hər bina palitradan bir rəng alır (eyni rəng ard-arda düşmür).
## Material nüsxəsi hər (mənbə material, rəng) cütü üçün bir dəfə yaranır: draw call artımı azdır. Öz RNG-si var: bina düzülüşü dəyişmir.
const FACADE_COLORS := [
	Color(0.84, 0.76, 0.60),   # qum bej (köhnə rəng)
	Color(0.80, 0.56, 0.43),   # açıq terrakota
	Color(0.90, 0.80, 0.52),   # solğun sarı
	Color(0.63, 0.68, 0.74),   # boz-mavi
	Color(0.86, 0.71, 0.65),   # çəhrayı-krem
	Color(0.71, 0.71, 0.60),   # zeytun-boz
	Color(0.91, 0.89, 0.83),   # ağ daş
]
const DARK_FACTOR := 0.72      # bld_dark_* = divar rəngi x bu əmsal (GLB-dəki nisbət)
var _paint_rng := RandomNumberGenerator.new()
var _paint_idx := -1
var _paint_mats := {}
func _paint_building(bld: Node3D) -> void:
	if _paint_idx < 0:
		_paint_rng.seed = 31
		_paint_idx = 0
	_paint_idx = (_paint_idx + 1 + _paint_rng.randi() % (FACADE_COLORS.size() - 1)) % FACADE_COLORS.size()
	var col: Color = FACADE_COLORS[_paint_idx]
	for n in bld.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.mesh.get_aabb()
		var hw := snappedf(box.size.x * 0.5, 3.3 * 0.5)                      # 9.9 / 6.6 / 13.2 (haşiyə 0.2 m qalxır)
		var top := snappedf(box.end.y - 2.7, 0.1)                            # divarın yuxarısı: 18.2 / 21.7 / 14.7
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			var nm := base.resource_name
			var kind := -1
			if nm.begins_with("bld_stone"):
				kind = 0
			elif nm.begins_with("bld_dark"):
				kind = 1
			elif nm.begins_with("bld_light"):
				kind = 2
			elif nm.begins_with("bld_roof"):
				kind = 3
			elif nm.begins_with("bld_iron"):   # balkon barmaqlığı: uzaqda titrəməsin (thin.gdshader)
				var ik := ["iron", _paint_idx]
				if not _paint_mats.has(ik):
					_paint_mats[ik] = Gfx.mat("thin", {"color": base.albedo_color, "back": col.darkened(0.25), "rough": 0.5, "width": 0.02})
				mi.set_surface_override_material(i, _paint_mats[ik])
			if kind < 0:
				continue
			var key := [kind, hw, _paint_idx if kind < 2 else 0]
			if not _paint_mats.has(key):
				var roof := kind == 3
				_paint_mats[key] = Gfx.mat("facade", {
					"alb": Gfx.tex("roof_alb.jpg" if roof else "plaster_alb.jpg"), "nrh": Gfx.tex("roof_nrh.png" if roof else "plaster_nrh.png"),
					"noise": Gfx.tex("noise.png"), "kind": kind, "half_w": hw, "top_y": top,
					"color": Color("#59626d") if roof else (col * DARK_FACTOR if kind == 1 else col),
					"tile": 3.2 if roof else 2.6, "normal_k": 1.0 if roof else 1.6})
			mi.set_surface_override_material(i, _paint_mats[key])


## Binalar: sabit seed ilə təsadüfi variant seçilir, körpü pilləkəni aralığı boş saxlanılır.
func _build_buildings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var names := LOTS.keys()
	for side in [-1.0, 1.0]:
		var z := Z_MIN
		while z < Z_MAX:
			var n: String = names[rng.randi() % names.size()]
			var w: float = LOTS[n]
			if z + w > GAP.x and z < GAP.y:
				_gap_from[side] = z
				z = GAP.y   # körpü aralığını keç
				continue
			var ps := _load("bld_" + n)
			if ps != null:
				var bld := ps.instantiate() as Node3D
				bld.position = Vector3(side * (ROW_X + DEPTH / 2.0), 0.0, z + w / 2.0)
				bld.rotation_degrees.y = 90.0 if side < 0.0 else -90.0
				add_child(bld)
				_paint_building(bld)
				_light_windows(bld)
				_add_aircon(bld, w, z + w / 2.0, false)
				_add_facade(bld, w, z + w / 2.0, false)
				_add_gap(side, z + w + 0.2)
			z += w + 0.4
		_row_end[side] = z


## v1.2.0: iki bina arasındakı 0.4 m yarıq (arxadakı açıq divar işıqlı zolaq kimi görünürdü): tünd divar + yağış borusu.
var _gap_mat: StandardMaterial3D = null
var _pipe_mat: StandardMaterial3D = null
func _add_gap(side: float, z: float) -> void:
	if _gap_mat == null:
		_gap_mat = _mat(Color(0.20, 0.185, 0.17), 0.95)
		_pipe_mat = _mat(Color(0.30, 0.31, 0.32), 0.45)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 14.6, 0.42)
	wall.mesh = bm
	wall.position = Vector3(side * (ROW_X + 0.30), 7.3, z)
	wall.material_override = _gap_mat
	add_child(wall)
	var pipe := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.07
	cm.height = 14.4
	cm.radial_segments = 8
	cm.rings = 1
	pipe.mesh = cm
	pipe.position = Vector3(side * (ROW_X + 0.06), 7.35, z)
	pipe.material_override = _pipe_mat
	add_child(pipe)


## Lampaların z mövqeləri: sol cərgə -112 + 32k, sağ cərgə -96 + 32k; körpü zonası buraxılır.
## zone_only=true: yalnız körpü zonasına düşən (adətən buraxılan) lampalar, _build_filler üçün.
func _lamp_zs(side: float, zone_only: bool = false) -> Array:
	var out: Array = []
	var z0 := -112.0 if side < 0.0 else -96.0
	for k in 10:
		var z := z0 + 32.0 * float(k)
		if z > 180.0 or _in_zone(z, 3.0) != zone_only:
			continue
		out.append(z)
	return out


## Küçə rekvizitləri. Səki x=8..14; lampalar bordyura yaxın (x=±8.9), skamya/qab x≈±9.5.
func _build_props() -> void:
	var high: bool = get_node("/root/GameSettings").is_high()
	# Küçə lampaları (z mövqeləri _lamp_zs-də): sol və sağ cərgə növbələşir
	for side in [-1.0, 1.0]:
		for z in _lamp_zs(side):
			var lamp := _spawn_lamp(Vector3(side * 8.9, 0.0, z))
			if lamp != null:
				_add_lamp_light(lamp, z, high)
	# Skamya + zibil qabı: üzləri yola baxır (+X səki -> yaw -90, -X səki -> yaw +90)
	for item in [[1.0, -60.0], [1.0, 72.0], [-1.0, -84.0], [-1.0, 96.0]]:
		var s: float = item[0]
		var bz: float = item[1]
		# 7.D.5 (c): real skamya (Poly Haven modular_street_seating); yoxdursa köhnə prop_bench
		if _spawn("bench_real", Vector3(s * 9.7, 0.0, bz), -90.0 * s) == null:
			_spawn("prop_bench", Vector3(s * 9.7, 0.0, bz), -90.0 * s)
		# 7.D.5 (c): real zibil qabı (Poly Haven metal_trash_can, təmiz); yoxdursa köhnə prop_bin
		if _spawn("bin_real", Vector3(s * 9.2, 0.0, bz + 1.5)) == null:
			_spawn("prop_bin", Vector3(s * 9.2, 0.0, bz + 1.5))
	# Svetoforlar piyada keçidinin (zəbrə) qarşısında, üzü tramvayın gəldiyi tərəfə (-Z).
	# 2026-12-17: əvvəl körpünün başında (z=2) idi, orada keçid/kəsişmə yox idi (məntiqsiz).
	_build_crosswalk(CROSSWALK_Z)
	for s in [-1.0, 1.0]:
		var sp := Vector3(s * 8.6, 0.0, CROSSWALK_Z - 2.6)
		# 7.D.5 (c): real svetofor (Sketchfab, Badboy17Aiden, CC-BY; 3 linza materialı prop_lens_*); yoxdursa köhnə prop_traffic_light
		var tl := _spawn("signal_real", sp, 180.0)
		if tl == null:
			tl = _spawn("prop_traffic_light", sp, 180.0)
		if tl != null:
			_setup_signal(tl)
	# "40" nişanı hər iki səkidə
	for s in [-1.0, 1.0]:
		_spawn("prop_sign40", Vector3(s * 8.6, 0.0, -46.0), 180.0)
	# Mərhələ 4 (e): tramvay dayanacağı nişanı — dayanacaq örtüyünün yanında, bordyura yaxın
	_build_stop_sign(Vector3(9.0, 0.0, SHELTER_POS.z - 3.5))   # lampa (z=-32) ilə svetofor (z=-42.6) arasında, ağacın altında deyil
	# Dayanacaq + reklam yazısı (Blender şriftində "ə" yoxdur, ona görə Label3D)
	var shelter := _spawn("prop_shelter", SHELTER_POS, -90.0)
	if shelter != null:
		var lab := Label3D.new()
		lab.text = "Bakı –\nDaha yaşıl\nşəhər"
		lab.font = load(FONT_PATH) as Font
		lab.font_size = 48
		lab.pixel_size = 0.004
		lab.outline_size = 0
		lab.modulate = Color.WHITE
		# Reklam qutusunun üzü: lokal (x=+2.085, y=1.30, z=0), normal +X
		lab.position = Vector3(2.085, 1.30, 0.0)
		lab.rotation_degrees.y = 90.0
		shelter.add_child(lab)
		# Reklam panelinin emissive-i Blender-də çox güclüdür (yazı oxunmur): bu nüsxədə azaldılır
		for mi in shelter.find_children("*", "MeshInstance3D", true, false):
			var inst := mi as MeshInstance3D
			if inst.mesh == null:
				continue
			for k in inst.mesh.get_surface_count():
				var base := inst.mesh.surface_get_material(k) as StandardMaterial3D
				if base != null and base.resource_name == "prop_ad_green":
					var ad := base.duplicate() as StandardMaterial3D
					ad.albedo_color = Color(0.08, 0.42, 0.2)
					ad.emission_energy_multiplier = 0.12
					inst.set_surface_override_material(k, ad)


## Ağaclar səkilərdə x=±11: 3 variant, hər variant üçün bir MultiMeshInstance3D. LOW rejimində iki dəfə seyrək.
## 7.D.5 (f): öz realistik ağacımız (tree_real_<v>.glb, yarpaq kartları); yoxdursa köhnə prosedur tree_<v>.
## v1.2.0: "b" (sütun kimi nazik ağac) pis görünürdü, yerinə "c" daha böyük miqyasda; yarpaqlar leaf.gdshader ilə.
const TREE_SCALE_B := 1.35
var _tree_cache := {}
func _tree_mesh(v: String) -> Mesh:
	if v == "b":
		v = "c"
	if _tree_cache.has(v):
		return _tree_cache[v]
	var m := _mesh_of("tree_real_" + v)
	if m == null:
		m = _mesh_of("tree_" + v)
	if m != null:
		m = m.duplicate() as Mesh
		var c := Vector3(-0.25, 5.4, 0.05) if v == "a" else Vector3(-0.25, 3.2, 0.15)
		var rad := Vector3(3.8, 3.2, 3.9) if v == "a" else Vector3(2.7, 1.8, 2.7)
		for i in m.get_surface_count():
			var base := m.surface_get_material(i) as StandardMaterial3D
			if base == null or not base.resource_name.begins_with("tree_leaf") or base.albedo_texture == null:
				continue
			m.surface_set_material(i, Gfx.mat("leaf", {"tex": base.albedo_texture, "noise": Gfx.tex("noise.png"),
				"center": c, "radius": rad, "tint": Vector3(1.15, 1.12, 1.0) * (0.75 if base.resource_name.ends_with("_in") else 1.0)}))
	_tree_cache[v] = m
	return m


func _build_trees() -> void:
	var high: bool = get_node("/root/GameSettings").is_high()
	var meshes: Array = [_tree_mesh("a"), _tree_mesh("b"), _tree_mesh("c")]
	var xforms: Array = [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var step := 16.0 if high else 32.0
	for side in [-1.0, 1.0]:
		var lamps := _lamp_zs(side)
		var z := -124.0 + (0.0 if side < 0.0 else 8.0)
		while z < 184.0:
			var tz := z + rng.randf_range(-1.5, 1.5)
			z += step
			if _in_zone(tz, 4.0):
				continue
			var near_lamp := false
			for lz in lamps:
				if absf(tz - lz) < 5.5:
					near_lamp = true
			if near_lamp:
				continue   # fənər ağac çətirinin içində qalmasın
			if side > 0.0 and absf(tz - SHELTER_POS.z) < 6.0:
				continue   # dayanacağın yanı
			var r := rng.randf()
			var v := 0 if r < 0.4 else (1 if r < 0.75 else 2)
			if meshes[v] == null:
				continue
			var sc := rng.randf_range(0.85, 1.1) if v == 0 else rng.randf_range(0.9, 1.25) * (TREE_SCALE_B if v == 1 else 1.0)
			var rot_basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
			xforms[v].append(Transform3D(rot_basis, Vector3(side * 11.0, 0.0, tz)))
	for v in 3:
		var xs: Array = xforms[v]
		if xs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[v]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
		_add_tree_pits(self, xs)


## Ağacın dibi: metal çərçivəli torpaq kvadratı (əvvəl gövdə birbaşa plitədən çıxırdı).
var _pit_mats: Array = []
func _add_tree_pits(parent: Node3D, xs: Array) -> void:
	if _pit_mats.is_empty():
		var soil := _mat(Color(0.105, 0.08, 0.06), 1.0)
		var iron := _mat(Color(0.10, 0.10, 0.105), 0.6)
		_pit_mats = [[iron, Vector3(1.36, 0.03, 1.36), 0.165], [soil, Vector3(1.2, 0.03, 1.2), 0.172]]
	for cfg in _pit_mats:
		var bm := BoxMesh.new()
		bm.size = cfg[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		mm.instance_count = xs.size()
		for i in xs.size():
			var o: Vector3 = (xs[i] as Transform3D).origin
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(o.x, cfg[2], o.z)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = cfg[0]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


## 7.D.1: körpüsüz ssenarilərdə (1, 3) körpü aralığı (GAP, PROP_ZONE) küçənin qalanı kimi dolur.
## Hamısı _filler-in uşağıdır; set_bridge(false) onu göstərir, set_bridge(true) gizlədir (şəhər yenidən qurulmur).
func _build_filler() -> void:
	_filler = Node3D.new()
	_filler.name = "NoBridgeFiller"
	_filler.visible = false
	add_child(_filler)
	var high: bool = get_node("/root/GameSettings").is_high()
	# Binalar: boş qalan [_gap_from, GAP.y] aralığı sığan variantlarla doldurulur, artıq yer bərabər bölünür
	var rng := RandomNumberGenerator.new()
	rng.seed = 11   # əsas binaların seed-indən (7) fərqli: mövcud düzülüş dəyişmir
	var names := LOTS.keys()
	var min_w: float = LOTS.values().min()
	for side in [-1.0, 1.0]:
		var z0: float = _gap_from.get(side, GAP.x)
		var span := GAP.y - z0
		var picks: Array = []
		var used := 0.0
		var tries := 0
		while tries < 20 and used + min_w + 0.4 <= span:
			tries += 1
			var n: String = names[rng.randi() % names.size()]
			var w: float = LOTS[n]
			if used + w + 0.4 <= span:
				picks.append([n, w])
				used += w + 0.4
		var margin := (span - used) / float(picks.size() + 1)
		var z := z0 + margin
		for p in picks:
			var bw: float = p[1]
			var ps := _load("bld_" + String(p[0]))
			if ps != null:
				var bld := ps.instantiate() as Node3D
				bld.position = Vector3(side * (ROW_X + DEPTH / 2.0), 0.0, z + bw / 2.0)
				bld.rotation_degrees.y = 90.0 if side < 0.0 else -90.0
				_filler.add_child(bld)
				_paint_building(bld)
				_light_windows(bld)
				_add_aircon(bld, bw, z + bw / 2.0, true)
				_add_facade(bld, bw, z + bw / 2.0, true)
			z += bw + 0.4 + margin
	# Lampalar (_build_props-da zonada buraxılanlar), HIGH-da isti işıqla
	for side in [-1.0, 1.0]:
		for lz in _lamp_zs(side, true):
			var lamp := _spawn_lamp(Vector3(side * 8.9, 0.0, lz))
			if lamp == null:
				continue
			lamp.reparent(_filler)
			_add_lamp_light(lamp, lz, high)
	# Ağaclar: _build_trees ilə eyni qayda (səki x=±11), yalnız zonaya düşənlər
	var meshes: Array = [_tree_mesh("a"), _tree_mesh("b"), _tree_mesh("c")]
	var xforms: Array = [[], [], []]
	var trng := RandomNumberGenerator.new()
	trng.seed = 31
	var step := 16.0 if high else 32.0
	for side in [-1.0, 1.0]:
		var lamps: Array = _lamp_zs(side) + _lamp_zs(side, true)
		var tz0 := -124.0 + (0.0 if side < 0.0 else 8.0)
		while tz0 < 184.0:
			var tz := tz0 + trng.randf_range(-1.5, 1.5)
			tz0 += step
			if not _in_zone(tz, 4.0):
				continue
			var near_lamp := false
			for lz in lamps:
				if absf(tz - lz) < 5.5:
					near_lamp = true
			if near_lamp:
				continue
			var r := trng.randf()
			var v := 0 if r < 0.4 else (1 if r < 0.75 else 2)
			if meshes[v] == null:
				continue
			var sc := trng.randf_range(0.85, 1.1) if v == 0 else trng.randf_range(0.9, 1.25) * (TREE_SCALE_B if v == 1 else 1.0)
			var rot_basis := Basis(Vector3.UP, trng.randf() * TAU).scaled(Vector3(sc, sc, sc))
			xforms[v].append(Transform3D(rot_basis, Vector3(side * 11.0, 0.0, tz)))
	for v in 3:
		var xs: Array = xforms[v]
		if xs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[v]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		_filler.add_child(mmi)
		_add_tree_pits(_filler, xs)


## 7.D.1: körpü yalnız uses_bridge ssenarilərdə (2, 4) görünür; digərlərində onun yerini _filler tutur.
func set_bridge(on: bool) -> void:
	if _bridge_root != null:
		_bridge_root.visible = on
	if _filler != null:
		_filler.visible = not on


## 7.D.3: sıx şəhər. Kölgəsiz, gi_mode DISABLED (SDFGI-yə qoşulmur) MultiMesh qutuları, dünya koordinatlı triplanar pəncərə teksturası.
## (1) yolun davamı (ön cərgənin sonundan z=340-a), (2) ön cərgənin arxasında LOW 1 / HIGH 2 cərgə hündür blok,
## (3) uzaq göydələn siluetləri (yanlarda və arxada; Alov Qüllələri/TV qülləsinin ətrafı açıq). Rənglər əhvala görə.
func _build_dense_city() -> void:
	var gs = get_node("/root/GameSettings")
	var high: bool = gs.is_high()
	var sunset: bool = int(gs.mood) == 1
	var night: bool = int(gs.mood) == 2
	var haze := Color(0.80, 0.60, 0.48) if sunset else (NIGHT_FOG if night else Color(0.62, 0.74, 0.88))   # game.gd _build_environment horizon ilə eyni
	var tints: Array = []
	if sunset:
		tints = [Color("#d9c3a3"), Color("#c9b08e"), Color("#bfa88b"), Color("#d8b89a"), Color("#b9a79a"), Color("#c7b6a7"), Color("#8e96a0")]
	elif night:
		tints = [Color("#4a4f5a"), Color("#444a56"), Color("#505560"), Color("#4c4a52"), Color("#3f4652"), Color("#555a64"), Color("#3a414c")]
	else:
		tints = [Color("#d8d4cc"), Color("#c6c2ba"), Color("#b8bec4"), Color("#cfc9bd"), Color("#aab4bc"), Color("#e0dcd2"), Color("#9aa6b0")]
	var root := Node3D.new()
	root.name = "DenseCity"
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# Hər element: [x mərkəz, z mərkəz, x ölçüsü, hündürlük, z ölçüsü, rəng]
	var cont: Array = []
	var rows: Array = []
	var far: Array = []
	# (1) Yolun davamı: səki + ön cərgə tipli binalar (hündürlük 17–25 m)
	var names := LOTS.keys()
	for side in [-1.0, 1.0]:
		var z := float(_row_end.get(side, Z_MAX)) + 0.4
		while z < DENSE_Z_END - 8.0:
			var w: float = LOTS[names[rng.randi() % names.size()]]
			w = minf(w, DENSE_Z_END - z)
			var h := rng.randf_range(17.0, 25.0)
			var bx: float = side * (ROW_X + DEPTH / 2.0)
			cont.append([bx, z + w / 2.0, DEPTH, h, w, _dense_color(rng, tints, Vector2(bx, z).length(), haze)])
			z += w + 0.4
		# v1.3.0: küçə arxaya da davam edir (əvvəl relslər z=-140-da göydələnə dirənirdi)
		var zb := Z_MIN - 0.4
		while zb > -DENSE_Z_END + 8.0:
			var wb: float = LOTS[names[rng.randi() % names.size()]]
			cont.append([side * (ROW_X + DEPTH / 2.0), zb - wb / 2.0, DEPTH, rng.randf_range(17.0, 25.0), wb, _dense_color(rng, tints, Vector2(14.0, zb).length(), haze)])
			zb -= wb + 0.4
		for part in [[ROW_X - 8.0, 0.16, 8.0 + (ROW_X - 8.0) / 2.0, false], [0.3, 0.2, 7.95, true]]:
			var bs := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(part[0], part[1], DENSE_Z_END + Z_MIN)
			bs.mesh = bb
			bs.position = Vector3(side * float(part[2]), float(part[1]) / 2.0, (Z_MIN - DENSE_Z_END) / 2.0)
			bs.material_override = _curb() if part[3] else _wet_stone(false)
			root.add_child(bs)
		var sw := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(ROW_X - 8.0, 0.16, DENSE_Z_END - Z_MAX)
		sw.mesh = sbm
		sw.position = Vector3(side * (8.0 + sbm.size.x / 2.0), 0.08, (Z_MAX + DENSE_Z_END) / 2.0)
		sw.material_override = _wet_stone(false)
		root.add_child(sw)
		var cu := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.3, 0.2, DENSE_Z_END - Z_MAX)
		cu.mesh = cbm
		cu.position = Vector3(side * 7.95, 0.1, (Z_MAX + DENSE_Z_END) / 2.0)
		cu.material_override = _curb()
		root.add_child(cu)
	# (2) Arxa bloklar: cərgə 1 x=25.5..43.5 (26–44 m), cərgə 2 x=46.5..70.5 (34–54 m): dam xətti qat-qat görünür
	var n_rows := 2 if high else 1
	for side in [-1.0, 1.0]:
		var x0 := DENSE_X0
		for r in n_rows:
			var row_depth := 18.0 if r == 0 else 24.0
			var z := Z_MIN + rng.randf_range(0.0, 8.0)
			while z < DENSE_Z_END:
				var w := rng.randf_range(14.0, 26.0)
				var d := rng.randf_range(row_depth - 4.0, row_depth)
				var h := rng.randf_range(26.0, 44.0) if r == 0 else rng.randf_range(34.0, 54.0)
				var bx: float = side * (x0 + d / 2.0)
				rows.append([bx, z + w / 2.0, d, h, w, _dense_color(rng, tints, Vector2(bx, z).length(), haze)])
				z += w + rng.randf_range(2.0, 6.0)
			x0 += row_depth + 3.0
	# (3) Uzaq siluetlər: yanlarda x=±100..320 (z -300..620), arxada z -330..-190; 50–140 m
	var step := 30.0 if high else 60.0
	for side in [-1.0, 1.0]:
		var z := -300.0
		while z < 620.0:
			var fx: float = side * rng.randf_range(100.0, 320.0)
			var fz := z + rng.randf_range(-0.4 * step, 0.4 * step)
			z += step
			_add_far(far, rng, tints, haze, fx, fz)
	var rx := -240.0
	while rx < 240.0:
		if absf(rx) < 45.0:   # küçənin oxunda bina yoxdur: üfüq açıq qalsın
			rx += 60.0 if high else 120.0
			continue
		_add_far(far, rng, tints, haze, rx + rng.randf_range(-15.0, 15.0), -rng.randf_range(190.0, 330.0))
		rx += 60.0 if high else 120.0
	var mat := _dense_mat(night)
	_add_boxes(root, cont, mat)
	_add_boxes(root, rows, mat)
	_add_boxes(root, far, mat)


func _add_far(far: Array, rng: RandomNumberGenerator, tints: Array, haze: Color, fx: float, fz: float) -> void:
	var w := rng.randf_range(18.0, 40.0)
	var d := rng.randf_range(18.0, 40.0)
	var h := rng.randf_range(50.0, 140.0)
	for t in TOWER_SPOTS:
		if Vector2(fx, fz).distance_to(t) < TOWER_CLEAR + 0.5 * maxf(w, d):
			return   # qüllələrin ətrafı açıq qalsın
	far.append([fx, fz, w, h, d, _dense_color(rng, tints, Vector2(fx, fz).length(), haze)])


## Rəng: əhval palitrasından, bir az tündləşmiş; uzaqlaşdıqca üfüq dumanına qarışır (əlavə olaraq mühit dumanı da var).
func _dense_color(rng: RandomNumberGenerator, tints: Array, dist: float, haze: Color) -> Color:
	var c: Color = tints[rng.randi() % tints.size()]
	c = c.darkened(rng.randf_range(0.0, 0.18))
	return c.lerp(haze, smoothstep(120.0, 700.0, dist) * 0.5)


## Bütün qutular bir MultiMesh: cast_shadow OFF, gi_mode DISABLED. Hər element: [x, z, x ölçüsü, hündürlük, z ölçüsü, rəng].
func _add_boxes(parent: Node3D, items: Array, mat: Material) -> void:
	if items.is_empty():
		return
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = items.size()
	for i in items.size():
		var it: Array = items[i]
		var h := float(it[3])
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(float(it[2]), h, float(it[4]))), Vector3(float(it[0]), h / 2.0, float(it[1]))))
		mm.set_instance_color(i, it[5])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mmi)


## Arxa plan binalarının materialı (dense_city.gdshader): pəncərələr shader-də hesablanır, gecə bəziləri yanır.
func _dense_mat(night: bool = false) -> Material:
	var sunset: bool = int(get_node("/root/GameSettings").mood) == 1
	return Gfx.mat("dense_city", {"noise": Gfx.tex("noise.png"), "emit_energy": 0.8 if night else (0.5 if sunset else 0.0),
		"lit_chance": 0.32 if night else 0.10})


## Uzaq fon: Alov Qüllələri və TV qülləsi (real miqyas, yüzlərlə metr aralıda, kölgəsiz).
func _build_skyline() -> void:
	var items := [["skyline_flame", Vector3(-95.0, 0.0, 760.0)], ["skyline_tv", Vector3(150.0, 0.0, 920.0)]]
	for it in items:
		var n := _spawn(it[0], it[1])
		if n == null:
			continue
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Şəhər torpağından o yana quru zolaq (qüllələr üçün) və dəniz (üfüq xətti).
func _build_far_backdrop() -> void:
	var land := MeshInstance3D.new()
	var lm := PlaneMesh.new()
	lm.size = Vector2(3000.0, 900.0)
	land.mesh = lm
	land.position = Vector3(0.0, 0.0, 800.0)   # z=350..1250 (şəhər torpağı z=350-də bitir)
	land.material_override = _mat(Color("#6a6660"))
	add_child(land)
	var sea := MeshInstance3D.new()
	var sm := PlaneMesh.new()
	sm.size = Vector2(12000.0, 6000.0)
	sea.mesh = sm
	sea.position = Vector3(0.0, -0.6, 4250.0)   # z=1250..7250
	sea.material_override = _mat(Color("#2d4a5c"), 0.2)
	add_child(sea)


## Dayanacaqda gözləyənlər (açıq tərəf yola, -X-ə baxır) və səkilərdə gedən piyadalar.
## Piyadalar z oxu boyunca irəli-geri gedir, ucda dönür; dayanacaq və körpü zonasından kənardadırlar.
func _build_people() -> void:
	var high: bool = get_node("/root/GameSettings").is_high()
	var waiting := [[6, Vector3(11.5, 0.0, -33.4)], [7, Vector3(11.1, 0.0, -31.9)], [8, Vector3(10.6, 0.0, -30.6)]]   # V6, V7, V8 (pafta)
	for i in waiting.size():
		if i == 2 and not high:
			continue
		var w = PersonScript.new()
		w.setup_variant(waiting[i][0])
		w.position = waiting[i][1]
		w.rotation_degrees.y = 90.0   # model -Z-yə baxır; +90° -> -X (yol)
		add_child(w)
	# [variant, x, z_min, z_max, başlanğıc z, istiqamət (+1: +Z, -1: -Z)]
	var walkers := [[9, 12.6, -105.0, -45.0, -80.0, 1.0], [10, -12.6, 45.0, 140.0, 120.0, -1.0], [12, -12.4, -110.0, -12.0, -60.0, 1.0]]   # V9, V10, V12 (pafta)
	if high:   # v1.3.0: küçə boş görünməsin
		walkers.append_array([[2, 11.9, -58.0, 70.0, 12.0, -1.0], [3, -11.6, -96.0, 20.0, -30.0, -1.0], [6, 12.9, 20.0, 150.0, 60.0, 1.0],
			[8, -12.9, -20.0, 110.0, 38.0, 1.0], [0, -11.9, 30.0, 170.0, 96.0, -1.0], [1, 12.3, -130.0, -40.0, -96.0, 1.0]])
	for it in walkers:
		var p = PersonScript.new()
		p.setup_variant(it[0])
		p.position = Vector3(it[1], 0.0, it[4])
		var dir: float = it[5]
		p.rotation_degrees.y = 180.0 if dir > 0.0 else 0.0
		add_child(p)
		p.mode = &"walk"
		_walkers.append({"n": p, "zmin": it[2], "zmax": it[3], "dir": dir})


## Piyada keçidi: yol boyunca ağ zolaqlar (0.5 m enli, 3 m uzun, 1 m addım), rels zolagında (|x|<1.7) boya yoxdur.
func _build_crosswalk(z: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var x := -7.3
	while x <= 7.3:
		if absf(x) > 1.7:
			var a := Vector3(x - 0.25, 0.012, z - 1.5)
			var b := Vector3(x + 0.25, 0.012, z + 1.5)
			st.add_vertex(a); st.add_vertex(Vector3(b.x, a.y, a.z)); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(Vector3(a.x, a.y, b.z))
		x += 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat(Color(0.86, 0.86, 0.82), 0.6)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Svetofor linzaları: hər material bir dəfə dublikat edilir və bütün svetoforlar paylaşır (eyni dövr).
func _setup_signal(tl: Node) -> void:
	for mi in tl.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if inst.mesh == null:
			continue
		for s in inst.mesh.get_surface_count():
			var base := inst.mesh.surface_get_material(s) as StandardMaterial3D
			if base == null or not base.resource_name.begins_with("prop_lens_"):
				continue
			var key := base.resource_name.trim_prefix("prop_lens_")
			if not _lens_mats.has(key):
				var m := base.duplicate() as StandardMaterial3D
				m.emission_enabled = true
				m.set_meta("lit_albedo", m.albedo_color)   # aktiv fazanın albedo-su; sönük fazada tündləşdirilir
				_lens_mats[key] = m
			inst.set_surface_override_material(s, _lens_mats[key])


func _process(delta: float) -> void:
	for w in _walkers:
		var n: Node3D = w["n"]
		var d: float = w["dir"]
		n.position.z += d * WALK_SPEED * delta
		if (d > 0.0 and n.position.z > w["zmax"]) or (d < 0.0 and n.position.z < w["zmin"]):
			d = -d
			w["dir"] = d
			n.rotation_degrees.y = 180.0 if d > 0.0 else 0.0
	if _lens_mats.is_empty():
		return
	_sig_t = fmod(_sig_t + delta, SIG_RED + SIG_GREEN + SIG_AMBER)
	var on := "red"
	if _sig_t >= SIG_RED + SIG_GREEN:
		on = "amber"
	elif _sig_t >= SIG_RED:
		on = "green"
	for key in _lens_mats:
		var lm := _lens_mats[key] as StandardMaterial3D
		var lit: Color = lm.get_meta("lit_albedo")
		if key == on:
			lm.emission_energy_multiplier = LENS_ON_ENERGY
			lm.albedo_color = lit
		else:
			lm.emission_energy_multiplier = 0.0
			lm.albedo_color = Color(lit.r * LENS_OFF_DIM, lit.g * LENS_OFF_DIM, lit.b * LENS_OFF_DIM, lit.a)


## Yol və səki materialı (street.gdshader, real tekstura). Hər növ üçün bir dəfə yaranır; yaşlıq əhvaldan asılıdır.
var _wet_mats := {}
func _wet_stone(road: bool) -> Material:
	return _street("road" if road else "sidewalk")


func _curb() -> Material:
	return _street("curb")


func _street(kind: String) -> Material:
	if not _wet_mats.has(kind):
		_wet_mats[kind] = Gfx.street(kind, int(get_node("/root/GameSettings").mood))
	return _wet_mats[kind]
