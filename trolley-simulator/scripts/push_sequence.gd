extends RefCounted
## Körpüdən itələmə ardıcıllığı (ssenari 2 və 4). Prototipdəki start_push() funksiyasının Godot variantı.
## Pusher irəli gəlir, qollarını qaldırıb itələyir; adam büdrəyir, məhəccərin üstündən aşır, parabola ilə
## relsə düşür və hərəkətsiz uzanır. Tramvay tez gəlirsə hərəkət sıxlaşır (f əmsalı, prototipdəki kimi).
##
## Koordinat: prototip x-i güzgülənir (RIGHT = -1). Göyərtə hündürlüyü bridge.glb-nin 5.3 m x BRIDGE_SCALE_Y (1.09) ölçüsündən
## hesablanıb (ədədi yoxlanmayıb, vizual yoxlama lazımdır). Körpü Godot-da z=16 mərkəzlidir (göyərtə z 14.375..17.625),
## prototipdə 18.5 idi; ona görə düşmə nöqtəsi və ssenari 2-nin stop_z_act-ı prototipdən fərqlidir (bax CLAUDE.md jurnalı).
##
## İstifadə: start(pusher, man, avail, sfx) bir dəfə; sonra hər kadrda update(delta).
## person.gd rejimləri: pusher walk -> (manual poza), adam calm -> flail -> limp.

const RIGHT := -1.0
const DECK_Y := 5.78      # göyərtə üst səthi (insanın ayaq səviyyəsi)
const RAIL_CLEAR := 1.3   # məhəccərin üstündən aşarkən ayaqların hündürlüyü (göyərtədən yuxarı)
const MAN_X0 := 1.2       # prototip koordinatı (x güzgülənir)
const MAN_Z0 := 15.5      # adamın dayandığı z (yaxın məhəccərdən ~1.1 m içəridə)
const EDGE_Z := 14.4      # yaxın məhəccərin z-i
const LAND_Z := 13.9      # düşən adamın ayaqlarının yerə dəydiyi z (başı -z tərəfə, tramvaya doğru yatır)
const GROUND := 0.28      # person.gd GROUND_Y ilə eyni
const TAU0 := 1.4         # düşmənin başladığı an (s, f vurulmamış)
const GRAV_HALF := 4.905

var done := false

var _pu = null
var _man = null
var _sfx = null
var _t := 0.0
var _f := 1.0
var _tl := 0.0
var _pu_pos: Array = []
var _pu_arms: Array = []
var _pu_pitch: Array = []
var _man_pos: Array = []
var _man_pitch: Array = []
var _walk_stopped := false
var _flailing := false
var _screamed := false
var _man_free := false     # 7.D.5: adam məhəccəri aşıb fizika ilə düşür (person.start_fall)
var _fall_v := Vector3.ZERO


## Prototip koordinatını (x güzgüsüz) Godot vektoruna çevirir.
static func P(xp: float, y: float, z: float) -> Vector3:
	return Vector3(xp * RIGHT, y, z)


