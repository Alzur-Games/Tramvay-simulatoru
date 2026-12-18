extends Control
## Ayarlar paneli (7.4): Əhval, Keyfiyyət, Qrafika, Səs, Bağla (Ekran sırası 2026-12-18 çıxarıldı: oyun pəncərədə açılır). Yalnız MENU fazasında açılır.
## Ana ekrandakı "Ayarlar" düyməsi (hud.gd, open_panel) + F2 klavişi. Dəyişiklik dərhal GameSettings-ə yazılır;
## GameSettings.changed -> game.gd mühiti və şəhəri yenidən qurur. graphic_content panelə qoyulmur.
## Panel açıq olanda SPACE / ENTER / 1-4 / F1 oyuna çatmır, ESC paneli bağlayır (oyundan çıxmır).

const PANEL_COLOR := Color(0.03, 0.05, 0.08, 0.94)
const BLUE := Color("#2f6df0")
const GRAY := Color(0.18, 0.22, 0.28)
const MENU_PHASE := 0   # GameManager.Phase.MENU
## Düymə sırası -> GameSettings dəyəri: Əhval [Gün batımı = 1, Gündüz = 0, Gecə = 2], Keyfiyyət [Yüksək = 0, Aşağı = 1]
const MOOD_VALUES := [1, 0, 2]
const QUALITY_VALUES := [0, 1]
const RENDER_VALUES := ["forward_plus", "gl_compatibility"]   # Qrafika: Standart, Uyğunluq (oyun yenidən başlayır)
const BLOCKED := ["decide", "start", "sound_test", "scenario_1", "scenario_2", "scenario_3", "scenario_4"]

var _gm: Node
var _gs
var _dim: ColorRect
var _mood_btns: Array[Button] = []
var _qual_btns: Array[Button] = []
var _rend_btns: Array[Button] = []
var _vol: HSlider
var _vol_label: Label


func _ready() -> void:
	_gm = get_node("/root/GameManager")
	_gs = get_node("/root/GameSettings")
	if not InputMap.has_action("settings"):   # F2 (project.godot-a toxunmadan, kodla əlavə olunur)
		InputMap.add_action("settings")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F2
		InputMap.action_add_event("settings", ev)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Qaraldıcı örtük: açıq panelin arxasındakı HUD düymələrinə siçan çatmır
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.55)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_COLOR
	sb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	_dim.add_child(panel)
	_place(panel, Control.PRESET_CENTER, -380, -265, 380, 285)

	panel.add_child(_mk_label("Ayarlar", 40, Vector2(30, 18)))

	panel.add_child(_mk_label("Əhval", 28, Vector2(30, 112)))
	var mood_names := ["Gün batımı", "Gündüz", "Gecə"]
	for i in 3:
		var b := _mk_button(mood_names[i], 24, true)
		panel.add_child(b)
		b.position = Vector2(250 + i * 165, 100)
		b.size = Vector2(155, 52)
		b.pressed.connect(_on_mood.bind(i))
		_mood_btns.append(b)

	panel.add_child(_mk_label("Keyfiyyət", 28, Vector2(30, 202)))
	var qual_names := ["Yüksək", "Aşağı"]
	for i in 2:
		var b := _mk_button(qual_names[i], 24, true)
		panel.add_child(b)
		b.position = Vector2(250 + i * 190, 190)
		b.size = Vector2(180, 52)
		b.pressed.connect(_on_quality.bind(i))
		_qual_btns.append(b)

	panel.add_child(_mk_label("Qrafika", 28, Vector2(30, 292)))
	var rend_names := ["Standart", "Uyğunluq"]
	for i in 2:
		var b := _mk_button(rend_names[i], 24, true)
		panel.add_child(b)
		b.position = Vector2(250 + i * 190, 280)
		b.size = Vector2(180, 52)
		b.tooltip_text = "Uyğunluq: zəif və ya Intel videokartlar üçün (OpenGL). Oyun yenidən başlayır."
		b.pressed.connect(_on_renderer.bind(i))
		_rend_btns.append(b)

	panel.add_child(_mk_label("Səs", 28, Vector2(30, 388)))
	_vol = HSlider.new()
	_vol.min_value = 0.0
	_vol.max_value = 100.0
	_vol.step = 5.0
	_vol.focus_mode = Control.FOCUS_NONE
	panel.add_child(_vol)
	_vol.position = Vector2(250, 394)
	_vol.size = Vector2(280, 36)
	_vol.value_changed.connect(_on_volume)
	_vol_label = _mk_label("", 26, Vector2(550, 388))
	panel.add_child(_vol_label)

	var close_btn := _mk_button("Bağla (ESC)", 28, false, BLUE)
	panel.add_child(close_btn)
	close_btn.position = Vector2(250, 470)
	close_btn.size = Vector2(260, 60)
	close_btn.pressed.connect(close_panel)

	_gs.changed.connect(_refresh)
	_gm.phase_changed.connect(_on_phase)
	_on_phase(_gm.phase)
	_refresh()


