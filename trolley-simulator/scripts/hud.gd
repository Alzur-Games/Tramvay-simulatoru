extends Control
## HUD (referans lövhədəki UI): ssenari kartı, taymer və zolaq, 5 / 1 sayğacı, mini xəritə,
## "Qolu Çək" (mavi) və "Adamı İtələ" (qırmızı) düymələri, alt göstəriş, banner, zərbə alovu.
## Hamısı kodla qurulur. game.gd bu skriptin show_* / tick / set_* funksiyalarını çağırır.

const PANEL_COLOR := Color(0.03, 0.05, 0.08, 0.62)
const BLUE := Color("#2f6df0")
const RED := Color("#e23b3b")
const AMBER := Color("#f4961a")
const GREEN := Color("#3ac45a")


## Mini xəritə: tramvay mərkəzdə, qırmızı nöqtə = 5 nəfər, sarı nöqtə = tək adam.
class MiniMap extends Control:
	const R := 80.0
	var five := Vector2.ZERO
	var one := Vector2.ZERO
	var has_one := false

	func _draw() -> void:
		var c := Vector2(R + 3.0, R + 3.0)
		draw_circle(c, R + 3.0, Color(1, 1, 1, 0.6))
		draw_circle(c, R, Color(0.04, 0.06, 0.09, 0.88))
		draw_line(c + Vector2(0, -R * 0.85), c + Vector2(0, R * 0.85), Color(0.78, 0.8, 0.82, 0.55), 3.0)
		draw_circle(c + five, 7.0, Color(0.92, 0.2, 0.2))
		if has_one:
			draw_circle(c + one, 6.0, Color(1.0, 0.78, 0.16))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(-8, 10), c + Vector2(8, 10)]), Color.WHITE)


## Ana ekran kartlarındakı bir sətirlik izah (ssenari id -> mətn)
const TAGLINES := {
	1: "Qolu çəksən, tramvay 1 nəfərin olduğu yola keçir.",
	2: "Körpüdəki adamı itələsən, tramvay dayanır.",
	3: "Dövrə yolda tramvayı 1 nəfərin bədəni saxlayır.",
	4: "Körpüdəki adam 5 nəfəri yola bağlayan günahkardır.",
}
const CARD_BG := Color(0.05, 0.07, 0.10, 0.82)
const GRAY_BTN := Color(0.20, 0.24, 0.30)

var _gm: Node
var _badge: Label
var _title: Label
var _sub: Label
var _timer: Label
var _bar: ProgressBar
var _bar_fill: StyleBoxFlat
var _banner: Label
var _hint: Label
var _five: Label
var _one: Label
var _mm: MiniMap
var _btn_act: Button
var _flash: ColorRect
# Ana ekran (Mərhələ 3): başlıq, 4 ssenari kartı, izah, Başla / Ayarlar / Çıxış
var _menu: Control
var _cards: Array[Button] = []
var _desc: Label
var _desc_act: Label
var _btn_play: Button
var _desc_panel: PanelContainer
const CARD_W_MAX := 410.0
const CARD_GAP := 20.0
const SIDE_MARGIN := 40.0
var _game_ui: Array[Control] = []   # menyuda gizlənən oyun elementləri (ssenari paneli, mini xəritə, sayğac)


