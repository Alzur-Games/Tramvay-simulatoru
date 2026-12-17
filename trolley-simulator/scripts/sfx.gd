extends Node
## SFX (autoload): sfx.py məntiqinin Godot variantı.
## Hadisə adı = fayl adı (roll, horn, scream, crunch, lever). Eyni hadisə üçün
## scream.wav, scream2.wav, scream_3.ogg kimi variantlar ola bilər: hər dəfə
## təsadüfi biri seçilir və pitch azca dəyişir. Fayl yoxdursa səs sadəcə çalınmır.
##
## Mərhələ 7.1: bütün səs səviyyələri (VOL_*) bir yerdədir; oyun kodu yalnız aşağıdakı kiçik funksiyaları çağırır
## (start_roll, play_horn, play_lever, play_push_scream, crash_hit). Gecikmə/kəsmə taymerləri Engine.time_scale-dən
## asılı deyil (qəza yavaş çəkilişində səs gecikməsin). Master busa sərt limitləyici qoyulur (5 qurbanın toqquşması klipləməsin).
##
## Ölçülmüş mənbə səviyyələri (scripts/audio_probe.gd, dBFS): roll RMS -27 (ilk 16 s: -23..-26), pik -8.6 | horn RMS -16, pik -1.5 |
## scream RMS -17, pik -2.7 (1.27 s) | crunch RMS -15, pik -0.2 (0.73 s) | lever RMS -22, pik -1.9 (0.22 s).

const DIR := "res://audio"
const EXTS := ["wav", "ogg", "mp3"]
## scream_f: qadın qışqırığı (2026-12-17; OpenGameArt CC0, səviyyə kişi scream.wav-a uyğunlaşdırılıb: səsli hissə RMS -16.7 dBFS)
const EVENTS := ["roll", "horn", "scream", "scream_f", "crunch", "lever"]

# ---------- Səviyyələr (xətti, 1.0 = faylın öz səviyyəsi) ----------
const VOL_ROLL := 0.6
const VOL_HORN := 0.9
const VOL_LEVER := 0.8
const VOL_PUSH_SCREAM := 0.8     # körpüdən düşən adamın qışqırığı
const VOL_CRUNCH := 0.9          # tək qurban
const VOL_CRUNCH_MANY := 0.5     # 5 qurban (üst-üstə düşür; əvvəl 0.7 idi, klipləyirdi)
const VOL_SCREAM := 0.9
## Qrup qışqırığı (2026-12-17): hər səs VOL_SCREAM * n^(-SCREAM_GROUP_EXP), n = qışqıran qurbanların sayı. Kişi və qadın səsləri
## eyni səviyyədədir, ona görə qrupda hər cinsin payı sayına mütənasibdir (3 kişi + 2 qadın -> enerjinin 3/5 və 2/5-i).
## 0.5 = cəm güc tək səslə eyni; 0.4 = qrup bir az uca (5 nəfər: hər səs 0.47, əvvəlki 0.5-ə yaxın).
const SCREAM_GROUP_EXP := 0.4
## Eyni cinsdən bir neçə nəfər eyni faylı çalanda (variant 1-dir) faza sürüşməsi olmasın: hər növbəti səs
## SCREAM_SLOT_DT gec və fərqli tonda başlayır.
const SCREAM_SLOT_DT := 0.09
const SCREAM_SLOT_PITCH := [1.0, 0.94, 1.06, 0.9, 1.1]

const LIMITER_CEILING_DB := -1.0

var _variants: Dictionary = {}   # ad -> Array[AudioStream]
var _loops: Dictionary = {}      # ad -> AudioStreamPlayer
var _gen := 0                    # stop_all() hər çağırışda artır: gözləyən gecikmiş səslər ləğv olunur


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for ev in EVENTS:
		_variants[ev] = _find_variants(ev)
	_setup_master_limiter()
	_report()


