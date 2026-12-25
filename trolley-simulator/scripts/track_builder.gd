extends RefCounted
## Rels: yaş daş ballast zolağı (street.gdshader, çınqıl teksturası), şpallar, rels profili (altlıq + gövdə + baş),
## strelka dilləri və frog (junction).
## pts: PathUtil-in (x, z) nöqtələri.

const Gfx := preload("res://scripts/gfx.gd")
const RAIL_GAUGE_HALF := 0.72   # relslərin oxu arası yarım məsafə (m)
const RAIL_BASE := 0.09         # rels altlığının hündürlüyü (şpalın üstü)
const RAIL_TOP := 0.16          # rels başının üstü (tramvay buradan hesablanır, dəyişdirmə)

static var _ballast_mat: Material = null
static var _rail_prof := PackedVector2Array()


## Yol boyunca yastı lent: half_w yarım en, y hündürlük, offset yanal sürüşmə.
static func ribbon(pts: PackedVector2Array, half_w: float, y: float, color: Color,
		offset: float = 0.0, rough: float = 0.9, metal: float = 0.0) -> MeshInstance3D:
	var n := pts.size()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in n:
		var t: Vector2
		if i == 0:
			t = pts[1] - pts[0]
		elif i == n - 1:
			t = pts[n - 1] - pts[n - 2]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var side := Vector2(-t.y, t.x)
		var c := pts[i] + side * offset
		left.append(Vector3(c.x - side.x * half_w, y, c.y - side.y * half_w))
		right.append(Vector3(c.x + side.x * half_w, y, c.y + side.y * half_w))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in n - 1:
		st.add_vertex(left[i])
		st.add_vertex(right[i])
		st.add_vertex(right[i + 1])
		st.add_vertex(left[i])
		st.add_vertex(right[i + 1])
		st.add_vertex(left[i + 1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # sarğı istiqaməti fərq etməsin
	mi.material_override = m
	return mi


static func _tangent(pts: PackedVector2Array, i: int) -> Vector2:
	var n := pts.size()
	var t: Vector2
	if i == 0:
		t = pts[1] - pts[0]
	elif i == n - 1:
		t = pts[n - 1] - pts[n - 2]
	else:
		t = pts[i + 1] - pts[i - 1]
	return t.normalized()


static func _steel(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


## Ballast materialı: çınqıl teksturası. Yaşlıq cari əhvala görə hər çağırışda yenilənir (material paylaşılır).
static func _ballast_material() -> Material:
	var gs := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameSettings")
	var mood: int = int(gs.mood) if gs != null else 1
	if _ballast_mat == null:
		_ballast_mat = Gfx.street("gravel", mood)
	(_ballast_mat as ShaderMaterial).set_shader_parameter("wetness", float(Gfx.WET[mood]) * 0.2)
	return _ballast_mat


## Ballast lenti: ribbon ilə eyni həndəsə, amma üzlər yuxarıya baxır (Godot: saat əqrəbi istiqaməti ön üzdür),
## çünki street shader-i dünya xz koordinatından istifadə edir.
static func ballast(pts: PackedVector2Array, half_w: float, y: float) -> MeshInstance3D:
	var n := pts.size()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in n:
		var t := _tangent(pts, i)
		var side := Vector2(-t.y, t.x)
		left.append(Vector3(pts[i].x - side.x * half_w, y, pts[i].y - side.y * half_w))
		right.append(Vector3(pts[i].x + side.x * half_w, y, pts[i].y + side.y * half_w))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in n - 1:
		st.add_vertex(left[i])
		st.add_vertex(right[i + 1])
		st.add_vertex(right[i])
		st.add_vertex(left[i])
		st.add_vertex(left[i + 1])
		st.add_vertex(right[i + 1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _ballast_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Şpallar: yol boyu hər `spacing` metrdən bir, relslərə perpendikulyar tünd taxta zolaq (tək MultiMesh).
## others: digər yolların nöqtələri; mərkəz xətləri 1.3 m-dən yaxındırsa (strelka) bu yolun şpalı qoyulmur (üst-üstə düşmə).
static func sleepers(pts: PackedVector2Array, spacing: float = 0.75, y_off: float = 0.0, others: Array = []) -> MultiMeshInstance3D:
	var xfs: Array = []
	var carry := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var seg := a.distance_to(b)
		if seg < 0.000001:
			continue
		var d := (b - a) / seg
		var yaw := atan2(d.x, d.y)   # qutu lokal +Z-i yol istiqamətinə düşür, X oxu relslərin eni boyunca
		var s := carry
		while s < seg:
			var p := a + d * s
			# üstü 0.09 (rels altlığı), ballast (0.03) üstündən 6 sm qalxır
			if _dist_to(p, others) > 1.3:
				# hər şpal azca fərqli: bucaq, sürüşmə (tam eyni taxtalar süni görünür)
				var h := fposmod(sin(p.y * 12.9898 + p.x * 4.1) * 437.58, 1.0)
				xfs.append(Transform3D(Basis(Vector3.UP, yaw + (h - 0.5) * 0.03), Vector3(p.x + (h - 0.5) * 0.05, 0.04 + y_off, p.y)))
			s += spacing
		carry = s - seg
	var bm := BoxMesh.new()
	bm.size = Vector3(2.3, 0.1, 0.22)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#4a4139")
	m.albedo_texture = Gfx.tex("plaster_alb.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.9, 0.9, 3.0)
	m.roughness = 0.92
	bm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## Rels kəsiyi (u: yanal, h: altlıqdan hündürlük), (u,h) müstəvisində saat əqrəbinin əksinə, 0,07 m hündür.
## Altlıq, gövdə, başın alt maili və küncləri çevrilmiş üst.
static func _rail_profile() -> PackedVector2Array:
	if _rail_prof.is_empty():
		_rail_prof = PackedVector2Array([
			Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.01), Vector2(0.016, 0.017),
			Vector2(0.016, 0.04), Vector2(0.04, 0.046), Vector2(0.04, 0.062), Vector2(0.032, 0.07),
			Vector2(-0.032, 0.07), Vector2(-0.04, 0.062), Vector2(-0.04, 0.046), Vector2(-0.016, 0.04),
			Vector2(-0.016, 0.017), Vector2(-0.07, 0.01)])
	return _rail_prof


static func _tongue_profile() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-0.04, 0.0), Vector2(0.04, 0.0), Vector2(0.04, 0.022),
		Vector2(0.032, 0.03), Vector2(-0.032, 0.03), Vector2(-0.04, 0.022)])


## Profili yol boyunca sürüşdürür (üzlər xaricə baxır, saat əqrəbi = ön üz).
## taper_len > 0: ilk taper_len metrdə eni 12 %-dən 100 %-ə qədər artır (strelka dili).
static func _extrude(pts: PackedVector2Array, offset: float, prof: PackedVector2Array, y_base: float,
		mat: Material, taper_len: float = 0.0, skip_bottom: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var n := pts.size()
	var np := prof.size()
	if n < 2:
		return mi
	var rings: Array = []
	var sides: Array = []
	var acc := 0.0
	for i in n:
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		var t := _tangent(pts, i)
		var side := Vector2(-t.y, t.x)
		var c := pts[i] + side * offset
		var k := 1.0
		if taper_len > 0.0:
			k = lerpf(0.12, 1.0, clampf(acc / taper_len, 0.0, 1.0))
		var r := PackedVector3Array()
		for j in np:
			var q := prof[j]
			r.append(Vector3(c.x + side.x * q.x * k, y_base + q.y, c.y + side.y * q.x * k))
		rings.append(r)
		sides.append(side)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n - 1:
		var s0: Vector2 = sides[i]
		var s1: Vector2 = sides[i + 1]
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		for j in np:
			if skip_bottom and j == 0:
				continue
			var j2 := (j + 1) % np
			var du := prof[j2].x - prof[j].x
			var dy := prof[j2].y - prof[j].y
			var nn := Vector2(dy, -du).normalized()
			var n0 := Vector3(s0.x * nn.x, nn.y, s0.y * nn.x)
			var n1 := Vector3(s1.x * nn.x, nn.y, s1.y * nn.x)
			st.set_normal(n0)
			st.add_vertex(r0[j])
			st.set_normal(n0)
			st.add_vertex(r0[j2])
			st.set_normal(n1)
			st.add_vertex(r1[j])
			st.set_normal(n0)
			st.add_vertex(r0[j2])
			st.set_normal(n1)
			st.add_vertex(r1[j2])
			st.set_normal(n1)
			st.add_vertex(r1[j])
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func rail(pts: PackedVector2Array, offset: float, y_off: float = 0.0) -> MeshInstance3D:
	return _extrude(pts, offset, _rail_profile(), RAIL_BASE + y_off, _rail_material())


## Nöqtənin digər yolların mərkəz xəttinə ən qısa məsafəsi (yoxdursa böyük ədəd).
static func _dist_to(p: Vector2, others: Array) -> float:
	var best := 1000.0
	for line in others:
		var l: PackedVector2Array = line
		for i in range(1, l.size()):
			if minf(l[i].y, l[i - 1].y) > p.y + 3.0 or maxf(l[i].y, l[i - 1].y) < p.y - 3.0:
				continue
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[i - 1], l[i])))
	return best


