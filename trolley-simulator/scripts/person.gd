extends Node3D
## İnsan: Blender-dən gələn person.glb (skelet + idle/scared/walk animasiyası).
## Model yoxdursa greybox kapsula qayıdır. Rejimlər: idle, scared, ragdoll.
## Ragdoll prototipdəki ragdoll_step-in köçürməsidir (cazibə 18, sıçrayış, sürüşmə).
## Origin ayaqların yerindədir. Model Blender-də +Z-ə baxır; burada 180° fırladılıb ki, tramvaya (−Z) baxsın.

const MODEL_PATH := "res://assets/models/person.glb"
## 7.D.5: realistik model (eyni skelet/animasiya/mesh adları, iri bədən üçün "heavy" blend shape). Yoxdursa köhnə MODEL_PATH.
const MODEL_PATH_REAL := "res://assets/models/person_real.glb"
const GRAVITY := 18.0
const GROUND_Y := 0.28   # uzanmış bədən oxunun yerdən hündürlüyü (gövdə radiusu)

## 7.D.5: fiziki ragdoll (PhysicalBone3D, Jolt). Zərbə anında skeletin 11 sümüyünə kapsula + oynaq yaradılır, animasiya söndürülür,
## tramvayın sürəti bütün sümüklərə verilir; yer = game.gd-dəki WorldBoundary (qat 2). false: köhnə saxta ragdoll (bütöv bədən uçur).
const PHYS_RAGDOLL := true
const GROUND_LAYER := 2       # game.gd-dəki yer müstəvisi
const TRAM_LAYER := 8         # tram_controller.gd: tramvayın gövdəsi
const RAGDOLL_LAYER := 4      # sümüklər bir-birinə dəymir (yalnız yerə): oynaqda partlayış olmasın
## sümük: [kapsula radiusu, kütlə kq, swing °, twist °, uç sümük üçün uzunluq m]
const BONE_PHYS := {
	"hips": [0.13, 14.0, 0.0, 0.0, 0.18],
	"spine": [0.14, 20.0, 32.0, 20.0, 0.45],
	"head": [0.1, 5.0, 40.0, 35.0, 0.24],
	"upper_arm_L": [0.05, 2.5, 85.0, 30.0, 0.3],
	"upper_arm_R": [0.05, 2.5, 85.0, 30.0, 0.3],
	"forearm_L": [0.045, 1.6, 70.0, 20.0, 0.28],
	"forearm_R": [0.045, 1.6, 70.0, 20.0, 0.28],
	"thigh_L": [0.075, 9.0, 70.0, 20.0, 0.44],
	"thigh_R": [0.075, 9.0, 70.0, 20.0, 0.44],
	"shin_L": [0.06, 4.0, 60.0, 5.0, 0.44],
	"shin_R": [0.06, 4.0, 60.0, 5.0, 0.44],
}
var _phys := false
var _sim: PhysicalBoneSimulator3D = null
var _pbones: Array[PhysicalBone3D] = []
## Qəza: köhnə saxta ragdoll-un cazibəsi 18 m/s² idi (prototip hissi); Jolt-un 9.8-i ilə bədən ~2x uzun havada qalırdı.
const CRASH_GRAV_SCALE := 1.25   # v1.3.0: sürət tramvayın öz sürətindən gəlir, cazibə real dəyərə yaxındır

