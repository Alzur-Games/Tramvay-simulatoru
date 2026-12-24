extends RefCounted
## Tramvay kontakt şəbəkəsi (2026-12-17, tam yoxlamadan sonra): küçənin iki kənarında dirəklər, küçəni keçən
## daşıyıcı (span) naqillər, hər rels yolunun üstündə kontakt naqili və asqılar.
## Kontakt naqili pantoqrafın başı hizasındadır (tram_real_head: 4.15 m), körpünün altından (4.85 m) keçir.
## Yollar: PathUtil-in (x, z) nöqtələri (Vector2.y = z).

const WIRE_Y := 4.17          # kontakt naqili (pantoqraf 4.15 m)
const SPAN_Y := 5.75          # küçəni keçən daşıyıcı naqil
const POLE_X := 8.35          # dirəklər səkidə, bordürün arxasında (yan yoldakı tramvayın eninə yer qalsın)
const POLE_H := 6.4
const POLE_STEP := 30.0
const BRIDGE_Z := 16.0        # city.gd BRIDGE_Z: körpü dayaqlarının yanına dirək qoyulmur
const BRIDGE_CLEAR := 7.0

static var _mat_wire: StandardMaterial3D = null
static var _mat_pole: StandardMaterial3D = null


static func _mats() -> void:
	if _mat_wire != null:
		return
	_mat_wire = StandardMaterial3D.new()
	_mat_wire.albedo_color = Color("#2b2b2d")
	_mat_wire.metallic = 0.6
	_mat_wire.roughness = 0.45
	_mat_wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_pole = StandardMaterial3D.new()
	_mat_pole.albedo_color = Color("#3d4247")
	_mat_pole.metallic = 0.5
	_mat_pole.roughness = 0.55


## Naqil: polyline boyunca kəsişən iki ensiz lent (üfüqi + şaquli): istənilən bucaqdan nazik xətt kimi görünür.
static func _wire(st: SurfaceTool, pts: PackedVector3Array, w: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP)
		if side.length() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized() * w * 0.5
		var up := side.cross(d).normalized() * w * 0.5
		for off in [side, up]:
			st.add_vertex(a - off); st.add_vertex(a + off); st.add_vertex(b + off)
			st.add_vertex(a - off); st.add_vertex(b + off); st.add_vertex(b - off)


static func _x_at(line: PackedVector2Array, z: float) -> float:
	var best := INF
	var bx := NAN
	for k in range(1, line.size()):
		var a := line[k - 1]
		var b := line[k]
		if (z - a.y) * (z - b.y) <= 0.0 and absf(b.y - a.y) > 1e-4:
			var t := (z - a.y) / (b.y - a.y)
			var x := lerpf(a.x, b.x, t)
			if absf(x) < best:
				best = absf(x)
				bx = x
	return bx


static func build(lines: Array, z_from: float, z_to: float) -> Node3D:
	_mats()
	var root := Node3D.new()
	root.name = "Catenary"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	# kontakt naqilləri
	for line in lines:
		var pts := PackedVector3Array()
		for p in line:
			pts.append(Vector3(p.x, WIRE_Y, p.y))
		if pts.size() >= 2:
			_wire(st, pts, 0.03)
	# daşıyıcı naqillər və asqılar
	var poles: Array = []
	var z := z_from
	while z <= z_to:
		if absf(z - BRIDGE_Z) > BRIDGE_CLEAR:
			var sag := PackedVector3Array()
			for i in 9:
				var x := lerpf(-POLE_X, POLE_X, i / 8.0)
				sag.append(Vector3(x, SPAN_Y - 0.25 * sin(PI * i / 8.0), z))
			_wire(st, sag, 0.026)
			for line in lines:
				var x := _x_at(line, z)
				if not is_nan(x):
					var top := SPAN_Y - 0.25 * sin(PI * (x + POLE_X) / (2.0 * POLE_X))
					_wire(st, PackedVector3Array([Vector3(x, top, z), Vector3(x, WIRE_Y, z)]), 0.014)
			poles.append(z)
		z += POLE_STEP
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat_wire
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# dirəklər (MultiMesh): gövdə + yuxarıda kiçik başlıq
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.11
	cyl.height = POLE_H
	cyl.radial_segments = 10
	cyl.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cyl
	mm.instance_count = poles.size() * 2
	var k := 0
	for pz in poles:
		for s in [-1.0, 1.0]:
			mm.set_instance_transform(k, Transform3D(Basis(), Vector3(s * POLE_X, POLE_H / 2.0, pz)))
			k += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat_pole
	root.add_child(mmi)
	return root