## Uzun parçaları `step` m-lik hissələrə bölür (yalnız z aralığında; bordürün strelkada dəqiq kəsilməsi üçün).
static func _resample(pts: PackedVector2Array, step: float, z0: float, z1: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		if b.y > z0 and a.y < z1:
			var n := int(ceil(a.distance_to(b) / step))
			for k in range(1, n):
				out.append(a.lerp(b, float(k) / float(n)))
		out.append(b)
	return out


const BED_HALF := 1.62      # çınqıl yatağının yarım eni
const BED_Y := 0.062        # çınqılın üstü (şpal 0.09: 3 sm qabarır)

## Yatağın iki kənarında alçaq qranit bordür; digər yolun yatağına girən hissələr buraxılır (strelka açıq qalır).
static func bed_kerbs(pts: PackedVector2Array, others: Array) -> Node3D:
	var root := Node3D.new()
	var fine := _resample(pts, 0.4, -12.0, 60.0)
	var prof := PackedVector2Array([Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.085), Vector2(0.055, 0.1), Vector2(-0.055, 0.1), Vector2(-0.07, 0.085)])
	for side in [-1.0, 1.0]:
		var run := PackedVector2Array()
		for i in fine.size():
			var t := _tangent(fine, i)
			var q: Vector2 = fine[i] + Vector2(-t.y, t.x) * side * (BED_HALF + 0.07)
			var ok: bool = others.is_empty() or _dist_to(q, others) > BED_HALF + 0.12
			if ok:
				run.append(fine[i])
			if (not ok or i == fine.size() - 1) and run.size() > 1:
				root.add_child(_extrude(run, side * (BED_HALF + 0.07), prof, 0.0, Gfx.street("curb", _mood())))
			if not ok:
				run = PackedVector2Array()
	return root


