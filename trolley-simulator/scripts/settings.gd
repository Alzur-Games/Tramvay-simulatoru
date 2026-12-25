extends Node
## Settings (autoload): əhval, keyfiyyət, qrafik məzmun. user://settings.cfg faylında saxlanılır.

const Gfx := preload("res://scripts/gfx.gd")

signal changed

enum Mood { DAY = 0, SUNSET = 1, NIGHT = 2 }
enum Quality { HIGH, LOW }
## Ekran rejimi (2026-12-17): Pəncərə / Tam ekran / Çərçivəsiz tam ekran
enum Display { WINDOW = 0, FULLSCREEN = 1, BORDERLESS = 2 }

## 3D səhnənin çəkildiyi hündürlük (piksel): HIGH 1080p, LOW 720p. Pəncərə bundan böyükdürsə 3D az çəkilir və
## FSR ilə böyüdülür; kiçikdirsə pəncərənin öz ölçüsündə çəkilir. UI (canvas_items) həmişə pəncərənin öz ölçüsündədir.
const RENDER_HEIGHT := {0: 1080.0, 1: 720.0}
const MIN_WINDOW := Vector2i(960, 540)
const WINDOWED_SIZE := Vector2i(1280, 720)

const SAVE_PATH := "user://settings.cfg"

## Gün batımı default-dur (referans şəkillərin əhvalı).
var mood: Mood = Mood.SUNSET
var quality: Quality = Quality.HIGH
## Qan effekti. Default: Bağla (CLAUDE.md, bölmə 7).
var graphic_content: bool = false
var master_volume: float = 1.0
## 2026-12-18: oyun həmişə pəncərə rejimində açılır (Ayarlardakı "Ekran" sırası çıxarıldı; istifadəçi qərarı).
## F11 / Alt+Enter yalnız bu sessiya üçün tam ekrana keçirir, yadda saxlanılmır.
var display: Display = Display.WINDOW
## Qrafika rejimi oyunun içində seçilmir (2026-12-22): iki ayrı versiya var — Standart (Forward+) və
## Yüngül (export preset "… Yüngül", custom feature "lite" → rendering_method.lite = gl_compatibility).


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	var win := get_window()
	win.min_size = MIN_WINDOW
	win.size_changed.connect(_apply_render_scale)
	# Redaktordan işə salınanda saxlanılmış rejim tətbiq olunmur (test pəncərəsi / ölçmələr dəyişməsin);
	# export olunmuş oyunda dərhal tətbiq olunur. Ayarlar paneli və F11 hər yerdə işləyir.
	if not OS.has_feature("editor"):
		_fit_window.call_deferred()
	_apply_render_scale.call_deferred()
	_log_gpu.call_deferred()
	if OS.get_cmdline_user_args().has("--diag"):   # diaqnostika panelini açılışda göstər
		_toggle_diag.call_deferred()


## Açılış: böyüdülmüş (maximized) pəncərə — əməliyyat sistemi onu istənilən ekrana, miqyasa (DPI) və
## tapşırıq panelinə görə özü sığdırır. (Əl ilə ölçü/mövqe hesablamaq Windows-da pəncərəni kənara çıxarırdı.)
func _fit_window() -> void:
	var win := get_window()
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	win.min_size = Vector2i(mini(MIN_WINDOW.x, area.size.x), mini(MIN_WINDOW.y, area.size.y))
	win.borderless = false
	win.mode = Window.MODE_MAXIMIZED
	_apply_render_scale.call_deferred()


func is_compat() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Jurnal üçün: videokart, sürücü və seçilmiş keyfiyyət (Windows problemlərini araşdırmaq üçün).
func _log_gpu() -> void:
	print("[GPU] %s | %s | tip=%d | sürücü=%s | keyfiyyət=%s | rejim=%s | ekran=%s" % [
		RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(),
		int(RenderingServer.get_video_adapter_type()), RenderingServer.get_video_adapter_api_version(),
		"HIGH" if is_high() else "LOW", RenderingServer.get_current_rendering_method(), str(DisplayServer.screen_get_size())])


