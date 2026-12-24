extends Node3D
## Kamera (prototipdəki update_cam): tramvayın arxasından izləyir, yaxınlaşdıqca FOV daralır.
## Qəza zamanı qəza yerinə baxan kameraya keçir, ekran titrəyir. Kamera uşaq node-dur: $Camera3D.

@onready var cam: Camera3D = $Camera3D

## Körpünün ölçüləri (runtime AABB, 2026-12-03: x ±18.9, z 14.375..17.625, ən yüksək nöqtə y=7.0).
## city.gd BRIDGE_Z=16 və BRIDGE_SCALE_Y=1.09 dəyişərsə bunlar da yenilənməlidir.
const BRIDGE_ZONE := Vector2(14.375, 17.625)
const BRIDGE_HALF_X := 18.9
const CRASH_CAM_H := 7.4   # körpünün üstündən keçid (ən yüksək nöqtə 7.0 + 0.4): kamera yolu məhəccər/dayaq başına dəyməsin

var shake := 0.0
var _look := Vector3(0, 1, 0)
var _inited := false
var _prev_mode := 0
var shift := 0.0          # kadrın mərkəzini sağa sürüşdürür (solda sarı lövhə var): -1..1 ekran eninin payı
var intro := 0.0          # 1 -> 0: qaçışın əvvəlində kamera adamlardan tramvaya uçur
const INTRO_TIME := 1.5


## Ana ekran (Mərhələ 3): kamera tramvayın üstündən küçə boyu yavaş, sıçrayışsız (sinus) uçur.
## y 6.6..8.6 və |x|<3.5: kontakt şəbəkəsinin (4.17 / 5.75 m) üstündədir. Qaçış başlayanda update_cam snap ilə qayıdır.
func menu_cam(t: float) -> void:
	var z := -80.0 + 22.0 * sin(t * 0.045)
	var pos := Vector3(3.5 * sin(t * 0.06), 7.6 + 1.0 * sin(t * 0.08), z)
	cam.global_position = pos
	cam.look_at(Vector3(0.8 * sin(t * 0.05), 2.4, z + 42.0), Vector3.UP)
	cam.fov = 60.0
	_inited = false
	_apply_shift()


func _apply_shift() -> void:
	# h_offset: near müstəvisində sürüşmə (tan(fov/2) * nisbət * near * pay)
	var vs := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(cam.fov) * 0.5) * vs.x / maxf(vs.y, 1.0)
	cam.projection = Camera3D.PROJECTION_FRUSTUM if absf(shift) > 0.001 else Camera3D.PROJECTION_PERSPECTIVE
	if absf(shift) > 0.001:
		cam.size = 2.0 * tan(deg_to_rad(cam.fov) * 0.5) * cam.near
		cam.frustum_offset = Vector2(-shift * half * cam.near, 0.0)


## mode: 0 = adi izləmə, 1 = qəza kamerası. left: yolun sonuna qalan məsafə (99 = bilinmir).
## Qeyd: Godot-da kamera +Z-ə baxanda ekranın sağı -X-dir, ona görə prototipin x-i burada tərsinədir.
func update_cam(dt: float, mode: int, fx: float, fz: float, left: float, snap: bool,
		cx: float = 0.0, cz: float = 0.0, eye: Vector3 = Vector3.ZERO) -> void:
	# v1.3.0: kamera baş seksiyanın üstündə, bir az sağda: strelka, yan yol və adamlar aydın görünür
	# (əvvəl 30 m arxada idi, kadrın yarısını dam tuturdu, qərarın aid olduğu adamlar seçilmirdi).
	var tgt := Vector3(fx - 3.6, 6.7, fz - 13.0)
	var look_pt := Vector3(fx * 0.5 - 1.2, 0.6, fz + 21.0)
	if mode == 2:   # birinci şəxs: körpüdə itələyən adamın gözü, tramvaya (−Z) baxır
		tgt = eye
		look_pt = Vector3(eye.x - 0.2, eye.y - 0.75, eye.z - 12.0)
	if mode == 1:
		tgt = Vector3(cx + 7.0, 5.0, cz - 6.5)
		look_pt = Vector3(cx - 0.4, 0.9, cz + 4.5)
		# Kamera körpünün z zolağında (məhəccər, dayaq kadrın kənarını tutur) qalmasın: qəza yerinə doğru körpünün arxasına çəkilir
		var zhi := BRIDGE_ZONE.y + 1.5
		if tgt.z > BRIDGE_ZONE.x - 2.0 and tgt.z < zhi and absf(tgt.x) < BRIDGE_HALF_X + 1.0 and cz - zhi >= 5.0:
			tgt.z = zhi
			tgt.y = CRASH_CAM_H
	var k := 1.0
	# Qəza kamerasına keçid kəsmə (cut) ilə olur: yavaş sürüşmə körpünün üstündən keçib məhəccəri kadrın yarısına çəkirdi.
	# Keçid HUD flaşı və titrəmə ilə üst-üstə düşür.
	var cut := snap or (mode != 0 and _prev_mode != mode)
	if mode == 2:
		cut = true   # göz itələyənin başına bərk bağlıdır, gecikmə olmasın
	if not (cut or not _inited):
		k = minf(1.0, dt * 3.0)
	_inited = true
	_prev_mode = mode
	cam.global_position = cam.global_position.lerp(tgt, k)
	_look = _look.lerp(look_pt, k)
	if cam.global_position.distance_to(_look) > 0.01:
		cam.look_at(_look, Vector3.UP)
	var tf := 58.0
	if mode == 0 and left < 99.0:
		tf = 58.0 - 10.0 * clampf((45.0 - left) / 45.0, 0.0, 1.0)   # tramvay yaxınlaşdıqca kamera yaxınlaşır
	elif mode == 1:
		tf = 54.0
	elif mode == 2:
		tf = 72.0
	cam.fov = tf if cut else lerpf(cam.fov, tf, minf(1.0, dt * 2.5))
	if intro > 0.0 and mode != 1:   # adamların önündən başlayıb tramvayın üstünə qayıdır
		intro = maxf(0.0, intro - dt / INTRO_TIME)
		var e := intro * intro * (3.0 - 2.0 * intro)
		if mode == 2:   # körpü: əvvəlcə relsdəki 5 nəfər göstərilir, sonra kəsmə ilə körpüdəki adamın gözünə keçir
			if intro > 0.0:
				cam.global_position = Vector3(2.6, 2.4 + 1.2 * intro, 24.0 - 2.0 * intro)
				cam.look_at(Vector3(-0.2, 1.0, 31.0), Vector3.UP)
				cam.fov = 58.0
			else:
				cam.fov = 72.0
		else:
			cam.global_position = tgt.lerp(Vector3(-3.4, 4.2, 14.0), e)
			cam.look_at(look_pt.lerp(Vector3(-1.4, 0.9, 32.0), e), Vector3.UP)
	_apply_shift()
	shake = maxf(0.0, shake - dt / maxf(Engine.time_scale, 0.001) * 1.7)   # real vaxtla ~0.6 s (slow-mo-da dt 4x kiçikdir, titrəmə 2+ s qılırdı)
	if shake > 0.0:
		cam.global_position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * 0.35