## avail: tramvayın dayandığı nöqtəyə qədər qalan vaxt (s).
func start(pusher, man, avail: float, sfx: Node) -> void:
	_pu = pusher
	_man = man
	_sfx = sfx
	_f = clampf((avail - 0.25) / 2.75, 0.4, 1.0)
	var pu0: Vector3 = _pu.position
	var d := DECK_Y

	# --- Pusher: adamın arxasına gəlir, qollarını qaldırıb itələyir ---
	var b1 := P(MAN_X0 - 0.1, d, MAN_Z0 + 1.0)
	var b2 := P(MAN_X0 - 0.1, d, MAN_Z0 + 0.45)
	_pu_pos = _scaled([[0.0, pu0], [0.45, b1], [0.6, b1], [1.15, b2]])
	_pu_arms = _scaled([[0.0, 0.0], [0.35, 0.0], [0.6, 95.0, "out"], [1.3, 95.0], [2.1, 8.0]])
	_pu_pitch = _scaled([[0.0, 0.0], [0.5, 0.0], [0.85, -10.0], [1.7, -10.0], [2.2, 0.0]])
	_pu.mode = &"walk"

	# --- Adam: sakit dayanır, itələnir, məhəccəri aşır, düşür ---
	_man.mode = &"calm"
	var y0 := d + RAIL_CLEAR - 0.3                      # düşmənin başlanğıc hündürlüyü
	var fall_t := sqrt(maxf(0.1, y0 - GROUND) / GRAV_HALF)
	_tl = TAU0 + fall_t
	var keys: Array = [
		[0.0, P(MAN_X0, d, MAN_Z0)],
		[0.55, P(MAN_X0, d, MAN_Z0)],
		[1.05, P(MAN_X0 - 0.1, d + 0.15, MAN_Z0 - 0.65)],
		[1.25, P(MAN_X0 - 0.15, d + RAIL_CLEAR, EDGE_Z + 0.1), "out"],
		[TAU0, P(MAN_X0 - 0.2, y0, EDGE_Z - 0.15), "lin"],
	]
	var n := 14
	for k in range(1, n + 1):                           # sərbəst düşmə (parabola)
		var u := float(k) / float(n)
		var tt := TAU0 + fall_t * u
		var y := maxf(GROUND, y0 - GRAV_HALF * (tt - TAU0) * (tt - TAU0))
		keys.append([tt, P(MAN_X0 - 0.2 - 0.75 * u, y, (EDGE_Z - 0.15) + (LAND_Z - (EDGE_Z - 0.15)) * u), "lin"])
	keys.append([_tl + 0.12, P(MAN_X0 - 0.95, GROUND + 0.14, LAND_Z + 0.1), "out"])
	keys.append([_tl + 0.26, P(MAN_X0 - 0.95, GROUND, LAND_Z + 0.15), "in"])
	_man_pos = _scaled(keys)
	# Fiziki düşmənin başlanğıc sürəti: açar kadrlı parabolanın üfüqi hissəsi (relsə doğru, tramvay tərəfinə)
	var a0 := P(MAN_X0 - 0.2, 0.0, EDGE_Z - 0.15)
	var a1 := P(MAN_X0 - 0.95, 0.0, LAND_Z)
	_fall_v = (a1 - a0) / maxf(0.3, fall_t)
	_man_pitch = _scaled([[0.0, 0.0], [0.55, 0.0], [1.05, -25.0], [TAU0, -50.0], [_tl - 0.1, -95.0, "out"], [_tl + 0.2, -88.0]])


## Hər kadrda çağırılır (delta: oyunun miqyaslanmış vaxtı).
func update(delta: float) -> void:
	if done:
		return
	if _man.mode == &"ragdoll" and not _man_free:   # tramvay artıq vurdu: idarəni person.gd götürür
		done = true
		return
	_t += delta
	var t := _t
	_pu.position = _sample(_pu_pos, t)
	_pu.rotation_degrees.x = _sample(_pu_pitch, t)
	if not _walk_stopped and t >= 0.45 * _f:
		_walk_stopped = true
		_pu.take_manual_pose()
	if _walk_stopped:
		_pu.set_arms_raise(_sample(_pu_arms, t))
	if not _screamed and t >= TAU0 * _f:
		_screamed = true
		_sfx.play_push_scream()
	if _man_free:   # adam fizikadır: yalnız itələyənin animasiyası sona çatdırılır
		if t >= 2.2 * _f:
			done = true
		return
	_man.position = _sample(_man_pos, t)
	_man.rotation_degrees.x = _sample(_man_pitch, t)
	if not _flailing and t >= 0.5 * _f:
		_flailing = true
		_man.mode = &"flail"
	if t >= TAU0 * _f and _man.has_method("start_fall"):   # məhəccəri aşdı: fizika ilə düşür
		# irəli aşma fırlanması (baş aşağı, relsə doğru): üfüqi sürətə perpendikulyar ox ətrafında
		var ax := Vector3(_fall_v.z, 0.0, -_fall_v.x).normalized()
		if _man.start_fall(_fall_v, ax * -1.6):
			_man_free = true
			return
	if t >= (_tl + 0.26) * _f:   # yerə dəyib: hərəkətsiz (fizika alınmasa köhnə yol)
		_man.mode = &"limp"
		_man.is_down = true
		done = true


## Açar kadrların vaxtlarını f ilə sıxışdırır.
func _scaled(lst: Array) -> Array:
	var out: Array = []
	for k in lst:
		var c: Array = k.duplicate()
		c[0] = float(k[0]) * _f
		out.append(c)
	return out


static func _ease(u: float, m: String) -> float:
	match m:
		"lin":
			return u
		"out":
			return 1.0 - (1.0 - u) * (1.0 - u)
		"in":
			return u * u
	return u * u * (3.0 - 2.0 * u)


## Açar kadr siyahısından t anındakı dəyər (float və ya Vector3).
static func _sample(keys: Array, t: float):
	if t <= float(keys[0][0]):
		return keys[0][1]
	for i in range(1, keys.size()):
		var b: Array = keys[i]
		if t <= float(b[0]):
			var a: Array = keys[i - 1]
			var u := (t - float(a[0])) / maxf(0.000001, float(b[0]) - float(a[0]))
			var m: String = b[2] if b.size() > 2 else ""
			return lerp(a[1], b[1], _ease(u, m))
	return keys[keys.size() - 1][1]
