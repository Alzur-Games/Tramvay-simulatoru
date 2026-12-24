extends RefCounted
## Yol köməkçiləri: prototipdəki smooth / cut / raw_path / paths / seglen / pos_at funksiyalarının köçürməsi.
## Yol: (x, z) nöqtələrindən ibarət PackedVector2Array (Vector2.y = z).
##
## Koordinat qeydi: Godot sağ-əl sistemidir. Kamera +Z-ə baxanda ekranın "sağ" tərəfi -X olur.
## Prototipin sağ budaq yolu (x=+6) buna görə burada x=-6-dır (RIGHT = -1).

const RIGHT := -1.0


## a -> b istiqaməti: Vector3(dx/d, dz/d, d)
static func _unit(a: Vector2, b: Vector2) -> Vector3:
	var d := a.distance_to(b)
	return Vector3((b.x - a.x) / d, (b.y - a.y) / d, d)


## Sınıq xətti dönmə nöqtələrində dairəvi qövslə yumşaldır (relsin əyriliyi).
static func smooth(pts: PackedVector2Array, t: float = 4.0, step: float = 0.7) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for k in range(1, pts.size() - 1):
		var p0 := pts[k - 1]
		var p1 := pts[k]
		var p2 := pts[k + 1]
		var u := _unit(p0, p1)
		var w := _unit(p1, p2)
		var cross := u.x * w.y - u.y * w.x
		var dot := u.x * w.x + u.y * w.y
		var th := atan2(absf(cross), dot)
		if th < 1e-3:
			out.append(p1)
			continue
		var tt := minf(t, minf(u.z * 0.5, w.z * 0.5))
		var r := tt / tan(th / 2.0)
		var sg := 1.0 if cross > 0.0 else -1.0
		var ax := p1.x - u.x * tt
		var az := p1.y - u.y * tt
		var nx := -u.y * sg
		var nz := u.x * sg
		var n := maxi(2, int(r * th / step))
		for q in range(n + 1):
			var ph := th * float(q) / float(n)
			out.append(Vector2(
				ax + r * sin(ph) * u.x + r * (1.0 - cos(ph)) * nx,
				az + r * sin(ph) * u.y + r * (1.0 - cos(ph)) * nz))
	out.append(pts[pts.size() - 1])
	var res := PackedVector2Array([out[0]])
	for q in range(1, out.size()):
		if out[q].distance_to(res[res.size() - 1]) > 1e-6:
			res.append(out[q])
	return res


## Yolu z = zmax nöqtəsində kəsir (tramvayın dayanacağı).
static func cut(p: PackedVector2Array, zmax: float) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	for k in range(1, p.size()):
		var q := p[k]
		if q.y >= zmax:
			var a := out[out.size() - 1]
			var f := 0.0
			if q.y != a.y:
				f = (zmax - a.y) / (q.y - a.y)
			out.append(Vector2(a.x + (q.x - a.x) * f, zmax))
			return out
		out.append(q)
	return out


## Xam (iti bucaqlı) yol. s: ScenarioData. act=true: oyunçu müdaxilə edib.
## Keçid yolu uzadılıb ki, döngə yumşaq olsun.
static func raw_route(s, act: bool, start_z: float) -> PackedVector2Array:
	var r := RIGHT
	if act:
		match int(s.route_act):
			1:  # BRANCH: sağdakı budaq yol
				return PackedVector2Array([Vector2(0, start_z), Vector2(0, 0), Vector2(6 * r, 16), Vector2(6 * r, 80)])
			2:  # LOOP: dövrə yol, əsas yola qayıdır
				return PackedVector2Array([Vector2(0, start_z), Vector2(0, 0), Vector2(5 * r, 10),
					Vector2(5 * r, 21), Vector2(0, 29), Vector2(0, 80)])
	return PackedVector2Array([Vector2(0, start_z), Vector2(0, 80)])


## Tramvayın gedəcəyi yumşaldılmış və dayanacaqda kəsilmiş yol.
## extra: toqquşma nöqtəsindən sonra əyləc yolu (m, z boyunca).
static func route(s, act: bool, start_z: float, extra: float = 0.0) -> PackedVector2Array:
	var endz: float = s.stop_z_act if act else s.stop_z_idle
	return cut(smooth(raw_route(s, act, start_z)), endz + extra)


## Relsin çəkilməsi üçün yumşaldılmış, kəsilməmiş yol.
## Dövrə yolu əsas yola qayıdan yerdə bitir (sonrası əsas yolun özüdür, ikinci rels çəkilmir).
static func visual_route(s, act: bool, start_z: float) -> PackedVector2Array:
	var p := smooth(raw_route(s, act, start_z))
	if act and int(s.route_act) == 2:
		var out := PackedVector2Array()
		for q in p:
			out.append(q)
			if q.y > 22.0 and absf(q.x) < 0.01:
				break
		return out
	return p


static func seglen(p: PackedVector2Array) -> float:
	var total := 0.0
	for k in range(1, p.size()):
		total += p[k].distance_to(p[k - 1])
	return total


## Yolun s məsafəsindəki nöqtə. Qaytarır: Vector3(x, istiqamət_radian, z).
## istiqamət = atan2(dx, dz): Node3D.rotation.y üçün birbaşa yararlıdır (model +Z-ə baxır).
## s < 0: başlanğıcdan əvvəl (tramvayın arxası) düz xətlə davam edir.
static func pos_at(p: PackedVector2Array, s: float) -> Vector3:
	if s < 0.0:
		var dx0 := p[1].x - p[0].x
		var dz0 := p[1].y - p[0].y
		var d0 := Vector2(dx0, dz0).length()
		return Vector3(p[0].x + dx0 / d0 * s, atan2(dx0, dz0), p[0].y + dz0 / d0 * s)
	var rem := s
	for k in range(1, p.size()):
		var dx := p[k].x - p[k - 1].x
		var dz := p[k].y - p[k - 1].y
		var d := Vector2(dx, dz).length()
		if rem <= d or k == p.size() - 1:
			var f := minf(1.0, rem / d)
			return Vector3(p[k - 1].x + dx * f, atan2(dx, dz), p[k - 1].y + dz * f)
		rem -= d
	var last := p[p.size() - 1]
	return Vector3(last.x, 0.0, last.y)
