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


## Ana ekran (Mərhələ 3): kamera tramvayın üstündən küçə boyu yavaş, sıçrayışsız (sinus) uçur.
## y 6.6..8.6 və |x|<3.5: kontakt şəbəkəsinin (4.17 / 5.75 m) üstündədir. Qaçış başlayanda update_cam snap ilə qayıdır.
func menu_cam(t: float) -> void:
	var z := -80.0 + 22.0 * sin(t * 0.045)
	var pos := Vector3(3.5 * sin(t * 0.06), 7.6 + 1.0 * sin(t * 0.08), z)
	cam.global_position = pos
	cam.look_at(Vector3(0.8 * sin(t * 0.05), 2.4, z + 42.0), Vector3.UP)
	cam.fov = 60.0
	_inited = false


## mode: 0 = adi izləmə, 1 = qəza kamerası. left: yolun sonuna qalan məsafə (99 = bilinmir).
## Qeyd: Godot-da kamera +Z-ə baxanda ekranın sağı -X-dir, ona görə prototipin x-i burada tərsinədir.
func update_cam(dt: float, mode: int, fx: float, fz: float, left: float, snap: bool,
		cx: float = 0.0, cz: float = 0.0, eye: Vector3 = Vector3.ZERO) -> void:
	var tgt := Vector3(fx + 1.5, 7.5, fz - 30.0)   # 7.D.5 (d): tramvay 20 m -> 30 m, kamera yenə quyruq ucunun üstündə
	var look_pt := Vector3(fx * 0.5, 1.5, fz + 28.0)
	if mode == 2:   # birinci şəxs: körpüdə itələyən adamın gözü, tramvaya (−Z) baxır
		tgt = eye
		look_pt = Vector3(eye.x - 0.2, eye.y - 0.75, eye.z - 12.0)
	if mode == 1:
		tgt = Vector3(cx + 10.0, CRASH_CAM_H, cz - 11.0)
		look_pt = Vector3(cx - 0.5, 1.2, cz + 4.0)
		# Kamera körpünün z zolağında (məhəccər, dayaq kadrın kənarını tutur) qalmasın: qəza yerinə doğru körpünün arxasına çəkilir
		var zhi := BRIDGE_ZONE.y + 1.5
		if tgt.z > BRIDGE_ZONE.x - 2.0 and tgt.z < zhi and absf(tgt.x) < BRIDGE_HALF_X + 1.0 and cz - zhi >= 5.0:
			tgt.z = zhi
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
	var tf := 62.0
	if mode == 0 and left < 99.0:
		tf = 62.0 - 12.0 * clampf((45.0 - left) / 45.0, 0.0, 1.0)   # tramvay yaxınlaşdıqca kamera yaxınlaşır
	elif mode == 1:
		tf = 50.0
	elif mode == 2:
		tf = 72.0
	cam.fov = tf if cut else lerpf(cam.fov, tf, minf(1.0, dt * 2.5))
	shake = maxf(0.0, shake - dt / maxf(Engine.time_scale, 0.001) * 1.7)   # real vaxtla ~0.6 s (slow-mo-da dt 4x kiçikdir, titrəmə 2+ s qılırdı)
	if shake > 0.0:
		cam.global_position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * 0.35