func _ready() -> void:
	_gm = get_node("/root/GameManager")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_flash = ColorRect.new()
	_flash.color = Color(0.85, 0.0, 0.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Üst-sol: ssenari paneli
	var tp := _mk_panel(PANEL_COLOR, 14)
	add_child(tp)
	_place(tp, Control.PRESET_TOP_LEFT, 20, 20, 800, 225)
	var bp := _mk_panel(AMBER, 30)
	tp.add_child(bp)
	bp.position = Vector2(20, 16)
	bp.size = Vector2(60, 60)
	_badge = _mk_label("1", 34)
	bp.add_child(_badge)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title = _mk_label("", 34)
	tp.add_child(_title)
	_title.position = Vector2(100, 10)
	_sub = _mk_label("", 21, Color(0.88, 0.91, 0.94))
	tp.add_child(_sub)
	_sub.position = Vector2(100, 62)
	_timer = _mk_label("", 28)
	tp.add_child(_timer)
	_timer.position = Vector2(24, 108)
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(500, 16)
	_bar.position = Vector2(24, 164)
	_bar.size = Vector2(500, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(8)
	_bar_fill = StyleBoxFlat.new()
	_bar_fill.bg_color = GREEN
	_bar_fill.set_corner_radius_all(8)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", _bar_fill)
	tp.add_child(_bar)
	_game_ui.append(tp)

	# Mini xəritə
	_mm = MiniMap.new()
	_mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mm)
	_mm.position = Vector2(30, 245)
	_mm.size = Vector2(166, 166)
	_game_ui.append(_mm)

	# Üst-sağ: 5 / 1 sayğacı
	var pill := _mk_panel(PANEL_COLOR, 14)
	add_child(pill)
	_place(pill, Control.PRESET_TOP_RIGHT, -300, 20, -20, 90)
	_five = _mk_label("● 5", 32, Color("#ff5a5a"))
	pill.add_child(_five)
	_five.position = Vector2(24, 12)
	_one = _mk_label("● 1", 32, Color("#ffcf3a"))
	pill.add_child(_one)
	_one.position = Vector2(150, 12)
	_game_ui.append(pill)

	# Banner
	_banner = _mk_label("", 56)
	_banner.add_theme_constant_override("outline_size", 14)   # banner kontur: parlaq gündüz fonunda da oxunsun
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_banner)
	_place(_banner, Control.PRESET_CENTER_TOP, -700, 270, 700, 360)

	# Alt göstəriş
	var hint_txt := "SPACE - Qərar   |   ESC - Çıxış" + ("   |   F1 - Səs testi" if OS.has_feature("editor") else "")
	_hint = _mk_label(hint_txt, 20, Color(0.9, 0.93, 0.97))
	_hint.add_theme_stylebox_override("normal", _pad_box(Color(0, 0, 0, 0.45), 10, 14, 6))   # gündüz də oxunsun
	add_child(_hint)
	_place(_hint, Control.PRESET_BOTTOM_LEFT, 30, -62, 30, -22)
	_hint.offset_right = _hint.offset_left + _hint.get_minimum_size().x

	# Düymələr (mobil / siçan üçün)
	_btn_act = _mk_button("Qolu Çək", BLUE)
	add_child(_btn_act)
	_place(_btn_act, Control.PRESET_BOTTOM_RIGHT, -360, -130, -40, -50)
	_btn_act.pressed.connect(func(): _gm.decide())
	_btn_act.visible = false
	_build_menu()


## README kadrları üçün: alt sətirdə yalnız redaktora aid "F1 - Səs testi" göstərilməsin (export-dakı kimi).
func hide_dev_hint() -> void:
	_hint.text = "SPACE - Qərar   |   ESC - Çıxış"
	_hint.offset_right = _hint.offset_left + _hint.get_minimum_size().x


func _process(delta: float) -> void:
	if _flash.color.a > 0.0:
		# real vaxtla (slow-mo 0.25 zamanı delta 4x kiçikdir, flaş 2+ s qalırdı): ~0.35 s real
		_flash.color.a = maxf(0.0, _flash.color.a - delta / maxf(Engine.time_scale, 0.001) * 1.3)


# ---------- Vəziyyətlər ----------

## Ana ekran: başlıq, 4 kart (seçilən vurğulanır), izah, düymələr. Oyun elementləri gizlənir.
## names köhnə imza üçün saxlanılıb (istifadə olunmur). ready_ok=false: ssenari hələ hazır deyil.
func show_menu(s, _names: String, ready_ok: bool) -> void:
	_timer.text = ""
	_bar.value = 0.0
	_banner.text = ""
	_btn_act.visible = false
	_hint.visible = false
	for c in _game_ui:
		c.visible = false
	_menu.visible = true
	for i in _cards.size():
		_style_card(_cards[i], i == int(_gm.current))
	_desc.text = " ".join(s.desc)
	if ready_ok:
		_desc_act.text = "Qərar düyməsi: SPACE — " + s.act
	else:
		_desc_act.text = "Bu ssenari hələ hazır deyil."
	_btn_play.disabled = not ready_ok


## Qaçış: alt göstəriş, qərar düyməsi.
func show_run(s) -> void:
	_menu.visible = false
	for c in _game_ui:
		c.visible = true
	_hint.visible = true
	_badge.text = str(s.id)
	_title.text = "Ssenari: " + s.ad
	_sub.text = s.sub
	_btn_act.text = "Qolu Çək" if s.uses_lever else "Adamı İtələ"
	_set_button_color(_btn_act, BLUE if s.uses_lever else RED)
	_btn_act.visible = true


## Nəticə ekranı: qərar düyməsi, mini xəritə və alt sətir gizlənir (düymələr result.gd-dədir).
func show_result_state() -> void:
	_btn_act.visible = false
	_hint.visible = false
	_mm.visible = false


## state: 0 = qərar gözlənilir, 1 = qərar verildi, 2 = vaxt bitdi.
func tick(state: int, rem: float, frac: float, rt: float) -> void:
	if state == 0:
		_timer.text = "Qərar üçün qalan vaxt: %.1f s" % rem
		_bar.value = frac
		_bar_fill.bg_color = GREEN if frac > 0.5 else (AMBER if frac > 0.25 else RED)
	elif state == 1:
		_timer.text = "Qərar verildi: %.1f s" % rt
		_bar.value = 0.0
	else:
		_timer.text = "Qərar vaxtı bitdi"
		_bar.value = 0.0