## 8 görünüş variantı: geyim/dəri/saç rəngləri, saç tipi və aksesuarlar (referans lövhədəki insan modelləri).
## hair: "short" | "long" | "cap" | "none". extras: backpack, handbag, coat_long, jacket.
const VARIANTS := [
	{"cloth": Color("#2b2f3a"), "pants": Color("#2c3e5c"), "skin": Color("#d9a984"), "hair_c": Color("#1a1410"), "hair": "short", "extras": ["jacket"], "scale": 1.02},
	{"cloth": Color("#c9ae8c"), "pants": Color("#1c1c20"), "skin": Color("#e8c4a4"), "hair_c": Color("#4a3020"), "hair": "long", "extras": ["coat_long", "handbag"], "scale": 0.95},
	{"cloth": Color("#6f747c"), "pants": Color("#25344f"), "skin": Color("#c68e6a"), "hair_c": Color("#15110d"), "hair": "short", "extras": ["backpack"], "scale": 1.0},
	{"cloth": Color("#2a2a31"), "pants": Color("#1f2a44"), "skin": Color("#d9a984"), "hair_c": Color("#0d0b0a"), "hair": "long", "extras": ["handbag"], "scale": 0.96},
	{"cloth": Color("#1c2745"), "pants": Color("#1c2745"), "skin": Color("#c68e6a"), "hair_c": Color("#2a1d12"), "hair": "short", "extras": ["jacket"], "scale": 1.05},
	{"cloth": Color("#4a5a4a"), "pants": Color("#3b3b3b"), "skin": Color("#8d5a3e"), "hair_c": Color("#2a2a2a"), "hair": "cap", "extras": ["backpack"], "scale": 1.0},
	{"cloth": Color("#6b5d49"), "pants": Color("#2d2d2d"), "skin": Color("#e8c4a4"), "hair_c": Color("#8a8a8a"), "hair": "cap", "extras": ["coat_long"], "scale": 0.98},
	{"cloth": Color("#d7cbbd"), "pants": Color("#3a4f78"), "skin": Color("#d9a984"), "hair_c": Color("#5a3a22"), "hair": "long", "extras": ["coat_long"], "scale": 0.97},
]

## 7.D: MPFB2 əsaslı fərdi modellər (blender_scripts/mpfb_gen.py + mpfb_people.py, paftalar pafta_insan/ əsasında).
## Boy artıq modelin özündədir, ona görə miqyas 1.0. setup_variant(i) bu siyahıdan model yükləyir; fayl yoxdursa köhnə ümumi model + rəngləmə.
const PEOPLE_DIR := "res://assets/models/people/"
const PEOPLE := [["V0", 1.0], ["V1", 1.0], ["V2", 1.0], ["V3", 1.0], ["V4", 1.0], ["V5", 1.0], ["V6", 1.0],
	["V7", 1.0], ["V8", 1.0], ["V9", 1.0], ["V10", 1.0], ["V11", 1.0], ["V12", 1.0]]

## İri bədənli adam (ssenari 2–4). Prototip: boyu eyni, eni ≈1.38x, qalınlığı ≈1.24x.
## Ayrıca konfiqdir ki, VARIANTS indeksləri (index % size) sürüşməsin.
const HEAVY := {"model": "res://assets/models/people/HEAVY.glb", "cloth": Color("#2f5fa8"), "pants": Color("#2a2a2e"), "skin": Color("#d9a984"), "hair_c": Color("#1a1410"), "hair": "short", "extras": ["jacket"], "scale": 1.0, "girth": Vector3(1.38, 1.0, 1.24)}

var mode: StringName = &"idle":
	set(v):
		if v == mode:
			return
		mode = v
		if _anim != null:
			if v == &"idle":
				_play("idle", 1.0)
			elif v == &"scared":
				_begin_reaction()
			elif v == &"walk":
				_play("walk", 1.0)   # səkidə gedən piyada (yerdəyişməni city.gd edir)
			elif v == &"calm":
				_play("idle", 1.0)   # körpüdə sakit dayanan adam
			elif v == &"flail":
				_play("scared", 1.8)   # düşərkən qollarını çırprı
			elif v == &"limp":
				_freeze()   # yerə dəyib, hərəkətsiz
			elif v == &"ragdoll":
				if is_down:
					_freeze()   # artıq yerdə uzanan adam: poza dəyişmir
				else:
					_play("scared", 1.6)   # uçarkən qolları çırpılır
var base_y := 0.0
var ph := 0.0
var is_down := false
## Qadın modelidir (toqquşmada qadın qışqırığı çalınır, bax: sfx.gd crash_hit). Mənbə: blender_scripts/mpfb_people.py-dəki gender=F.
var female := false
const FEMALE_IDS := ["V1", "V3", "V7", "V8", "V12"]

# ---------- Qorxu reaksiyası (v1.3.0): hər adam fərqli davranır ----------
enum React { HANDS_UP, SHIELD, BACK_OFF, TIED }
var react := React.HANDS_UP      # game.gd _build_scenario təyin edir
var idle_yaw := 0.0              # sakit dayananda baxdığı istiqamət (dərəcə); reaksiyada tramvaya dönür
var notice_dist := 18.0          # tramvay bu məsafəyə çatanda fərq edir (m)
var _rw := 0.0                   # reaksiya pozasının çəkisi 0..1
var _rt := 0.0
var _bones := {}