func open_panel() -> void:
	if int(_gm.phase) != MENU_PHASE:
		return
	_refresh()
	_dim.visible = true


func close_panel() -> void:
	_dim.visible = false


func is_open() -> bool:
	return _dim.visible


func _on_phase(p) -> void:
	if int(p) != MENU_PHASE:
		close_panel()


func _on_mood(i: int) -> void:
	_gs.call("set_mood", MOOD_VALUES[i])


func _on_quality(i: int) -> void:
	_gs.call("set_quality", QUALITY_VALUES[i])


func _on_renderer(i: int) -> void:
	_gs.call("set_renderer", RENDER_VALUES[i])
	_refresh()


func _on_volume(v: float) -> void:
	_vol_label.text = "%d %%" % int(v)
	_gs.call("set_master_volume", v / 100.0)


## Düymələri və slayderi GameSettings-in cari vəziyyətinə uyğunlaşdırır (siqnal yaratmadan).
func _refresh() -> void:
	for i in 3:
		_mood_btns[i].set_pressed_no_signal(int(_gs.mood) == MOOD_VALUES[i])
	for i in 2:
		_qual_btns[i].set_pressed_no_signal(int(_gs.quality) == QUALITY_VALUES[i])
	var cur := RenderingServer.get_current_rendering_method()
	for i in 2:
		_rend_btns[i].set_pressed_no_signal(cur == RENDER_VALUES[i])
	_vol.set_value_no_signal(roundf(float(_gs.master_volume) * 100.0))
	_vol_label.text = "%d %%" % int(_vol.value)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("settings"):
		if _dim.visible:
			close_panel()
		else:
			open_panel()
		get_viewport().set_input_as_handled()
		return
	if not _dim.visible:
		return
	# Panel açıqdır: GameManager._unhandled_input oyunu başlatmasın / ssenari dəyişməsin
	if event.is_action_pressed("quit"):
		close_panel()
		get_viewport().set_input_as_handled()
		return
	for a in BLOCKED:
		if event.is_action_pressed(a):
			get_viewport().set_input_as_handled()
			return


# ---------- Köməkçilər ----------

func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


func _mk_label(text: String, font_px: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _mk_button(text: String, font_px: int, toggle: bool, base: Color = GRAY) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE   # SPACE/ENTER düyməni ikinci dəfə işə salmasın
	b.add_theme_font_size_override("font_size", font_px)
	var on := BLUE if toggle else base.darkened(0.2)
	_style(b, "normal", base)
	_style(b, "hover", base.lightened(0.15))
	_style(b, "pressed", on)
	_style(b, "hover_pressed", on.lightened(0.1))
	return b


func _style(b: Button, state: String, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	b.add_theme_stylebox_override(state, sb)