func set_counts(five: int, one: int) -> void:
	_five.text = "● %d" % five
	_one.text = "● %d" % one


func set_banner(text: String, color: Color = Color.WHITE) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)


func flash() -> void:
	_flash.color.a = 0.45


## Mini xəritə: tramvay (tx, tz), 5 nəfərin və tək adamın dünya mövqeyi.
func set_minimap(tx: float, tz: float, five_w: Vector2, one_w: Vector2, has_one: bool) -> void:
	_mm.five = _to_map(tx, tz, five_w)
	_mm.one = _to_map(tx, tz, one_w)
	_mm.has_one = has_one
	_mm.queue_redraw()


func _to_map(tx: float, tz: float, w: Vector2) -> Vector2:
	var k := MiniMap.R / 45.0
	# Ekranda yuxarı = +Z; kameraya görə sağ = -X (Godot), buna görə x işarəsi tərsdir.
	var d := Vector2(-(w.x - tx) * k, -(w.y - tz) * k)
	var lim := MiniMap.R * 0.85
	if d.length() > lim:
		d = d * lim / d.length()
	return d


# ---------- Ana ekran ----------

func _build_menu() -> void:
	_menu = Control.new()
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Yuxarı və aşağı tünd keçidlər: mətn hər əhvalda (gündüz də) oxunsun
	var top := _fade_band(true)
	_menu.add_child(top)
	_place(top, Control.PRESET_TOP_WIDE, 0, 0, 0, 420)
	var bot := _fade_band(false)
	_menu.add_child(bot)
	_place(bot, Control.PRESET_BOTTOM_WIDE, 0, -620, 0, 0)

	var title := _mk_label("TRAMVAY PROBLEMİ", 88)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(title)
	_place(title, Control.PRESET_CENTER_TOP, -900, 46, 900, 160)
	var line := ColorRect.new()
	line.color = AMBER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(line)
	_place(line, Control.PRESET_CENTER_TOP, -90, 164, 90, 169)
	var subt := _mk_label("Etik seçim simulyatoru", 32, Color(0.92, 0.95, 0.98))
	subt.add_theme_constant_override("outline_size", 8)
	subt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	subt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(subt)
	_place(subt, Control.PRESET_CENTER_TOP, -900, 182, 900, 230)

	# 4 ssenari kartı (yerləşmə _layout_menu-dadır: ekran ölçüsünə görə bir sıra və ya 2x2)
	var n: int = _gm.scenarios.size()
	var cw := CARD_W_MAX
	var x0 := -(cw * n + CARD_GAP * (n - 1)) / 2.0
	for i in n:
		var s = _gm.scenarios[i]
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_menu.add_child(card)
		var l := x0 + i * (cw + CARD_GAP)
		_place(card, Control.PRESET_CENTER_BOTTOM, l, -520, l + cw, -352)
		card.pressed.connect(func(): _gm.select_scenario(i))
		var num := _mk_panel(AMBER, 24)
		num.name = "Num"
		card.add_child(num)
		num.position = Vector2(18, 18)
		num.size = Vector2(48, 48)
		var nl := _mk_label(str(s.id), 28)
		num.add_child(nl)
		nl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var name_l := _mk_label(s.ad, 32)
		name_l.name = "Name"
		card.add_child(name_l)
		name_l.position = Vector2(80, 20)
		var tag := _mk_label(TAGLINES.get(int(s.id), ""), 21, Color(0.84, 0.88, 0.92))
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(tag)
		tag.position = Vector2(18, 80)
		tag.size = Vector2(cw - 36, 80)
		tag.name = "Tag"
		_cards.append(card)

	# Seçilən ssenarinin izahı
	var dp := PanelContainer.new()
	dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dp.add_theme_stylebox_override("panel", _pad_box(CARD_BG, 14, 26, 14))
	_menu.add_child(dp)
	_desc_panel = dp
	_place(dp, Control.PRESET_CENTER_BOTTOM, x0, -334, -x0, -186)
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 8)
	dbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dp.add_child(dbox)
	_desc = _mk_label("", 26)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dbox.add_child(_desc)
	_desc_act = _mk_label("", 22, Color("#ffcf3a"))
	dbox.add_child(_desc_act)

	# Düymələr: Ayarlar | Başla | Çıxış
	var settings_btn := _mk_button("Ayarlar", GRAY_BTN)
	_menu.add_child(settings_btn)
	_place(settings_btn, Control.PRESET_CENTER_BOTTOM, -540, -160, -230, -90)
	settings_btn.pressed.connect(_open_settings)
	_btn_play = _mk_button("Başla", GREEN)
	_btn_play.add_theme_font_size_override("font_size", 36)
	_menu.add_child(_btn_play)
	_place(_btn_play, Control.PRESET_CENTER_BOTTOM, -200, -168, 200, -82)
	_btn_play.pressed.connect(func(): _gm.start_run())
	var quit_btn := _mk_button("Çıxış", GRAY_BTN)
	_menu.add_child(quit_btn)
	_place(quit_btn, Control.PRESET_CENTER_BOTTOM, 230, -160, 540, -90)
	quit_btn.pressed.connect(func(): get_tree().quit())

	var foot := _mk_label("ENTER — başla     1–4 — ssenari seç     F2 — ayarlar     ESC — çıxış", 20, Color(0.86, 0.9, 0.95))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_constant_override("outline_size", 6)
	foot.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_menu.add_child(foot)
	_place(foot, Control.PRESET_CENTER_BOTTOM, -700, -60, 700, -26)
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()


