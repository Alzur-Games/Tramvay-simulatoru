extends RefCounted
## Oyunun UI dili (v1.3.0): tramvay dayanacağı lövhəsi. Tramvay sarısı, qara, ağ emal və iki siqnal rəngi; şrift Overpass
## (yol nişanı şrifti əsasında, OFL). Bütün ekranlar (menyu, qaçış, nəticə, ayarlar) yalnız bu köməkçilərdən istifadə edir.

const YELLOW := Color("#f7c100")
const YELLOW_DEEP := Color("#e0ab00")
const BLACK := Color("#000000")
const WHITE := Color("#ffffff")
const RED := Color("#d5202a")
const GREEN := Color("#12803c")
const MUTE := Color(0, 0, 0, 0.62)       # sarı/ağ üzərində ikinci dərəcəli mətn

const FONT_FILE := "res://assets/fonts/overpass.ttf"
static var _fonts := {}


static func font(weight: int = 600) -> Font:
	if not _fonts.has(weight):
		var fv := FontVariation.new()
		fv.base_font = load(FONT_FILE) as Font
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = fv
	return _fonts[weight]


static func label(text: String, px: int, color: Color = BLACK, weight: int = 600, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", int(px * -0.02))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func box(color: Color, radius: int = 0, mx: float = 0.0, my: float = 0.0, border: int = 0, border_c: Color = BLACK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_c
	return sb


static func panel(color: Color, radius: int = 0) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box(color, radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Düymə. key: klaviatura düyməsinin adı (boşdursa göstərilmir); klaviatura qısayolu düymənin özündə yazılır.
## kind: "solid" qara lövhə, "plain" fonsuz mətn, "line" qara konturlu.
static func button(text: String, px: int, kind: String = "solid", key: String = "", on_dark: bool = false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE   # SPACE/ENTER düyməni ikinci dəfə işə salmasın
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var fg := BLACK
	var normal := box(Color(0, 0, 0, 0), 4)
	var hover := box(Color(0, 0, 0, 0.12), 4)
	var press := box(Color(0, 0, 0, 0.22), 4)
	if kind == "solid":
		fg = YELLOW
		normal = box(BLACK, 4)
		hover = box(Color("#2b2b2b"), 4)
		press = box(Color("#454545"), 4)
	elif kind == "line":
		normal = box(Color(0, 0, 0, 0), 4, 0, 0, 3)
		hover = box(Color(0, 0, 0, 0.10), 4, 0, 0, 3)
		press = box(Color(0, 0, 0, 0.20), 4, 0, 0, 3)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", press)
	b.add_theme_stylebox_override("disabled", normal)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24.0 if kind != "plain" else 0.0
	row.offset_right = -20.0 if kind != "plain" else 0.0
	b.add_child(row)
	var l := label(text, px, fg, 800 if kind == "solid" else 700)
	l.name = "Text"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if kind == "solid" else Control.SIZE_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	if key != "":
		row.add_child(keycap(key, int(px * 0.62), fg))
	return b


## Klaviatura düyməsinin işarəsi: nazik konturlu düzbucaqlı.
static func keycap(key: String, px: int, color: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := box(Color(0, 0, 0, 0), 4, px * 0.5, px * 0.12, 2, color)
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(label(key, px, color, 600))
	return pc


static func set_text(b: Button, text: String) -> void:
	(b.get_node("Row/Text") as Label).text = text


static func place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
