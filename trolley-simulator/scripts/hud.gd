extends Control
## Ana ekran və qaçış HUD-u (v1.3.0, ui_kit.gd dili).
## Ana ekran: solda sarı dayanacaq lövhəsi (başlıq, xətt üzərində 4 dayanacaq = ssenari, Başla), sağ aşağıda seçilmiş ssenarinin
## yol sxemi və izahı. Qaçış: yuxarıda canlı yol sxemi + qalan saniyə, aşağıda qərar düyməsi.
## game.gd bu skriptin show_* / tick / set_* funksiyalarını çağırır.

const Kit := preload("res://scripts/ui_kit.gd")
const Diagram := preload("res://scripts/track_diagram.gd")

const PANEL_W := 600.0          # sarı lövhənin eni (menyu və nəticə)
const ROW_H := 92.0
const LINE_X := 84.0            # xəttin x-i (dayanacaq dairələrinin mərkəzi)

var _gm: Node
var _flash: ColorRect

# Ana ekran
var _menu: Control
var _rows: Array[Button] = []
var _row_box: Control
var _btn_play: Button
var _info: Panel
var _info_dia
var _info_title: Label
var _info_desc: Label

# Qaçış
var _run: Control
var _strip: Panel
var _time_box: Panel
var _time: Label
var _time_cap: Label
var _dia
var _btn_act: Button
var _banner_box: PanelContainer
var _banner: Label


## Menyunun xətti: 4 dayanacağı birləşdirən qalın şaquli xətt.
class RouteLine extends Control:
	var selected := 0
	var n := 4

	func _draw() -> void:
		var step := ROW_H
		var x := LINE_X
		draw_line(Vector2(x, step * 0.5), Vector2(x, step * (n - 0.5)), Color.BLACK, 12.0)
		for i in n:
			var c := Vector2(x, step * (i + 0.5))
			draw_circle(c, 29.0, Color.BLACK)
			draw_circle(c, 21.0, Kit.YELLOW if i == selected else Color.WHITE)
			var f := Kit.font(800)
			draw_string(f, c + Vector2(-20, 10), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 28, Color.BLACK)


var _line: RouteLine


func _ready() -> void:
	_gm = get_node("/root/GameManager")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_run()
	_build_menu()
	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if _flash.color.a > 0.0:
		# real vaxtla (yavaş çəkilişdə delta kiçikdir): ~0.2 s
		_flash.color.a = maxf(0.0, _flash.color.a - delta / maxf(Engine.time_scale, 0.001) * 1.6)


# ---------- Ana ekran ----------