static func _mood() -> int:
	var gs := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameSettings")
	return int(gs.mood) if gs != null else 1


static var _rail_mat: ShaderMaterial = null
static func _rail_material() -> ShaderMaterial:
	if _rail_mat == null:   # uzaqda bir pikseldən nazikləşəndə titrəmir (thin.gdshader)
		_rail_mat = Gfx.mat("thin", {"color": Color("#9aa0a8"), "back": Color("#5d5750"), "rough": 0.32, "metal": 0.85, "width": 0.08, "flat_only": true})
	return _rail_mat


## Çınqıl yatağı + bordür + şpallar + iki rels. y_off: üst-üstə düşən yollarda z-mübarizəsinin qarşısını alır.
## others: eyni səhnədəki digər yollar (strelkada bordür və şpallar kəsişməsin).
static func build_track(pts: PackedVector2Array, y_off: float = 0.0, others: Array = []) -> Node3D:
	var root := Node3D.new()
	root.add_child(ballast(pts, BED_HALF, BED_Y + y_off))
	root.add_child(bed_kerbs(pts, others))
	root.add_child(sleepers(pts, 0.75, y_off, others if y_off > 0.0 else []))
	root.add_child(rail(pts, RAIL_GAUGE_HALF, y_off))
	root.add_child(rail(pts, -RAIL_GAUGE_HALF, y_off))
	return root