# ---------- F3: diaqnostika paneli (2026-12-18) ----------
# Zəif kompüterlərdəki donma/görüntü problemlərini şəkillə araşdırmaq üçün: FPS, ən pis kadr, video yaddaş,
# videokart, qrafika rejimi, pəncərə/ekran ölçüsü və miqyas. F3 ilə açılıb-bağlanır.
var _diag: Label
var _diag_layer: CanvasLayer
var _diag_t := 0.0
var _diag_frames := 0
var _diag_worst := 0.0


func _toggle_diag() -> void:
	if _diag_layer == null:
		_diag_layer = CanvasLayer.new()
		_diag_layer.layer = 100
		add_child(_diag_layer)
		var bg := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.75)
		sb.set_content_margin_all(12)
		bg.add_theme_stylebox_override("panel", sb)
		bg.position = Vector2(20, 120)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_diag_layer.add_child(bg)
		_diag = Label.new()
		_diag.add_theme_font_size_override("font_size", 22)
		_diag.add_theme_color_override("font_color", Color("#ffe066"))
		bg.add_child(_diag)
		_diag_layer.visible = false
	_diag_layer.visible = not _diag_layer.visible
	_diag_t = 0.0
	_diag_frames = 0
	_diag_worst = 0.0


func _process(delta: float) -> void:
	_pace()
	if _diag_layer == null or not _diag_layer.visible:
		return
	_diag_frames += 1
	_diag_worst = maxf(_diag_worst, delta)
	_diag_t += delta
	if _diag_t < 1.0:
		return
	var win := get_window()
	var scr := DisplayServer.window_get_current_screen()
	_diag.text = "FPS: %d   ən pis kadr: %d ms\nVideo yaddaş: %d MB   tekstur: %d MB\nDraw: %d   obyekt: %d\n%s\nRejim: %s   keyfiyyət: %s   3D: %s\nPəncərə: %s  mod=%d   ekran: %s  miqyas: %.2f  dpi: %d" % [
		roundi(_diag_frames / _diag_t), roundi(_diag_worst * 1000.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(),
		"HIGH" if is_high() else "LOW", str(render_size()),
		str(win.size), int(win.mode), str(DisplayServer.screen_get_size(scr)),
		DisplayServer.screen_get_scale(scr), DisplayServer.screen_get_dpi(scr)]
	_diag_t = 0.0
	_diag_frames = 0
	_diag_worst = 0.0


## F11 və Alt+Enter: tam ekran <-> pəncərə. _input-da tutulur ki, Alt+Enter "start" (ENTER) hadisəsinə çatmasın.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_F3:
		_toggle_diag()
		get_viewport().set_input_as_handled()
		return
	if k.physical_keycode == KEY_F11 or (k.physical_keycode == KEY_ENTER and k.alt_pressed):
		set_display(Display.WINDOW if display != Display.WINDOW else Display.FULLSCREEN)
		get_viewport().set_input_as_handled()


func set_display(v: Display) -> void:
	display = v
	_apply_display()


func _apply_display() -> void:
	var win := get_window()
	match display:
		Display.FULLSCREEN:
			win.mode = Window.MODE_FULLSCREEN   # eksklüziv deyil: bəzi Windows ekranlarında kadr kəsilirdi
		Display.BORDERLESS:
			win.mode = Window.MODE_FULLSCREEN
		_:
			var was_full := win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
			win.mode = Window.MODE_WINDOWED
			win.borderless = false
			if was_full:
				_fit_window()
	_apply_render_scale.call_deferred()


## 3D çəkiliş miqyası: hədəf hündürlük / pəncərə hündürlüyü (maks 1.0). Kiçildilibsə FSR (kəskin böyütmə), yoxsa bilinear (xərcsiz).
func _apply_render_scale() -> void:
	var vp := get_tree().root
	var h := float(maxi(vp.size.y, 1))
	var s := clampf(float(RENDER_HEIGHT[int(quality)]) / h, 0.25, 1.0)
	vp.scaling_3d_scale = s
	_pace_reset()
	Gfx.apply_viewport(vp, is_high(), is_compat())
	# Uyğunluq (OpenGL) rejimində FSR yoxdur — orada həmişə bilinear
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (s < 0.999 and not is_compat()) else Viewport.SCALING_3D_MODE_BILINEAR


## Hal-hazırkı 3D çəkiliş ölçüsü (diaqnostika / perf jurnalı üçün).
func render_size() -> Vector2i:
	var vp := get_tree().root
	return Vector2i(roundi(vp.size.x * vp.scaling_3d_scale), roundi(vp.size.y * vp.scaling_3d_scale))


func set_mood(v: Mood) -> void:
	mood = v
	_commit()


func set_quality(v: Quality) -> void:
	quality = v
	_apply_render_scale()
	_commit()


func set_graphic_content(v: bool) -> void:
	graphic_content = v
	_commit()


func set_master_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))
	_commit()