func _build_menu() -> void:
	_menu = Control.new()
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var plate := Kit.panel(Kit.YELLOW)
	_menu.add_child(plate)
	Kit.place(plate, Control.PRESET_LEFT_WIDE, 0, 0, PANEL_W, 0)

	var title := Kit.label("Tramvay\nProblemi", 104, Kit.BLACK, 900)
	title.add_theme_constant_override("line_spacing", -26)
	plate.add_child(title)
	title.position = Vector2(52, 44)
	var sub := Kit.label("Etik seçim simulyatoru", 28, Kit.BLACK, 500)
	plate.add_child(sub)
	sub.position = Vector2(56, 286)

	_row_box = Control.new()
	_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_row_box)
	Kit.place(_row_box, Control.PRESET_TOP_WIDE, 0, 376, 0, 376 + ROW_H * 4)
	for i in _gm.scenarios.size():
		var s = _gm.scenarios[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_row_box.add_child(b)
		Kit.place(b, Control.PRESET_TOP_WIDE, 0, ROW_H * i, 0, ROW_H * (i + 1))
		var l := Kit.label(s.ad, 42, Kit.BLACK, 700)
		l.name = "Text"
		b.add_child(l)
		Kit.place(l, Control.PRESET_FULL_RECT, 146, 0, 0, 0)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.pressed.connect(func(): _gm.select_scenario(i))
		_rows.append(b)
	_line = RouteLine.new()
	_line.n = _rows.size()
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row_box.add_child(_line)
	_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_btn_play = Kit.button("Başla", 44, "solid", "Enter")
	plate.add_child(_btn_play)
	Kit.place(_btn_play, Control.PRESET_BOTTOM_WIDE, 52, -238, -52, -138)
	_btn_play.pressed.connect(func(): _gm.start_run())
	var set_b := Kit.button("Ayarlar", 28, "plain", "F2")
	plate.add_child(set_b)
	Kit.place(set_b, Control.PRESET_BOTTOM_LEFT, 56, -104, 256, -48)
	set_b.pressed.connect(_open_settings)
	var quit_b := Kit.button("Çıxış", 28, "plain", "Esc")
	plate.add_child(quit_b)
	Kit.place(quit_b, Control.PRESET_BOTTOM_LEFT, 320, -104, 500, -48)
	quit_b.pressed.connect(func(): get_tree().quit())

	# Seçilmiş ssenari: ağ lövhə, yol sxemi + izah
	_info = Kit.panel(Kit.WHITE, 6)
	_menu.add_child(_info)
	_info_dia = Diagram.new()
	_info.add_child(_info_dia)
	_info_title = Kit.label("", 38, Kit.BLACK, 800)
	_info.add_child(_info_title)
	_info_desc = Kit.label("", 27, Kit.BLACK, 500, true)
	_info.add_child(_info_desc)


## Ana ekran. names köhnə imza üçün saxlanılıb (istifadə olunmur). ready_ok=false: ssenari hələ hazır deyil.
func show_menu(s, _names: String, ready_ok: bool) -> void:
	_run.visible = false
	_banner_box.visible = false
	_menu.visible = true
	var cur := int(_gm.current)
	for i in _rows.size():
		var sel := i == cur
		var b := _rows[i]
		b.add_theme_stylebox_override("normal", Kit.box(Kit.BLACK if sel else Color(0, 0, 0, 0)))
		b.add_theme_stylebox_override("hover", Kit.box(Kit.BLACK if sel else Color(0, 0, 0, 0.12)))
		b.add_theme_stylebox_override("pressed", Kit.box(Kit.BLACK if sel else Color(0, 0, 0, 0.2)))
		(b.get_node("Text") as Label).add_theme_color_override("font_color", Kit.YELLOW if sel else Kit.BLACK)
	_line.selected = cur
	_line.queue_redraw()
	_info_dia.setup(s)
	_info_title.text = {1: "Yan yolda bir nəfər var", 2: "Körpüdə yanında bir adam var", 3: "Yan yol əsas yola qayıdır", 4: "Körpüdəki adam günahkardır"}.get(int(s.id), s.ad)
	_info_desc.text = " ".join(s.desc) if ready_ok else "Bu ssenari hələ hazır deyil."
	_btn_play.disabled = not ready_ok


func _open_settings() -> void:
	var sm := get_parent().get_node_or_null("SettingsMenu")
	if sm != null:
		sm.call("open_panel")


# ---------- Qaçış ----------

func _build_run() -> void:
	_run = Control.new()
	_run.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_run)
	_run.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_strip = Kit.panel(Kit.WHITE, 6)
	_run.add_child(_strip)
	_time_box = Kit.panel(Kit.YELLOW)
	var tb := Kit.box(Kit.YELLOW)
	tb.corner_radius_top_left = 6
	tb.corner_radius_bottom_left = 6
	_time_box.add_theme_stylebox_override("panel", tb)
	_strip.add_child(_time_box)
	Kit.place(_time_box, Control.PRESET_LEFT_WIDE, 0, 0, 176, 0)
	_time = Kit.label("", 72, Kit.BLACK, 800)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_box.add_child(_time)
	Kit.place(_time, Control.PRESET_TOP_WIDE, 0, 10, 0, 100)
	_time_cap = Kit.label("", 23, Kit.BLACK, 600)
	_time_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_box.add_child(_time_cap)
	Kit.place(_time_cap, Control.PRESET_BOTTOM_WIDE, 0, -46, 0, -14)
	_dia = Diagram.new()
	_dia.live = true
	_strip.add_child(_dia)
	Kit.place(_dia, Control.PRESET_FULL_RECT, 196, 14, -28, -14)

	_btn_act = Kit.button("Qolu çək", 46, "solid", "Space")
	_run.add_child(_btn_act)
	Kit.place(_btn_act, Control.PRESET_CENTER_BOTTOM, -270, -168, 270, -60)
	_btn_act.pressed.connect(func(): _gm.decide())

	_banner_box = PanelContainer.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.add_theme_stylebox_override("panel", Kit.box(Kit.BLACK, 6, 32, 12))
	_banner_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_banner_box)
	Kit.place(_banner_box, Control.PRESET_CENTER_TOP, 0, 208, 0, 276)
	_banner = Kit.label("", 40, Kit.WHITE, 700)
	_banner_box.add_child(_banner)
	_banner_box.visible = false