## Piyada keçidində yol döşəməsi: relslərin arasında və yanlarında rezin lövhələr (adamlar şpalların üstündən keçməsin).
static func crossing_panels(x: float, z: float, half_len: float = 1.7) -> Node3D:
	var root := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#2c2c2d")
	m.roughness = 0.85
	for cfg in [[0.0, 1.26], [-1.21, 0.82], [1.21, 0.82]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(cfg[1], 0.15, half_len * 2.0)
		mi.mesh = bm
		mi.material_override = m
		mi.position = Vector3(x + float(cfg[0]), 0.072, z)
		root.add_child(mi)
	return root


# ---------- Strelka: dillər, çarpaz çubuq, frog ----------

static func _head_of(pts: PackedVector2Array, length: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var acc := 0.0
	for i in pts.size():
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		out.append(pts[i])
		if acc >= length:
			break
	return out


static func _offset_line(pts: PackedVector2Array, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var t := _tangent(pts, i)
		out.append(pts[i] + Vector2(-t.y, t.x) * offset)
	return out


## İki parçanın kəsişmə nöqtəsi; yoxdursa Vector2.INF.
static func _seg_hit(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Vector2:
	var r := b - a
	var s := d - c
	var den := r.cross(s)
	if absf(den) < 0.0000001:
		return Vector2.INF
	var ca := c - a
	var tt := ca.cross(s) / den
	var uu := ca.cross(r) / den
	if tt >= 0.0 and tt <= 1.0 and uu >= 0.0 and uu <= 1.0:
		return a + r * tt
	return Vector2.INF


## Budaq yolun ayrılma nöqtəsində: hər iki budaq relsində nazikləşən parlaq strelka dili,
## çarpaz çubuq və budaq relsinin əsas yolun relsini kəsdiyi yerdə frog.
## main_pts: əsas yol, branch_pts: budaq yolun ayrılma nöqtəsindən sonrakı hissəsi (eyni y_off ilə çəkilir).
static func junction(main_pts: PackedVector2Array, branch_pts: PackedVector2Array, y_off: float = 0.005) -> Node3D:
	var root := Node3D.new()
	root.name = "Junction"
	if branch_pts.size() < 3 or main_pts.size() < 2:
		return root
	var offs: Array[float] = [-RAIL_GAUGE_HALF, RAIL_GAUGE_HALF]

	# 1) Strelka dilləri: rels başının üstündə 2 mm qalxan, 2,8 m uzunluqda nazikdən enliyə
	var tongue_mat := _steel(Color("#c9cdd3"), 0.22, 0.9)
	var head := _head_of(branch_pts, 2.8)
	var tongues := Node3D.new()   # game.gd qol çəkiləndə bu node-u yana sürüşdürür (strelka çevrilir)
	tongues.name = "Tongues"
	root.add_child(tongues)
	for o in offs:
		tongues.add_child(_extrude(head, o, _tongue_profile(), RAIL_TOP - 0.03 + y_off + 0.002, tongue_mat, 2.8))

	# 2) Çarpaz çubuq (dillərin bağlayıcısı), ayrılmadan 1,6 m sonra
	var run := 0.0
	for i in range(1, branch_pts.size()):
		run += branch_pts[i].distance_to(branch_pts[i - 1])
		if run >= 1.6:
			var t := _tangent(branch_pts, i)
			var rod_mesh := BoxMesh.new()
			rod_mesh.size = Vector3(1.56, 0.02, 0.05)
			var rod := MeshInstance3D.new()
			rod.mesh = rod_mesh
			rod.material_override = _steel(Color("#4a4e54"), 0.5, 0.6)
			rod.transform = Transform3D(Basis(Vector3.UP, atan2(t.x, t.y)),
					Vector3(branch_pts[i].x, RAIL_BASE + 0.035 + y_off, branch_pts[i].y))
			rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tongues.add_child(rod)
			break

	# 3) Frog: budaq relsinin əsas yolun əks tərəfdəki relsini ilk kəsdiyi nöqtə
	var bwin := _head_of(branch_pts, 45.0)
	var mwin := main_pts
	var best_arc := INF
	var best_p := Vector2.INF
	var best_d := Vector2.ZERO
	if mwin.size() >= 2:
		for bo in offs:
			var bl := _offset_line(bwin, bo)
			var ml := _offset_line(mwin, -bo)
			var arc := 0.0
			for i in range(1, bl.size()):
				arc += bl[i].distance_to(bl[i - 1])
				if arc < 2.0 or arc >= best_arc:
					continue
				for j in range(1, ml.size()):
					if minf(ml[j].y, ml[j - 1].y) > bl[i].y + 8.0 or maxf(ml[j].y, ml[j - 1].y) < bl[i].y - 8.0:
						continue   # bu hissə branch segmentindən z-də uzaqdadır
					var hit := _seg_hit(bl[i - 1], bl[i], ml[j - 1], ml[j])
					if hit == Vector2.INF:
						continue
					var d1 := (bl[i] - bl[i - 1]).normalized()
					var d2 := (ml[j] - ml[j - 1]).normalized()
					if absf(d1.cross(d2)) < 0.04:
						continue
					best_arc = arc
					best_p = hit
					best_d = (d1 + d2 * signf(d1.dot(d2))).normalized()
					break
	if best_p != Vector2.INF:
		var frog_mesh := BoxMesh.new()
		frog_mesh.size = Vector3(0.17, 0.02, 1.2)
		var frog := MeshInstance3D.new()
		frog.mesh = frog_mesh
		frog.material_override = _steel(Color("#585d64"), 0.45, 0.75)
		frog.transform = Transform3D(Basis(Vector3.UP, atan2(best_d.x, best_d.y)),
				Vector3(best_p.x, RAIL_TOP + y_off - 0.006, best_p.y))
		frog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(frog)
	return root
