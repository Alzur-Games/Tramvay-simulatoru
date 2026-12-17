extends Node
## Settings (autoload): əhval, keyfiyyət, qrafik məzmun. user://settings.cfg faylında saxlanılır.

signal changed

enum Mood { DAY = 0, SUNSET = 1, NIGHT = 2 }
enum Quality { HIGH, LOW }

const SAVE_PATH := "user://settings.cfg"

## Gün batımı default-dur (referans şəkillərin əhvalı).
var mood: Mood = Mood.SUNSET
var quality: Quality = Quality.HIGH
## Qan effekti. Default: Bağla (CLAUDE.md, bölmə 7).
var graphic_content: bool = false
var master_volume: float = 1.0


func _ready() -> void:
	load_settings()


func set_mood(v: Mood) -> void:
	mood = v
	_commit()


func set_quality(v: Quality) -> void:
	quality = v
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
		return  # fayl yoxdur: default dəyərlər
	mood = int(cfg.get_value("game", "mood", int(mood))) as Mood
	quality = int(cfg.get_value("game", "quality", int(quality))) as Quality
	graphic_content = bool(cfg.get_value("game", "graphic_content", graphic_content))
	master_volume = float(cfg.get_value("game", "master_volume", master_volume))
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))
