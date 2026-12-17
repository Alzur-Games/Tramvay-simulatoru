extends Control
## Nəticə ekranı: qərar mətni, iki Sİ-nin mühakiməsi və uyğunluq hesabı.
## 2026-12-17: refleksiya sualı ("Bu qərarı niyə verdin?") və cavab düymələri istifadəçinin qərarı ilə silindi.
## Panel sol-aşağıda durur ki, qəza səhnəsini örtməsin; hündürlüyü mətnə görə yuxarı doğru böyüyür.
## Sağ-aşağıda: Yenidən / Növbəti ssenari / Menyu. game.gd show_result / hide_result çağırır.

const PANEL_COLOR := Color(0.03, 0.05, 0.08, 0.82)
const GREEN := Color("#3ac45a")
const BLUE := Color("#2f6df0")
const GRAY := Color(0.20, 0.24, 0.30)

var _gm: Node
var _msg: Label
var _judges: Label
var _score: Label
var _hint: Label
var _panel: PanelContainer
var _btns: HBoxContainer


func _ready() -> void:
	_gm = get_node("/root/GameManager")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_COLOR
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	# Sol-aşağı küncə bağlıdır, hündürlük mətnə görə YUXARI böyüyür (alt sətirlə üst-üstə düşmür)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# 2026-12-17 responsiv: panelin altı düymə sırasından yuxarıdadır (dar ekranda üst-üstə düşmürdü), eni ekrana sığır (_layout)
	_panel.offset_left = 20
	_panel.offset_right = 1000
	_panel.offset_top = -170
	_panel.offset_bottom = -170

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)

	_msg = _label(28, Color.WHITE)
	_judges = _label(22, Color(0.88, 0.91, 0.94))
	_score = _label(22, Color("#ffcf3a"))
	for l in [_msg, _judges, _score]:
		box.add_child(l)

	_hint = _label(20, Color(0.86, 0.9, 0.95))
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint.text = "ENTER — yenidən     N — növbəti     M — menyu     1–4 — başqa ssenari     ESC — çıxış"
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0, 0, 0, 0.45)
	hsb.set_corner_radius_all(10)
	hsb.content_margin_left = 14
	hsb.content_margin_right = 14
	hsb.content_margin_top = 6
	hsb.content_margin_bottom = 6
	_hint.add_theme_stylebox_override("normal", hsb)
	add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 30
	_hint.offset_top = -62
	_hint.offset_bottom = -22
	_hint.offset_right = 30 + _hint.get_minimum_size().x

	_btns = HBoxContainer.new()
	_btns.add_theme_constant_override("separation", 14)
	_btns.alignment = BoxContainer.ALIGNMENT_END
	add_child(_btns)
	_btns.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btns.offset_left = -900
	_btns.offset_right = -40
	_btns.offset_top = -152
	_btns.offset_bottom = -72
	var again := _button("Yenidən", 28, GREEN)
	again.custom_minimum_size = Vector2(230, 80)
	again.pressed.connect(func(): _gm.start_run())
	var nxt := _button("Növbəti ssenari", 28, BLUE)
	nxt.custom_minimum_size = Vector2(290, 80)
	nxt.pressed.connect(_next)
	var menu := _button("Menyu", 28, GRAY)
	menu.custom_minimum_size = Vector2(200, 80)
	menu.pressed.connect(_menu)
	for b in [menu, nxt, again]:
		_btns.add_child(b)
	visible = false
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var w := get_viewport_rect().size.x
	_panel.offset_right = 20.0 + minf(980.0, w - 40.0)


func show_result(msg: String, judges: String, score: String) -> void:
	_msg.text = msg
	_judges.text = judges
	_score.text = score
	visible = true


func hide_result() -> void:
	visible = false


func _next() -> void:
	_gm.select_scenario((int(_gm.current) + 1) % _gm.scenarios.size())
	_gm.start_run()


func _menu() -> void:
	_gm.select_scenario(int(_gm.current))


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_N:
		_next()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_M:
		_menu()
		get_viewport().set_input_as_handled()


func _label(font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, font_px: int, base: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # SPACE/ENTER düyməni ikinci dəfə işə salmasın
	b.add_theme_font_size_override("font_size", font_px)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		match st:
			"normal": sb.bg_color = base
			"hover": sb.bg_color = base.lightened(0.15)
			_: sb.bg_color = base.darkened(0.2)
		sb.set_corner_radius_all(12)
		b.add_theme_stylebox_override(st, sb)
	return b