# Ragdoll vəziyyəti
var fly := false
var vx := 0.0
var vy := 0.0
var vz := 0.0
var fly_age := 0.0
var fly_T := 0.5
var spin_to := 88.0
var rz_t := 0.0

var _t := 0.0
var _model: Node3D = null
var _anim: AnimationPlayer = null
var _anim_names := {}
var _arms: Array[Node3D] = []
var _signs: Array[float] = []
var _frozen := false
var _skel: Skeleton3D = null
var _arm_bones: Array[int] = []


## variant: VARIANTS indeksi. Hər dəfə eyni indeks eyni görünüşü verir.
func setup_variant(index: int) -> void:
	var i := index % PEOPLE.size()
	var cfg: Dictionary = (VARIANTS[i % VARIANTS.size()] as Dictionary).duplicate()
	cfg["model"] = PEOPLE_DIR + String(PEOPLE[i][0]) + ".glb"
	female = String(PEOPLE[i][0]) in FEMALE_IDS
	cfg["scale"] = PEOPLE[i][1]
	setup(cfg)


## İri bədənli adam; cfg ilə rəng/ölçü üstünə yazıla bilər (məs. günahkar: tünd paltar).
func setup_heavy(over: Dictionary = {}) -> void:
	var cfg := HEAVY.duplicate()
	cfg.merge(over, true)
	setup(cfg)


func setup(cfg: Dictionary) -> void:
	ph = randf() * TAU
	# Fərdi pafta modeli (öz teksturu var: rəngləmə və heavy blend shape lazım deyil; miqyas bərabər)
	var mp: String = cfg.get("model", "")
	if mp != "" and ResourceLoader.exists(mp):
		var mps := load(mp) as PackedScene
		if mps != null:
			_model = mps.instantiate() as Node3D
			_model.rotation_degrees.y = 180.0
			_model.scale = Vector3.ONE * float(cfg.get("scale", 1.0))
			add_child(_model)
			_matte_cloth(_model)
			_apply_quality()
			var gs := _settings()
			if gs != null and gs.has_signal(&"changed") and not gs.is_connected(&"changed", _apply_quality):
				gs.connect(&"changed", _apply_quality)
			_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_prepare_anims()
			_play("idle", 1.0)
			return
	var real := ResourceLoader.exists(MODEL_PATH_REAL)
	var path := MODEL_PATH_REAL if real else MODEL_PATH
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			_model = ps.instantiate() as Node3D
			_model.rotation_degrees.y = 180.0
			var sc: float = cfg.get("scale", 1.0)
			var g: Vector3 = cfg.get("girth", Vector3.ONE)
			if real:   # iri bədən blend shape ilə, miqyas həmişə bərabər (fiziki ragdoll üçün vacibdir)
				_model.scale = Vector3.ONE * sc * g.y
			else:
				_model.scale = Vector3(sc * g.x, sc * g.y, sc * g.z)
			add_child(_model)
			_tint(_model, cfg)
			if real and g != Vector3.ONE:
				_set_heavy(_model, 1.0)
			_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_prepare_anims()
			_play("idle", 1.0)
			return
	_setup_greybox(cfg.get("cloth", Color("#3d4a5c")))


func _settings() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("GameSettings") if ml != null else null


