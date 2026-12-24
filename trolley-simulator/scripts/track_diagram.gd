extends Control
## Yol sxemi (v1.3.0): hər ssenarinin öz rels planı. Menyuda, qaçışda (canlı) və nəticədə eyni sxem işlənir.
## Soldan sağa: tramvayın gəldiyi yol, strelka / körpü, adamlar. Məsafələr oyundakı z koordinatı ilə mütənasibdir.

const Kit := preload("res://scripts/ui_kit.gd")
const Z0 := -62.0
const Z1 := 50.0

var scn = null                 # ScenarioData
var tram_z := -52.0
var acted := false
var decided := false           # qərar verilib və ya vaxt bitib: seçilməyən yol solğunlaşır
var over := false              # toqquşmadan sonra: vurulanlar boş kontur olur
var live := false              # qaçışda: qərar nöqtəsinə qədər qalan yol vurğulanır
var ink := Color.BLACK


func setup(s) -> void:
	scn = s
	acted = false
	decided = false
	over = false
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _x(z: float) -> float:
	return remap(z, Z0, Z1, 0.0, size.x)


func _draw() -> void:
	if scn == null:
		return
	var h := size.y
	var u := h / 100.0                                   # 100 vahid = hündürlük
	var y0 := h * (0.84 if int(scn.route_act) == 3 else 0.42)      # əsas yolun y-i
	var y1 := h * 0.86                                   # yan yolun y-i
	var faint := Color(ink, 0.22)
	var main_c := faint if decided and acted and int(scn.route_act) != 3 else ink
	var side_c := ink if not decided or acted else faint
	var rt := int(scn.route_act)
	var w := 7.0 * u
	var five_x := _x(33.0)
	var main_end := size.x

	# --- yollar ---
	var side := PackedVector2Array()
	if rt == 1:
		side = PackedVector2Array([Vector2(_x(0.0), y0), Vector2(_x(12.0), y1), Vector2(size.x, y1)])
	elif rt == 2:
		side = PackedVector2Array([Vector2(_x(-6.0), y0), Vector2(_x(3.0), y1), Vector2(_x(16.0), y1), Vector2(_x(24.0), y0)])
	if not side.is_empty():
		draw_polyline(side, side_c, w, true)
		for p in [side[1]] + ([side[2]] if rt == 2 else []):
			draw_circle(p, w * 0.5, side_c)
	var split := _x(0.0 if rt == 1 else -6.0)
	if rt == 1 or rt == 2:
		draw_line(Vector2(0, y0), Vector2(split, y0), ink, w, true)
		draw_line(Vector2(split, y0), Vector2(main_end, y0), main_c, w, true)
		draw_circle(Vector2(split, y0), 8.0 * u, ink)
		draw_circle(Vector2(split, y0), 4.2 * u, Kit.WHITE)
	else:
		draw_line(Vector2(0, y0), Vector2(main_end, y0), ink, w, true)

	# --- qərar vaxtı: tramvaydan qərar nöqtəsinə qədər sarı xətt ---
	var tx := _x(clampf(tram_z, Z0 + 9.0, Z1 - 1.0))
	if live and not decided:
		var dx := _x(float(scn.dl))
		if dx > tx:
			draw_line(Vector2(tx, y0), Vector2(dx, y0), Kit.YELLOW, w * 0.55, true)

	# --- körpü ---
	if rt == 3:
		var bx := _x(13.0)
		var dy := h * 0.40                                  # göyərtənin üstü
		for e in [-1.0, 1.0]:
			draw_line(Vector2(bx + e * 24.0 * u, dy), Vector2(bx + e * 24.0 * u, h * 0.92), ink, 5.0 * u)
		draw_rect(Rect2(bx - 34.0 * u, dy, 68.0 * u, 7.0 * u), ink)
		_person(Vector2(bx + 13.0 * u, dy), 34.0 * u, ink, false)          # itələyən (oyunçu)
		if acted and decided:
			_person(Vector2(bx - 9.0 * u, y0 - 3.5 * u), 24.0 * u, ink, over, true)
		else:
			_person(Vector2(bx - 10.0 * u, dy), 34.0 * u, ink, false, true)

	# --- adamlar ---
	var hit_five := over and not acted
	for i in 5:
		_person(Vector2(five_x + i * 13.5 * u, y0 - 4.5 * u), 30.0 * u, ink if not (decided and acted) or over else faint.lerp(ink, 0.5), hit_five)
	if rt == 1:
		_person(Vector2(_x(30.0), y1 - 4.5 * u), 30.0 * u, ink, over and acted)
	elif rt == 2:
		_person(Vector2(_x(12.0), y1 - 4.5 * u), 30.0 * u, ink, over and acted, true)

	# --- tramvay ---
	var pos := Vector2(tx, y0)
	if acted and decided and side.size() > 1 and tx > side[0].x:
		pos.y = y1
		for i in range(1, side.size()):
			if tx <= side[i].x:
				pos.y = lerpf(side[i - 1].y, side[i].y, (tx - side[i - 1].x) / maxf(1.0, side[i].x - side[i - 1].x))
				break
	_tram(pos, u)


## Tramvay: sağa baxan sarı gövdə (qabağı maili), qara pəncərə zolağı.
func _tram(p: Vector2, u: float) -> void:
	var l := 46.0 * u
	var t := 24.0 * u
	var y := p.y - t * 0.5
	var pts := PackedVector2Array([Vector2(p.x - l, y), Vector2(p.x - 6.0 * u, y), Vector2(p.x, y + t * 0.55), Vector2(p.x, y + t), Vector2(p.x - l, y + t)])
	draw_colored_polygon(pts, Kit.YELLOW)
	pts.append(pts[0])
	draw_polyline(pts, Color.BLACK, 3.0 * u, true)
	for i in 3:
		draw_rect(Rect2(p.x - l + (5.0 + i * 12.5) * u, y + 5.5 * u, 9.5 * u, 7.5 * u), Color.BLACK)


## Adam işarəsi (ayaqları p nöqtəsində). fallen: yalnız kontur (həlak olub). wide: iri bədənli.
func _person(p: Vector2, hgt: float, c: Color, fallen: bool, wide: bool = false) -> void:
	var r := hgt * 0.17
	var bw := hgt * (0.46 if wide else 0.32)
	var head := p + Vector2(0, -hgt + r)
	var body := Rect2(p.x - bw * 0.5, p.y - hgt + r * 2.25, bw, hgt - r * 2.25)
	if fallen:
		draw_arc(head, r * 0.86, 0, TAU, 20, Kit.RED, hgt * 0.07, true)
		draw_rect(body.grow(-hgt * 0.035), Kit.RED, false, hgt * 0.07, true)
	else:
		draw_circle(head, r, c)
		var sb := Kit.box(c, int(bw * 0.38))
		sb.corner_radius_bottom_left = int(bw * 0.12)
		sb.corner_radius_bottom_right = int(bw * 0.12)
		draw_style_box(sb, body)