## Master busa bir dəfə sərt limitləyici qoyur (üst-üstə düşən səslər 0 dBFS-i keçməsin).
func _setup_master_limiter() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = LIMITER_CEILING_DB
	AudioServer.add_bus_effect(bus, lim)


## DIR içində "ad", "ad2", "ad_3" kimi fayllar tapır.
func _find_variants(ev: String) -> Array:
	var found: Array = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return found
	var names: Array = []
	for f in dir.get_files():
		# Export edilmiş layihədə fayllar ".import" / ".remap" şəkilçisi ilə görünür.
		var fn: String = f.trim_suffix(".import").trim_suffix(".remap")
		if fn.get_extension().to_lower() in EXTS:
			var base: String = fn.get_basename().to_lower().rstrip("0123456789_-")
			if base == ev and not names.has(fn):
				names.append(fn)
	names.sort()
	for fn in names:
		var stream := load(DIR + "/" + fn) as AudioStream
		if stream != null:
			found.append(stream)
	return found


func _report() -> void:
	print("--- SƏS DİAQNOSTİKASI ---")
	for ev in EVENTS:
		var n: int = _variants[ev].size()
		if n == 0:
			print("  %-7s: fayl TAPILMADI (audio/%s.wav və ya .ogg qoy)" % [ev, ev])
		else:
			print("  %-7s: %d variant" % [ev, n])
	print("-------------------------")


func has_event(ev: String) -> bool:
	return _variants.has(ev) and not _variants[ev].is_empty()


func _make_player(ev: String, vol: float, pitch: float) -> AudioStreamPlayer:
	var arr: Array = _variants.get(ev, [])
	if arr.is_empty():
		return null
	var p := AudioStreamPlayer.new()
	p.stream = arr.pick_random()
	p.volume_db = linear_to_db(maxf(vol, 0.0001))
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	add_child(p)
	return p


## Real vaxtla (Engine.time_scale-i nəzərə almadan) gözləyir.
func _real_wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


## Qısa səs. delay: gecikmə (s), maxlen: uzun fayl olsa bu saniyədən sonra kəs. Hər ikisi real saniyədir.
func play(ev: String, vol: float = 1.0, pitch: float = 1.0, delay: float = 0.0, maxlen: float = 0.0) -> void:
	if not has_event(ev):
		return
	if delay > 0.0:
		var g := _gen
		await _real_wait(delay)
		if g != _gen:   # arada stop_all() çağırılıb (yeni qaçış, menyu): köhnə səs çalınmasın
			return
	var p := _make_player(ev, vol, pitch)
	if p == null:
		return
	p.finished.connect(p.queue_free)
	p.play()
	if maxlen > 0.0:
		# Lambda yox: p əvvəlcədən azad olunarsa (səs bitdi / stop_all) lambda tutumu "was freed" xətası verirdi.
		get_tree().create_timer(maxlen, true, false, true).timeout.connect(_cut_player.bind(p.get_instance_id()))


## maxlen vaxtı bitəndə səsi kəsir. Oyunçu artıq azad olunubsa heç nə etmir (instance id ilə yoxlanır).
func _cut_player(id: int) -> void:
	var p := instance_from_id(id) as AudioStreamPlayer
	if p != null and is_instance_valid(p):
		p.stop()
		p.queue_free()


## Fasiləsiz təkrarlanan səs (məs. roll).
func loop(ev: String, vol: float = 1.0, pitch: float = 1.0) -> void:
	stop_loop(ev)
	var p := _make_player(ev, vol, pitch)
	if p == null:
		return
	p.finished.connect(p.play)   # sonda yenidən başlat
	_loops[ev] = p
	p.play()


func set_loop_volume(ev: String, vol: float) -> void:
	if _loops.has(ev) and is_instance_valid(_loops[ev]):
		_loops[ev].volume_db = linear_to_db(maxf(vol, 0.0001))


func stop_loop(ev: String) -> void:
	if _loops.has(ev):
		var p: AudioStreamPlayer = _loops[ev]
		_loops.erase(ev)
		if is_instance_valid(p):
			p.stop()
			p.queue_free()


