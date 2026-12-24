extends Control
## Ayarlar paneli (7.4): Əhval, Keyfiyyət, Səs, Bağla (Ekran sırası 2026-12-18 çıxarıldı: oyun pəncərədə açılır). Yalnız MENU fazasında açılır.
## Ana ekrandakı "Ayarlar" düyməsi (hud.gd, open_panel) + F2 klavişi. Dəyişiklik dərhal GameSettings-ə yazılır;
## GameSettings.changed -> game.gd mühiti və şəhəri yenidən qurur. graphic_content panelə qoyulmur.
## Panel açıq olanda SPACE / ENTER / 1-4 / F1 oyuna çatmır, ESC paneli bağlayır (oyundan çıxmır).

const Kit := preload("res://scripts/ui_kit.gd")
const MENU_PHASE := 0   # GameManager.Phase.MENU
## Düymə sırası -> GameSettings dəyəri: Əhval [Gün batımı = 1, Gündüz = 0, Gecə = 2], Keyfiyyət [Yüksək = 0, Aşağı = 1]
const MOOD_VALUES := [1, 0, 2]
const QUALITY_VALUES := [0, 1]
const BLOCKED := ["decide", "start", "sound_test", "scenario_1", "scenario_2", "scenario_3", "scenario_4"]

var _gm: Node
var _gs
var _dim: ColorRect
var _mood_btns: Array[Button] = []
var _qual_btns: Array[Button] = []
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
	_dim.color = Color(0, 0, 0, 0.5)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := Kit.panel(Kit.WHITE, 6)
	_dim.add_child(panel)
	Kit.place(panel, Control.PRESET_CENTER, -430, -270, 430, 270)
	var title := Kit.label("Ayarlar", 52, Kit.BLACK, 900)
	panel.add_child(title)
	title.position = Vector2(48, 30)

	_row_label(panel, "Vaxt", 138)
	_segments(panel, ["Gün batımı", "Gündüz", "Gecə"], 138, _mood_btns, _on_mood)
	_row_label(panel, "Keyfiyyət", 228)
	_segments(panel, ["Yüksək", "Aşağı"], 228, _qual_btns, _on_quality)
	_row_label(panel, "Səs", 318)
	_vol = HSlider.new()
	_vol.min_value = 0.0
	_vol.max_value = 100.0
	_vol.step = 5.0
	_vol.focus_mode = Control.FOCUS_NONE
	_vol.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_vol.add_theme_stylebox_override("slider", Kit.box(Color(0, 0, 0, 0.18), 0, 0, 5))
	_vol.add_theme_stylebox_override("grabber_area", Kit.box(Kit.BLACK, 0, 0, 5))
	_vol.add_theme_stylebox_override("grabber_area_highlight", Kit.box(Kit.BLACK, 0, 0, 5))
	var gr := _grabber()
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_vol.add_theme_icon_override(k, gr)
	panel.add_child(_vol)
	_vol.position = Vector2(262, 324)
	_vol.size = Vector2(430, 44)
	_vol.value_changed.connect(_on_volume)
	_vol_label = Kit.label("", 30, Kit.BLACK, 700)
	panel.add_child(_vol_label)
	_vol_label.position = Vector2(716, 324)

	var close_btn := Kit.button("Bağla", 34, "solid", "Esc")
	panel.add_child(close_btn)
	Kit.place(close_btn, Control.PRESET_BOTTOM_LEFT, 48, -124, 330, -44)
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


func _on_volume(v: float) -> void:
	_vol_label.text = "%d %%" % int(v)
	_gs.call("set_master_volume", v / 100.0)


## Düymələri və slayderi GameSettings-in cari vəziyyətinə uyğunlaşdırır (siqnal yaratmadan).
func _refresh() -> void:
	for i in 3:
		_mood_btns[i].set_pressed_no_signal(int(_gs.mood) == MOOD_VALUES[i])
	for i in 2:
		_qual_btns[i].set_pressed_no_signal(int(_gs.quality) == QUALITY_VALUES[i])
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

func _row_label(panel: Control, text: String, y: float) -> void:
	var l := Kit.label(text, 30, Kit.BLACK, 600)
	panel.add_child(l)
	Kit.place(l, Control.PRESET_TOP_LEFT, 48, y, 250, y + 60)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Yan-yana seçim: bitişik xanalar, seçilən qara fonda sarı yazı.
func _segments(panel: Control, names: Array, y: float, out: Array[Button], cb: Callable) -> void:
	var w := 550.0 / names.size()
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Kit.font(700))
		b.add_theme_font_size_override("font_size", 27)
		for st in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(st, Kit.BLACK)
		for st in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(st, Kit.YELLOW)
		b.add_theme_stylebox_override("normal", Kit.box(Kit.WHITE, 0, 0, 0, 3))
		b.add_theme_stylebox_override("hover", Kit.box(Color("#e9e9e9"), 0, 0, 0, 3))
		b.add_theme_stylebox_override("pressed", Kit.box(Kit.BLACK, 0, 0, 0, 3))
		b.add_theme_stylebox_override("hover_pressed", Kit.box(Kit.BLACK, 0, 0, 0, 3))
		panel.add_child(b)
		b.position = Vector2(262 + i * (w - 3.0 if names.size() > 1 else w), y)
		b.size = Vector2(w, 60)
		b.pressed.connect(cb.bind(i))
		out.append(b)


## Səs sürgüsünün tutacağı: qara haşiyəli sarı kvadrat.
func _grabber() -> ImageTexture:
	var img := Image.create(28, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	img.fill_rect(Rect2i(4, 4, 20, 32), Kit.YELLOW)
	return ImageTexture.create_from_image(img)