## Parça parıldamasın (v1.3.0: köynək və gödəkçə plastik kimi görünürdü). Material resursu paylaşılır, bir dəfə dəyişir.
func _matte_cloth(n: Node) -> void:
	for c in n.find_children("CL_*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or String(mi.name).contains("shoes"):
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m != null and not m.has_meta("matte"):
				m.set_meta("matte", true)
				m.roughness_texture = null
				m.roughness = 0.96
				m.metallic = 0.0
				m.metallic_specular = 0.22
				m.normal_scale = maxf(m.normal_scale, 1.0) * 1.5
				m.rim_enabled = true      # parça tükləri: kənarda yumşaq işıq
				m.rim = 0.08
				m.rim_tint = 0.5
				if String(mi.name).contains("HEAVY") and not String(mi.name).contains("GUILTY"):
					m.albedo_color = Color(0.80, 0.72, 0.60)   # doymuş mavi köynək solğun pambıq tonuna


## LOW keyfiyyətdə qısa saç kartları (HAIR_<ad>) gizlənir, altındakı saç örtüyü (HAIRCAP_) qalır; uzun saç pərdələri (HAIR_sheet/HAIR_tail) həmişə görünür.
func _apply_quality() -> void:
	if _model == null:
		return
	var gs := _settings()
	var low := gs != null and int(gs.get("quality")) == 1
	_set_hair_cards(_model, not low)


func _set_hair_cards(n: Node, vis: bool) -> void:
	if n is MeshInstance3D:
		var nm := String(n.name)
		if nm.begins_with("HAIR_") and not nm.begins_with("HAIR_sheet") and not nm.begins_with("HAIR_tail"):
			(n as MeshInstance3D).visible = vis
	for c in n.get_children():
		_set_hair_cards(c, vis)


## Mesh-ləri gəzir: aksesuarları göstərir/gizlədir, materialları rənglər (m_skin, m_cloth, ...).
func _tint(n: Node, cfg: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm.begins_with("PERSON_") and nm != "PERSON_Body":
			var part := nm.trim_prefix("PERSON_")
			var vis := false
			if part.begins_with("hair_"):
				vis = cfg.get("hair", "short") == part.trim_prefix("hair_")
			elif part == "cap":
				vis = cfg.get("hair", "short") == "cap"
			else:
				vis = cfg.get("extras", []).has(part)
			mi.visible = vis
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var base := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if base == null:
					continue
				var key := base.resource_name.trim_prefix("m_")
				var col = null
				if key == "hair":
					col = cfg.get("hair_c", null)
				elif key == "acc":
					col = cfg.get("acc", null)
				else:
					col = cfg.get(key, null)
				if col != null:
					var m := base.duplicate() as StandardMaterial3D
					m.albedo_color = col
					mi.set_surface_override_material(s, m)
	for c in n.get_children():
		_tint(c, cfg)


## Bütün mesh-lərdə "heavy" blend shape çəkisini qoyur (realistik modeldə iri bədənli adam).
func _set_heavy(n: Node, w: float) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			var idx := mi.find_blend_shape_by_name(&"heavy")
			if idx >= 0:
				mi.set_blend_shape_value(idx, w)
	for c in n.get_children():
		_set_heavy(c, w)


func _prepare_anims() -> void:
	if _anim == null:
		return
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL   # _process-də əl ilə: üstünə poza əlavə olunur
	for base in ["idle", "scared", "walk"]:
		for n in _anim.get_animation_list():
			if String(n).begins_with(base):
				_anim_names[base] = n
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR


func _play(base: String, speed: float) -> void:
	if _anim == null or not _anim_names.has(base):
		return
	_frozen = false
	_anim.speed_scale = speed
	if _anim.current_animation != _anim_names[base]:
		_anim.play(_anim_names[base])
		_anim.seek(randf() * maxf(0.1, _anim.current_animation_length))


## Tramvay toqquşması. tram_v: zərbə anında tramvayın sürəti (m/s). Bədən tramvayın sürətini alır (+ kiçik sıçrayış),
## mərkəzdən kənarda dayanan yana atılır; sonrası fizikadır (yer, tramvayın gövdəsi).
func hit(fwd: Vector3, tx: float, tz: float, tram_v: float = 9.0) -> void:
	var side := Vector3(fwd.z, 0.0, -fwd.x)
	var off := (position.x - tx) * side.x + (position.z - tz) * side.z   # mərkəz xəttindən yana sürüşmə
	if _phys:   # körpüdən düşüb relsdə uzanıb: tramvay önündə itələyir
		for pb in _pbones:
			if is_instance_valid(pb):
				pb.gravity_scale = CRASH_GRAV_SCALE
		_kick.call_deferred(_pbones, fwd * tram_v * 0.55 + Vector3(0.0, 0.7, 0.0), side * randf_range(0.5, 2.0))
		return
	var sp := tram_v * randf_range(1.0, 1.18)
	vy = tram_v * randf_range(0.22, 0.34)
	var lat := clampf(off, -1.0, 1.0) * randf_range(1.2, 2.4) + randf_range(-0.4, 0.4)
	vx = fwd.x * sp + side.x * lat
	vz = fwd.z * sp + side.z * lat
	fly_T = 2.0 * vy / GRAVITY * 0.9
	spin_to = 88.0
	rz_t = randf_range(-30.0, 30.0)
	fly = true
	fly_age = 0.0
	mode = &"ragdoll"
	# Zərbə ayaqlardan və çanaqdan gəlir: bədənin üstü geri (tramvaya tərəf) aşır
	_start_physics(Vector3(vx, vy, vz), side * -randf_range(2.0, 4.5) + Vector3(0.0, off * -2.5, 0.0))


## Körpüdən itələnən adam məhəccəri aşanda (push_sequence.gd): sərbəst düşmə fizika ilə (real cazibə), relsə dəyib özü yayılır.
## Alınmasa false: push_sequence köhnə açar kadrlı düşməni davam etdirir.
func start_fall(v: Vector3, spin: Vector3) -> bool:
	if _phys or _model == null or not PHYS_RAGDOLL:
		return false
	mode = &"ragdoll"
	if not _start_physics(v, spin, 1.0):
		mode = &"flail"
		return false
	is_down = true   # qəzada yenidən qışqırmır (game.gd crash_hit)
	return true


## Skeletdə fiziki sümüklər yaradır və simulyasiyanı başladır. Alınmasa false (köhnə saxta ragdoll işləyir).
func _start_physics(v: Vector3, spin: Vector3, grav: float = CRASH_GRAV_SCALE) -> bool:
	if not PHYS_RAGDOLL or _model == null or _phys:
		return false
	var skel := _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return false
	if _anim != null:
		_anim.pause()
		_anim.active = false   # cari poza qalır, animasiya fizikaya qarışmır
	# Jolt fiziki gövdələrdə qeyri-bərabər miqyası dəstəkləmir (iri adam: girth 1.38x1.0x1.24): boyu saxlayan bərabər miqyasa keçir.
	# MÜVƏQQƏTİ: yeni insan modelində iri bədən blend shape ilə veriləcək, miqyas həmişə bərabər qalacaq.
	var s := _model.scale
	if not is_equal_approx(s.x, s.y) or not is_equal_approx(s.z, s.y):
		_model.scale = Vector3.ONE * s.y
	_sim = PhysicalBoneSimulator3D.new()
	skel.add_child(_sim)
	var bones: Array[PhysicalBone3D] = []
	for bname in BONE_PHYS:
		var bi := skel.find_bone(bname)
		if bi < 0:
			continue
		var cfg: Array = BONE_PHYS[bname]
		var dir := Vector3.UP
		var L: float = cfg[4]
		var target := -1
		for k in skel.get_bone_children(bi):
			if bname == "hips":
				if skel.get_bone_name(k) == "spine":
					target = k
			elif target < 0:
				target = k
		if target >= 0:
			var off := skel.get_bone_rest(target).origin
			if off.length() > 0.05:
				L = off.length()
				dir = off / L
		var r: float = cfg[0]
		var pb := PhysicalBone3D.new()
		pb.name = "PB_" + bname
		pb.bone_name = bname
		var body_xf := Transform3D(Basis(Quaternion(Vector3.UP, dir)), dir * L * 0.5)
		pb.body_offset = body_xf   # sümük -> kapsula (v1.3.0: tərsi idi, kapsula sümüyün əks tərəfində dururdu: görünən bədən fizikadan fərqli yatırdı)
		# Konus oynağın oxu oynaq çərçivəsinin X-idir: sümük boyuna (yerli +Y) çevrilir. Əvvəl Basis() idi: əzalar öndən-arxaya
		# yalnız 5–15° əyilə bilirdi, ona görə yerə düşən adamın ayağı/qolu havada qalırdı (v1.3.0).
		pb.joint_offset = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, -L * 0.5, 0.0))
		pb.mass = cfg[1]
		pb.can_sleep = false   # tam yayılmamış "yatıb" donmasın
		pb.gravity_scale = grav
		pb.friction = 0.7
		pb.bounce = 0.05
		pb.linear_damp = 0.0
		pb.angular_damp = 0.25
		pb.collision_layer = RAGDOLL_LAYER
		pb.collision_mask = GROUND_LAYER | TRAM_LAYER
		if bname == "hips":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		else:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.set("joint_constraints/swing_span", cfg[2])
			pb.set("joint_constraints/twist_span", cfg[3])
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = r
		cap.height = maxf(L + r, 2.0 * r + 0.01)
		cs.shape = cap
		pb.add_child(cs)
		_sim.add_child(pb)
		bones.append(pb)
	if bones.is_empty():
		_sim.queue_free()
		_sim = null
		if _anim != null:
			_anim.active = true
		return false
	_sim.physical_bones_start_simulation()
	_phys = true
	_pbones = bones
	fly = false
	_kick.call_deferred(bones, v, spin)
	return true