func is_high() -> bool:
	return quality == Quality.HIGH


func _commit() -> void:
	save_settings()
	changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "mood", int(mood))
	cfg.set_value("game", "quality", int(quality))
	cfg.set_value("game", "graphic_content", graphic_content)
	cfg.set_value("game", "master_volume", master_volume)
	cfg.save(SAVE_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		# İlk açılış: inteqrasiya olunmuş (zəif) videokartda LOW keyfiyyət
		if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			quality = Quality.LOW
		return
	mood = int(cfg.get_value("game", "mood", int(mood))) as Mood
	quality = int(cfg.get_value("game", "quality", int(quality))) as Quality
	graphic_content = bool(cfg.get_value("game", "graphic_content", graphic_content))
	master_volume = float(cfg.get_value("game", "master_volume", master_volume))
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))


# --- Kadr ritmi (v1.3.1) ---
# 100+ Hz ekranda oyun hər yenilənməyə kadr çatdıra bilməyəndə (məs. 120 Hz-də ~85 FPS) kadrlar gah 1, gah 2 yenilənmə göstərilir
# və hərəkət titrək görünür. Belə halda FPS ekran tezliyinin bölünəninə (120 Hz → 60) endirilir: hər kadr eyni müddət qalır.
# Meyar orta FPS-dir (1.5 s-lik pəncərələr, ardıcıl 3 dəfə); 45 kadr/s-dən aşağı bölünən seçilmir. Keyfiyyət və ya pəncərə ölçüsü
# dəyişəndə yenidən ölçülür.
const PACE_WINDOW := 1.5
var _pace_div := 1
var _pace_last := 0
var _pace_t := 0.0
var _pace_n := 0
var _pace_bad := 0


func _pace_reset() -> void:
	_pace_div = 1
	_pace_last = 0
	_pace_t = -3.0   # açılışda shader yığılması və yüklənmə ölçmədən kənardır
	_pace_n = 0
	_pace_bad = 0
	Engine.max_fps = 0


func _pace() -> void:
	var now := Time.get_ticks_usec()
	var d := float(now - _pace_last) / 1000000.0
	var first := _pace_last == 0
	_pace_last = now
	if first or d > 0.1:   # yüklənmə fasiləsi, pəncərə arxa planda: sayılmır
		return
	_pace_t += d
	if _pace_t <= 0.0:
		return
	_pace_n += 1
	if _pace_t < PACE_WINDOW:
		return
	var fps := float(_pace_n) / _pace_t
	_pace_t = 0.0
	_pace_n = 0
	var hz := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	if hz < 100.0 or Engine.get_write_movie_path() != "" or DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED:
		return
	_pace_bad = _pace_bad + 1 if fps < hz / float(_pace_div) * 0.92 else 0
	if _pace_bad >= 3 and hz / float(_pace_div + 1) >= 45.0:
		_pace_bad = 0
		_pace_div += 1
		Engine.max_fps = roundi(hz / float(_pace_div))
