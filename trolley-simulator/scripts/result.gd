extends Control
## Nəticə ekranı (v1.3.0): solda sarı lövhə — nə baş verdi, seçilmiş yolun sxemi, iki Sİ-nin mövqeyi və səninlə uyğunluğu.
## Qəza səhnəsi lövhənin sağında açıq qalır (kamera sürüşdürülür, bax: camera_rig.gd). game.gd show_result / hide_result çağırır.

const Kit := preload("res://scripts/ui_kit.gd")
const Diagram := preload("res://scripts/track_diagram.gd")
const PANEL_W := 700.0

var _gm: Node
var _head: Label
var _sub: Label
var _dia
var _judges: Array = []      # [ad, mövqe, səbəb, uyğunluq] etiketləri
var _score: Label


func _ready() -> void:
	_gm = get_node("/root/GameManager")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate := Kit.panel(Kit.YELLOW)
	add_child(plate)
	Kit.place(plate, Control.PRESET_LEFT_WIDE, 0, 0, PANEL_W, 0)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	plate.add_child(box)
	Kit.place(box, Control.PRESET_FULL_RECT, 52, 48, -52, -270)

	_head = Kit.label("", 54, Kit.BLACK, 900, true)
	_head.add_theme_constant_override("line_spacing", -12)
	box.add_child(_head)
	_sub = Kit.label("", 28, Kit.BLACK, 500, true)
	box.add_child(_sub)
	box.add_child(_gap(22))
	var dp := Kit.panel(Kit.WHITE, 6)
	dp.custom_minimum_size = Vector2(0, 148)
	box.add_child(dp)
	_dia = Diagram.new()
	dp.add_child(_dia)
	Kit.place(_dia, Control.PRESET_FULL_RECT, 22, 16, -22, -16)
	box.add_child(_gap(24))
	for name in ["Utilitar Sİ", "Deontoloji Sİ"]:
		var ln := ColorRect.new()
		ln.color = Kit.BLACK
		ln.custom_minimum_size = Vector2(0, 3)
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(ln)
		box.add_child(_gap(10))
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		var n := Kit.label(name, 30, Kit.BLACK, 800)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		var m := Kit.label("", 24, Kit.BLACK, 700)
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(m)
		var why := Kit.label("", 25, Kit.BLACK, 500, true)
		box.add_child(why)
		box.add_child(_gap(16))
		_judges.append([m, why])
	_score = Kit.label("", 23, Kit.MUTE, 600, true)
	box.add_child(_score)

	var nxt := Kit.button("Növbəti ssenari", 38, "solid", "N")
	plate.add_child(nxt)
	Kit.place(nxt, Control.PRESET_BOTTOM_WIDE, 52, -244, -52, -152)
	nxt.pressed.connect(_next)
	var again := Kit.button("Yenidən", 28, "plain", "Enter")
	plate.add_child(again)
	Kit.place(again, Control.PRESET_BOTTOM_LEFT, 56, -112, 280, -56)
	again.pressed.connect(func(): _gm.start_run())
	var menu := Kit.button("Ana ekran", 28, "plain", "Esc")
	plate.add_child(menu)
	Kit.place(menu, Control.PRESET_BOTTOM_LEFT, 336, -112, 580, -56)
	menu.pressed.connect(_menu)
	visible = false


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Arqumentlər köhnə imzadandır (konsol jurnalı üçün); ekran GameManager-dəki cavabdan qurulur.
func show_result(_msg: String, _judges_text: String, _score_text: String) -> void:
	var s = _gm.scenario()
	var acted: bool = _gm.acted
	_head.text = "1 nəfər həlak oldu,\n5 nəfər xilas oldu" if acted else "5 nəfər həlak oldu,\n1 nəfər sağ qaldı"
	var rt := ("%.1f" % float(_gm.reaction_time)).replace(".", ",")
	if acted:
		_sub.text = ("Qolu %s saniyəyə çəkdin." if s.uses_lever else ("Günahkarı %s saniyəyə itələdin." if s.guilty else "Adamı %s saniyəyə itələdin.")) % rt
	else:
		_sub.text = "Vaxt bitdi, müdaxilə etmədin."
	_dia.setup(s)
	_dia.tram_z = float(s.stop_z_act if acted else s.stop_z_idle) - 3.0
	_dia.acted = acted
	_dia.decided = true
	_dia.over = true
	_dia.queue_redraw()
	var agree := [AIJudges.matches_utilitarian(s, acted), AIJudges.matches_deontological(s, acted)]
	var why := AIJudges.reasons(s)
	for i in 2:
		(_judges[i][0] as Label).text = "səninlə razıdır" if agree[i] else "səninlə razı deyil"
		(_judges[i][0] as Label).add_theme_color_override("font_color", Kit.BLACK if agree[i] else Kit.RED.darkened(0.15))
		(_judges[i][1] as Label).text = why[i]
	var sc := AIJudges.score(_gm.answers, _gm.scenarios)
	_score.text = "Oynadığın %d ssenaridən %d-də utilitar, %d-də deontoloji baxışla eyni qərarı vermisən." % [sc["n"], sc["utilitarian"], sc["deontological"]]
	_score.visible = int(sc["n"]) > 1
	visible = true


func hide_result() -> void:
	visible = false


func _next() -> void:
	_gm.select_scenario((int(_gm.current) + 1) % _gm.scenarios.size())
	_gm.start_run()


func _menu() -> void:
	_gm.back_to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_N:
		_next()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_M:
		_menu()
		get_viewport().set_input_as_handled()
