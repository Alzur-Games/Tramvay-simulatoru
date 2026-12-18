extends Node
## Settings (autoload): əhval, keyfiyyət, qrafik məzmun. user://settings.cfg faylında saxlanılır.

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
## Pəncərə ekranın istifadə olunan sahəsinin bu hissəsini tutur (16:9, ortada).
const WINDOW_FILL := 0.85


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


## İlk açılış ölçüsü: ekrana sığan ən böyük 16:9 pəncərə (istifadə sahəsinin 85 %-i), ortada.
## Kiçik ekranlarda (1366x768, 1280x1024 və s.) pəncərə ekrandan kənara çıxmır.
func _fit_window() -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.borderless = false
	var scr := DisplayServer.window_get_current_screen()
	var area := DisplayServer.screen_get_usable_rect(scr)
	var w := int(area.size.x * WINDOW_FILL)
	var h := int(area.size.y * WINDOW_FILL)
	if w * 9 > h * 16:
		w = h * 16 / 9
	else:
		h = w * 9 / 16
	var sz := Vector2i(maxi(w, mini(MIN_WINDOW.x, area.size.x)), maxi(h, mini(MIN_WINDOW.y, area.size.y)))
	win.min_size = Vector2i(mini(MIN_WINDOW.x, area.size.x), mini(MIN_WINDOW.y, area.size.y))
	win.size = sz
	win.position = area.position + (area.size - sz) / 2
	_apply_render_scale.call_deferred()


## Jurnal üçün: videokart, sürücü və seçilmiş keyfiyyət (Windows problemlərini araşdırmaq üçün).
func _log_gpu() -> void:
	print("[GPU] %s | %s | tip=%d | sürücü=%s | keyfiyyət=%s | ekran=%s" % [
		RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(),
		int(RenderingServer.get_video_adapter_type()), RenderingServer.get_video_adapter_api_version(),
		"HIGH" if is_high() else "LOW", str(DisplayServer.screen_get_size())])


## F11 və Alt+Enter: tam ekran <-> pəncərə. _input-da tutulur ki, Alt+Enter "start" (ENTER) hadisəsinə çatmasın.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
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
			if was_full:   # tam ekrandan çıxanda ekran ölçüsündə qalmasın
				_fit_window()
	_apply_render_scale.call_deferred()


## 3D çəkiliş miqyası: hədəf hündürlük / pəncərə hündürlüyü (maks 1.0). Kiçildilibsə FSR (kəskin böyütmə), yoxsa bilinear (xərcsiz).
func _apply_render_scale() -> void:
	var vp := get_tree().root
	var h := float(maxi(vp.size.y, 1))
	var s := clampf(float(RENDER_HEIGHT[int(quality)]) / h, 0.25, 1.0)
	vp.scaling_3d_scale = s
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR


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