func stop_all() -> void:
	_gen += 1
	for ev in _loops.keys():
		stop_loop(ev)
	for c in get_children():
		if c is AudioStreamPlayer:
			c.stop()
			c.queue_free()


# ---------- Oyun hadisələri (səviyyələr yuxarıdakı VOL_* sabitlərindədir) ----------

func start_roll() -> void:
	loop("roll", VOL_ROLL)


func play_horn() -> void:
	play("horn", VOL_HORN, 1.0, 0.0, 2.5)


## Qol çəkilir (animasiya 0.30 s; faylda iki klik: 0 və 70 ms).
func play_lever() -> void:
	play("lever", VOL_LEVER, 1.0, 0.0, 1.0)


## Körpüdən itələnib düşən adamın qışqırığı.
func play_push_scream() -> void:
	play("scream", VOL_PUSH_SCREAM, randf_range(0.95, 1.05), 0.0, 2.5)


## Bir qurbanın toqquşma səsləri. idx: qurbanın sırası (xırçıltılar 50 ms ara ilə), many: bir neçə qurban (səviyyə azalır),
## scream: yerə yıxılıb hərəkətsiz yatan adam (itələnmiş) toqquşmada yenidən qışqırmasın. base_delay: F1 testi üçün.
## female: qurban qadındır -> qadın qışqırığı (fayl yoxdursa kişi səsi).
## n_voices: bu toqquşmada qışqıran qurbanların cəmi (səviyyə buna görə bölünür), slot: eyni cinsdən bu qurbanın sırası (0, 1, 2...).
func crash_hit(idx: int, many: bool, scream: bool = true, base_delay: float = 0.0, female: bool = false,
		n_voices: int = 1, slot: int = 0) -> void:
	play("crunch", VOL_CRUNCH_MANY if many else VOL_CRUNCH, randf_range(0.9, 1.1), base_delay + idx * 0.05 + randf() * 0.05, 1.5)
	if scream:
		var ev := "scream_f" if female and has_event("scream_f") else "scream"
		var vol := VOL_SCREAM * pow(float(maxi(n_voices, 1)), -SCREAM_GROUP_EXP)
		var pitch: float = SCREAM_SLOT_PITCH[slot % SCREAM_SLOT_PITCH.size()] * randf_range(0.98, 1.02)
		play(ev, vol, pitch, base_delay + 0.1 + slot * SCREAM_SLOT_DT + randf() * 0.05, 2.5)


## F1: oyundakı səs ardıcıllığını eyni səviyyələrlə çalır (balans yoxlaması, ~13 s):
## roll fonu; 1.0 s və 3.5 s siqnal; 5.5 s qol; 7.5 s 5 qurbanlı toqquşma; 10.5 s tək qurbanlı toqquşma; 13 s son.
func test() -> void:
	stop_all()
	var g := _gen
	print("[SFX] F1: roll fonu | 1.0 horn | 3.5 horn | 5.5 lever | 7.5 toqquşma x5 | 10.5 toqquşma x1 | 13.0 son")
	start_roll()
	var t := 0.0
	for step in [[1.0, "horn"], [3.5, "horn"], [5.5, "lever"], [7.5, "crash5"], [10.5, "crash1"], [13.0, "end"]]:
		await _real_wait(float(step[0]) - t)
		if g != _gen:   # yeni F1 / yeni qaçış başladı
			return
		t = float(step[0])
		match step[1]:
			"horn":
				play_horn()
			"lever":
				play_lever()
			"crash5":
				stop_loop("roll")
				for i in 5:   # 5 qurban: 2 qadın (i=1, 3), 3 kişi; slot = eyni cinsdən sıra
					crash_hit(i, true, true, 0.0, i % 2 == 1, 5, int(i / 2.0))
			"crash1":
				crash_hit(0, false, true, 0.0, true)   # tək qurban: qadın (yeni səsi yoxlamaq üçün)
			"end":
				stop_all()