## Responsiv düzülüş (2026-12-17): UI hündürlüyü həmişə 1080 vahiddir (canvas_items + expand), eni ekranın nəsbətinə görə
## dəyişir (4:3 -> 1440, 16:9 -> 1920, 21:9 -> 2520). Kartlar eni sığdırmaq üçün daralır; çox dar ekranda 2x2 düzülür.
func _layout_menu() -> void:
	var w := get_viewport_rect().size.x
	var n := _cards.size()
	var cw := minf(CARD_W_MAX, (w - 2.0 * SIDE_MARGIN - CARD_GAP * (n - 1)) / n)
	var grid := cw < 280.0
	var cols := 2 if grid else n
	if grid:
		cw = minf(CARD_W_MAX, (w - 2.0 * SIDE_MARGIN - CARD_GAP) / 2.0)
	var total := cw * cols + CARD_GAP * (cols - 1)
	var x0 := -total / 2.0
	for i in n:
		var col := i % cols
		var row := i / cols if grid else 0
		var l := x0 + col * (cw + CARD_GAP)
		var top := -520.0 - (188.0 if grid and row == 0 else 0.0)
		_place(_cards[i], Control.PRESET_CENTER_BOTTOM, l, top, l + cw, top + 168.0)
		var tag := _cards[i].get_node_or_null("Tag") as Label
		if tag != null:
			tag.size = Vector2(cw - 36.0, 80.0)
		var nm := _cards[i].get_node_or_null("Name") as Label
		if nm != null:   # dar kartda uzun ad ("Günahkar adam") kənara çıxmasın
			nm.add_theme_font_size_override("font_size", 32 if cw >= 360.0 else 26)
	_place(_desc_panel, Control.PRESET_CENTER_BOTTOM, x0, -334, -x0, -186)


func _open_settings() -> void:
	var sm := get_parent().get_node_or_null("SettingsMenu")
	if sm != null:
		sm.call("open_panel")


func _style_card(card: Button, selected: bool) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = CARD_BG if not selected else Color(0.10, 0.13, 0.18, 0.92)
		if st == "hover":
			sb.bg_color = sb.bg_color.lightened(0.08)
		sb.set_corner_radius_all(16)
		sb.set_border_width_all(3 if selected else 1)
		sb.border_color = AMBER if selected else Color(1, 1, 1, 0.14)
		card.add_theme_stylebox_override(st, sb)
	var num := card.get_node("Num") as Panel
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = AMBER if selected else Color(0.32, 0.36, 0.42)
	nsb.set_corner_radius_all(24)
	num.add_theme_stylebox_override("panel", nsb)


## Şaquli tünd keçid (top=true: yuxarıda tünd, aşağıya şəffaflaşır).
func _fade_band(top: bool) -> TextureRect:
	var g := Gradient.new()
	var dark := Color(0.0, 0.02, 0.05, 0.78)
	var clear := Color(0.0, 0.02, 0.05, 0.0)
	g.set_color(0, dark if top else clear)
	g.set_color(1, clear if top else dark)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	var tr := TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _pad_box(color: Color, radius: int, mx: int, my: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb


# ---------- Köməkçilər ----------

func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


func _mk_label(text: String, font_px: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _mk_panel(color: Color, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _mk_button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # SPACE/ENTER düyməni ikinci dəfə işə salmasın
	b.add_theme_font_size_override("font_size", 28)
	_set_button_color(b, color)
	return b


func _set_button_color(b: Button, color: Color) -> void:
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color if st == "normal" else (color.lightened(0.15) if st == "hover" else color.darkened(0.2))
		sb.set_corner_radius_all(14)
		b.add_theme_stylebox_override(st, sb)