func _kick(bones: Array[PhysicalBone3D], v: Vector3, spin: Vector3) -> void:
	for pb in bones:
		if is_instance_valid(pb):
			pb.linear_velocity = v
			pb.angular_velocity = spin


## Reaksiyanın başlanğıc animasiyası; poza _overlay-də üstünə qoyulur.
func _begin_reaction() -> void:
	_rt = 0.0
	match react:
		React.HANDS_UP:
			_play("scared", randf_range(0.75, 0.95))
		React.BACK_OFF:
			_play("walk", -0.9)
		React.TIED:
			_play("idle", 1.6)
		_:
			_play("idle", 1.5)


func _bone(n: String) -> int:
	if _skel == null and _model != null:
		_skel = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skel == null:
		return -1
	if not _bones.has(n):
		_bones[n] = _skel.find_bone(n)
	return _bones[n]


func _mix_bone(n: String, q: Quaternion, w: float, additive: bool = false) -> void:
	var b := _bone(n)
	if b < 0 or w <= 0.0:
		return
	var cur := _skel.get_bone_pose_rotation(b)
	_skel.set_bone_pose_rotation(b, cur.slerp((cur * q) if additive else q, w))


## Animasiyanın üstünə qoyulan pozalar: sakitdə baş hərəkəti, qorxuda qollarla qorunma, geri çəkilmə, bağlı adamın çırpınması.
func _overlay(delta: float) -> void:
	var scared := mode == &"scared"
	_rw = move_toward(_rw, 1.0 if scared else 0.0, delta * 3.2)
	if scared:
		_rt += delta
	var w := _rw * _rw * (3.0 - 2.0 * _rw)
	if mode == &"idle" or scared:
		rotation_degrees.y = lerpf(idle_yaw, 0.0, w)
		var look := sin(_t * 0.45 + ph) * 0.35 * (1.0 - w)
		_mix_bone("head", Quaternion(Vector3.UP, look), 1.0, true)
	if w <= 0.0:
		return
	match react:
		React.SHIELD:   # qollar üzün qabağında, bədən yana və geri əyilir
			_mix_bone("upper_arm_L", Quaternion(Vector3.RIGHT, deg_to_rad(180.0 - 92.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(18.0)), w)
			_mix_bone("upper_arm_R", Quaternion(Vector3.RIGHT, deg_to_rad(180.0 - 78.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(-18.0)), w)
			_mix_bone("forearm_L", Quaternion(Vector3.RIGHT, deg_to_rad(-88.0)), w)
			_mix_bone("forearm_R", Quaternion(Vector3.RIGHT, deg_to_rad(-100.0)), w)
			_mix_bone("spine", Quaternion(Vector3.RIGHT, deg_to_rad(-9.0)) * Quaternion(Vector3.UP, 0.35 + 0.05 * sin(_t * 11.0)), w, true)
		React.BACK_OFF:   # əllər qabaqda, geri addımlayır
			_mix_bone("upper_arm_L", Quaternion(Vector3.RIGHT, deg_to_rad(180.0 - 62.0)), w * 0.9)
			_mix_bone("upper_arm_R", Quaternion(Vector3.RIGHT, deg_to_rad(180.0 - 70.0)), w * 0.9)
			_mix_bone("forearm_L", Quaternion(Vector3.RIGHT, deg_to_rad(-42.0)), w * 0.9)
			_mix_bone("forearm_R", Quaternion(Vector3.RIGHT, deg_to_rad(-34.0)), w * 0.9)
			if scared:
				position.z += 0.9 * w * delta
		React.TIED:   # qollar iplə bağlıdır: yalnız gövdə və baş çırpınır
			_mix_bone("spine", Quaternion(Vector3.UP, 0.30 * sin(_t * 7.0 + ph)) * Quaternion(Vector3.FORWARD, 0.10 * sin(_t * 5.3 + ph)), w, true)
			_mix_bone("head", Quaternion(Vector3.UP, 0.35 * sin(_t * 6.1 + ph * 2.0)), w, true)


func _process(delta: float) -> void:
	_t += delta
	if _anim != null and _anim.active and _anim.is_playing():
		_anim.advance(delta)
		if not _frozen and (mode == &"idle" or mode == &"scared"):
			_overlay(delta)
	if mode == &"ragdoll":
		_ragdoll(delta)
	elif _anim == null:
		_greybox_idle_scared()


## Animasiyanı dondurur (yerdə hərəkətsiz uzanma).
func _freeze() -> void:
	if _anim != null:
		_anim.pause()
	_frozen = true


## Pusher üçün: animasiyanı dayandırır, skeleti istirahət pozasına (qollar aşağı) qaytarır.
## Animasiyalar bütün insanlar arasında paylaşıldığından onlara toxunulmur; sonra set_arms_raise() ilə sümüklər əl ilə idarə olunur.
func take_manual_pose() -> void:
	if _anim != null:
		_anim.stop()
	if _skel == null and _model != null:
		_skel = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		if _skel != null:
			for nm in ["upper_arm_L", "upper_arm_R"]:
				var bi := _skel.find_bone(nm)
				if bi >= 0:
					_arm_bones.append(bi)
	if _skel != null:
		_skel.reset_bone_poses()
	_frozen = true


## Qolları irəli qaldırır (0 = aşağı, 90 = üfüqi irəli). take_manual_pose()-dan sonra çağırılır.
## Rig: istirahət pozasında sümük yerli +Y aşağı baxır (180° X ətrafında); irəli = 180° - bucaq.
func set_arms_raise(deg: float) -> void:
	if _skel == null:
		return
	var q := Quaternion(Vector3.RIGHT, deg_to_rad(180.0 - deg))
	for bi in _arm_bones:
		_skel.set_bone_pose_rotation(bi, q)


func _ragdoll(dt: float) -> void:
	if not fly or _phys:
		return
	vy -= GRAVITY * dt
	position += Vector3(vx, vy, vz) * dt
	fly_age += dt
	var u := minf(1.0, fly_age / maxf(0.2, fly_T))
	if not is_nan(spin_to):
		rotation_degrees.x = spin_to * (u * u * (3.0 - 2.0 * u))
		rotation_degrees.z += (rz_t - rotation_degrees.z) * minf(1.0, 6.0 * dt)
	if _anim == null:
		for i in _arms.size():
			_arms[i].rotation_degrees.z = _signs[i] * (50.0 + 55.0 * sin(fly_age * 20.0 + _signs[i]) * exp(-fly_age * 2.2))
	if position.y <= GROUND_Y and vy <= 0.0:
		position.y = GROUND_Y
		if vy < -3.0:                       # yerə dəyib sıçrayır
			vx *= 0.55
			vz *= 0.55
			vy = -vy * 0.25
		else:                               # sürüşüb dayanır
			var f := maxf(0.0, 1.0 - 4.0 * dt)
			vx *= f
			vz *= f
			vy = 0.0
			if _anim != null and not _frozen and vx * vx + vz * vz < 0.6:
				_anim.pause()               # hərəkətsiz yatır
				_frozen = true


# ---------- Greybox ehtiyat variantı (model yoxdursa) ----------

func _setup_greybox(color: Color, height: float = 1.75) -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = color
	cloth.roughness = 0.85
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#d9a984")
	skin.roughness = 0.8
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.26
	cap.height = height - 0.3
	body.mesh = cap
	body.material_override = cloth
	body.position.y = (height - 0.3) * 0.5
	add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	head.mesh = sph
	head.material_override = skin
	head.position.y = height - 0.12
	add_child(head)
	for sgn in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sgn * 0.33, height - 0.4, 0.0)
		var arm := MeshInstance3D.new()
		var ac := CapsuleMesh.new()
		ac.radius = 0.06
		ac.height = 0.62
		arm.mesh = ac
		arm.material_override = cloth
		arm.position.y = -0.3
		pivot.add_child(arm)
		add_child(pivot)
		_arms.append(pivot)
		_signs.append(sgn)
		pivot.rotation_degrees.z = sgn * 6.0


func _greybox_idle_scared() -> void:
	if mode == &"idle":
		rotation_degrees.z = sin(_t * 1.3 + ph) * 1.2
		for i in _arms.size():
			_arms[i].rotation_degrees.z = _signs[i] * (6.0 + sin(_t * 1.7 + ph) * 2.0)
	elif mode == &"scared":
		rotation_degrees.z = sin(_t * 9.0 + ph) * 3.5
		position.y = base_y + absf(sin(_t * 8.0 + ph)) * 0.05
		for i in _arms.size():
			_arms[i].rotation_degrees.z = _signs[i] * (150.0 + sin(_t * 14.0 + _signs[i]) * 25.0)