func show_run(s) -> void:
	_menu.visible = false
	_run.visible = true
	_banner_box.visible = false
	_dia.setup(s)
	Kit.set_text(_btn_act, "Qolu çək" if s.uses_lever else ("Günahkarı itələ" if s.guilty else "Adamı itələ"))
	_btn_act.visible = true


func show_result_state() -> void:
	_run.visible = false
	_banner_box.visible = false


## state: 0 = qərar gözlənilir, 1 = qərar verildi, 2 = vaxt bitdi.
func tick(state: int, rem: float, _frac: float, rt: float) -> void:
	_dia.decided = state != 0
	_dia.acted = state == 1
	_dia.over = _gm.crashed
	_btn_act.visible = state == 0
	if state == 0:
		_time.text = ("%.1f" % rem).replace(".", ",")
		_time_cap.text = "saniyə qalıb"
	elif state == 1:
		_time.text = ("%.1f" % rt).replace(".", ",")
		_time_cap.text = "saniyəyə qərar"
	else:
		_time.text = "0"
		_time_cap.text = "vaxt bitdi"


## Köhnə imza (sayğac paneli sxemlə əvəz olunub).
func set_counts(_five: int, _one: int) -> void:
	pass


func set_banner(text: String, color: Color = Color.WHITE) -> void:
	_banner.text = text
	_banner_box.visible = text != ""
	var red := color.is_equal_approx(Color.RED)
	_banner_box.add_theme_stylebox_override("panel", Kit.box(Kit.RED if red else Kit.BLACK, 6, 32, 12))
	_banner_box.size = Vector2.ZERO


func flash() -> void:
	_flash.color.a = 0.32


## Sxemdə tramvayın yeri. Qalan arqumentlər köhnə mini xəritə imzasındandır.
func set_minimap(_tx: float, tz: float, _five_w: Vector2, _one_w: Vector2, _has_one: bool) -> void:
	_dia.tram_z = tz
	_dia.queue_redraw()


## README kadrları / video üçün (köhnə F1 ipucu artıq yoxdur).
func hide_dev_hint() -> void:
	pass


# ---------- Düzülüş (canvas hündürlüyü 1080; eni ekranın nisbətinə görə dəyişir) ----------

func _layout() -> void:
	var w := get_viewport_rect().size.x
	var iw := minf(1080.0, w - PANEL_W - 96.0)
	var ih := 404.0 if iw > 860.0 else 452.0
	Kit.place(_info, Control.PRESET_BOTTOM_LEFT, PANEL_W + 48.0, -48.0 - ih, PANEL_W + 48.0 + iw, -48.0)
	Kit.place(_info_dia, Control.PRESET_TOP_WIDE, 36, 30, -36, 190)
	Kit.place(_info_title, Control.PRESET_TOP_WIDE, 40, 214, -40, 262)
	Kit.place(_info_desc, Control.PRESET_TOP_WIDE, 40, 270, -40, ih - 28.0)
	var sw := minf(1180.0, w - 96.0)
	Kit.place(_strip, Control.PRESET_CENTER_TOP, -sw * 0.5, 36, sw * 0.5, 184)
