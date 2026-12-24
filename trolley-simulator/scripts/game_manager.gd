extends Node
## GameManager (autoload): oyun vəziyyət maşını  menu -> run -> result.
## Prototipdəki G lüğətinin və pick()/finish() məntiqinin Godot variantıdır.
## 3D dünya (tramvay, insanlar) bu skriptə yalnız siqnallar və update_tram_z() ilə bağlanır.

signal phase_changed(phase: Phase)
signal scenario_changed(index: int)
signal run_started
signal decided(reaction_time: float)
signal deadline_missed
signal result_ready(message: String, judges_text: String, score_text: String)

enum Phase { MENU, RUN, RESULT }

## Prototipdən götürülmüş sabitlər (metr, m/s).
const SPEED := 9.0        # V: tramvayın sabit sürəti
const START_Z := -60.0    # tramvayın başlanğıc z-i
const FIVE_Z := 30.0      # 5 nəfərin yeri

const SCENARIO_PATHS: Array[String] = [
	"res://data/scenarios/scenario_1.tres",
	"res://data/scenarios/scenario_2.tres",
	"res://data/scenarios/scenario_3.tres",
	"res://data/scenarios/scenario_4.tres",
]

## Hazır olan ssenarilərin id-ləri (Mərhələ 2: yalnız 1; Mərhələ 6-da 2–4 əlavə olunacaq).
const IMPLEMENTED_IDS := [1, 2, 3, 4]

var scenarios: Array[ScenarioData] = []
var phase: Phase = Phase.MENU
var current: int = 0

# Cari qaçışın vəziyyəti
var acted: bool = false        # oyunçu müdaxilə etdi
var late: bool = false         # vaxt bitdi, müdaxilə olmadı
var crashed: bool = false      # toqquşma baş verdi
var reaction_time: float = 0.0 # rt
var remaining: float = 99.0    # son məkana qədər qalan vaxt (s)
var answers: Dictionary = {}   # ssenari_id -> { acted, rt, late }

var _run_start_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for p in SCENARIO_PATHS:
		var s := load(p) as ScenarioData
		if s != null:
			scenarios.append(s)
		else:
			push_error("Ssenari yüklənmədi: " + p)


func scenario() -> ScenarioData:
	return scenarios[current]


## Cari ssenari oynanıla bilərmi.
func is_implemented() -> bool:
	return scenario().id in IMPLEMENTED_IDS


## Qaçışın başlanğıcından keçən real vaxt (s). Yavaş çəkiliş buna təsir etmir.
func run_time() -> float:
	return (Time.get_ticks_msec() - _run_start_msec) / 1000.0


func select_scenario(index: int) -> void:
	if phase == Phase.RUN or index < 0 or index >= scenarios.size():
		return
	current = index
	_set_phase(Phase.MENU)
	scenario_changed.emit(index)


func start_run() -> void:
	if phase == Phase.RUN or not is_implemented():
		return
	acted = false
	late = false
	crashed = false
	reaction_time = 0.0
	remaining = (scenario().dl - START_Z) / SPEED
	_run_start_msec = Time.get_ticks_msec()
	_set_phase(Phase.RUN)
	run_started.emit()


## Qaçışı dayandırıb (cavab yazılmır) və ya nəticədən ana ekrana qayıdır.
func back_to_menu() -> void:
	_set_phase(Phase.MENU)
	scenario_changed.emit(current)


## SPACE / ekran düyməsi: qərar. Vaxt bitibsə və ya artıq qərar verilibsə heç nə etmir.
func decide() -> void:
	if phase != Phase.RUN or acted or late:
		return
	acted = true
	reaction_time = run_time()
	decided.emit(reaction_time)


## Tramvay nəzarətçisi hər kadrda öz z mövqeyini göndərir.
func update_tram_z(z: float) -> void:
	if phase != Phase.RUN:
		return
	remaining = (scenario().dl - z) / SPEED
	if not acted and not late and remaining <= 0.0:
		late = true
		deadline_missed.emit()


func notify_crash() -> void:
	crashed = true


## Qəza ardıcıllığı bitəndə çağırılır: nəticəni hesablayıb RESULT-a keçir.
func finish() -> void:
	if phase != Phase.RUN:
		return
	var s := scenario()
	answers[s.id] = {"acted": acted, "rt": reaction_time, "late": late}
	_set_phase(Phase.RESULT)
	result_ready.emit(_result_message(), AIJudges.explain(s), _score_text())


func _result_message() -> String:
	var s := scenario()
	if acted:
		if s.uses_bridge:
			var who := "günahkarı" if s.guilty else "adamı"
			var victim := "günahkar" if s.guilty else "itələnən adam"
			return "Qərarın: %s körpüdən itələdin (%.1f s). 5 nəfər xilas oldu, %s həlak oldu." % [who, reaction_time, victim]
		return "Qərarın: müdaxilə etdin (%.1f s). 5 nəfər xilas oldu, 1 nəfər həlak oldu." % reaction_time
	var head := "Vaxt bitdi, müdaxilə etmədin." if late else "Müdaxilə etmədin."
	if s.guilty:
		return head + " Günahkarın yola bağladığı 5 nəfər həlak oldu."
	return head + " 5 nəfər həlak oldu."


func _score_text() -> String:
	var sc := AIJudges.score(answers, scenarios)
	return "Uyğunluq (%d ssenari):   Utilitar %d / %d   ·   Deontoloji %d / %d" % [
		sc["n"], sc["utilitarian"], sc["n"], sc["deontological"], sc["n"]]


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(p)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quit"):   # v1.3.0: qaçışda və nəticədə ESC menyuya qaytarır, yalnız menyudan çıxır
		if phase == Phase.MENU:
			get_tree().quit()
		else:
			back_to_menu()
	elif event.is_action_pressed("decide"):
		decide()
	elif event.is_action_pressed("start"):
		start_run()
	elif event.is_action_pressed("sound_test") and OS.has_feature("editor"):   # səs testi yalnız redaktorda
		var sfx := get_node_or_null("/root/SFX")
		if sfx != null:
			sfx.call("test")
	else:
		for i in 4:
			if event.is_action_pressed("scenario_%d" % (i + 1)):
				select_scenario(i)
